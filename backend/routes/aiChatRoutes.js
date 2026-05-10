// backend/routes/aiChatRoutes.js
const express = require('express');
const router = express.Router();
const fetch = require('node-fetch');
const dayjs = require('dayjs');

const House = require('../models/House');
const Booking = require('../models/Booking');

if (!process.env.OPENROUTER_API_KEY) {
  console.warn('⚠️ OPENROUTER_API_KEY manquante dans .env — /api/ai-chat ne fonctionnera pas.');
}

/**
 * Fonction utilitaire : trouve les maisons disponibles selon les critères.
 * Elle renvoie:
 *  - available: maisons libres pour la période
 *  - unavailable: maisons qui ont au moins une réservation qui chevauche
 */
async function searchAvailableHouses(options = {}) {
  const {
    city,              // pas encore dans ton schéma, on l’ignore pour l’instant
    maxPrice,
    minRooms,
    maxDistanceToSea,
    checkIn,
    checkOut,
  } = options;

  const checkInDate = checkIn ? dayjs(checkIn).toDate() : null;
  const checkOutDate = checkOut ? dayjs(checkOut).toDate() : null;

  // 1) Filtrer les maisons actives avec critères simples
  const houseFilter = {
    status: 'approved', // dans ton schema House
  };

  // if (city) houseFilter.city = city; // à utiliser si tu ajoutes city plus tard

  if (maxPrice) houseFilter.price = { $lte: maxPrice };
  if (minRooms) houseFilter.bedrooms = { $gte: minRooms };
  if (maxDistanceToSea) houseFilter.distanceFromSea = { $lte: maxDistanceToSea };

  const houses = await House.find(houseFilter).lean();

  // Si pas de dates, on considère que toutes les maisons filtrées sont "disponibles"
  if (!checkInDate || !checkOutDate) {
    return {
      checkIn: null,
      checkOut: null,
      available: houses,
      unavailable: [],
    };
  }

  // 2) Récupérer les réservations qui chevauchent la période demandée
  // Booking: startDate / endDate / status
  const bookings = await Booking.find({
    houseId: { $in: houses.map((h) => h._id) },
    startDate: { $lt: checkOutDate },
    endDate: { $gt: checkInDate },
    status: { $ne: 'cancelled' }, // pending + confirmed bloquent
  }).lean();

  const bookedByHouse = {};
  bookings.forEach((b) => {
    const key = b.houseId.toString();
    if (!bookedByHouse[key]) bookedByHouse[key] = [];
    bookedByHouse[key].push({
      checkIn: b.startDate,
      checkOut: b.endDate,
      status: b.status,
    });
  });

  // 3) Séparer dispo / non dispo
  const available = [];
  const unavailable = [];

  houses.forEach((h) => {
    const key = h._id.toString();
    const conflicts = bookedByHouse[key] || [];
    if (conflicts.length === 0) {
      available.push(h);
    } else {
      unavailable.push({
        house: h,
        reservations: conflicts,
      });
    }
  });

  // 4) Trier les maisons disponibles par "meilleur score"
  available.sort((a, b) => {
    const scoreA =
      (a.price || 999999) * 1 +
      (a.distanceFromSea || 10000) * 0.5 -
      (a.bedrooms || 0) * 50;
    const scoreB =
      (b.price || 999999) * 1 +
      (b.distanceFromSea || 10000) * 0.5 -
      (b.bedrooms || 0) * 50;
    return scoreA - scoreB;
  });

  return {
    checkIn: checkInDate,
    checkOut: checkOutDate,
    available,
    unavailable,
  };
}

/**
 * Route principale de chat IA
 * Le frontend envoie:
 *  - message: question du client
 *  - filters: { city, maxPrice, minRooms, maxDistanceToSea, checkIn, checkOut }
 */
router.post('/', async (req, res) => {
  try {
    const { message, filters } = req.body;

    if (!message || typeof message !== 'string') {
      return res.status(400).json({ error: 'Message requis' });
    }

    // 1) Recherche des maisons en base selon les filtres reçus
    const searchResult = await searchAvailableHouses(filters || {});

    // 2) Construire le contexte pour le LLM
    const { checkIn, checkOut, available, unavailable } = searchResult;

    const periodText =
      checkIn && checkOut
        ? `Période demandée: du ${checkIn.toDateString()} au ${checkOut.toDateString()}.\n`
        : `Période non spécifiée (dates pas encore choisies précisément).\n`;

    const availableText =
      available.length > 0
        ? available
          .map((h, i) => {
            return (
              `Maison DISPONIBLE #${i + 1} (ID ${h._id}): "${h.title || 'Maison'}", ` +
              `${h.bedrooms || 0} chambres, ` +
              `${h.price || '?'} TND/nuit, ` +
              `${h.distanceFromSea != null
                ? h.distanceFromSea + 'm'
                : '?'
              } de la mer.`
            );
          })
          .join('\n')
        : "Aucune maison disponible ne correspond exactement aux critères sur cette période.";

    const unavailableText =
      unavailable.length > 0
        ? unavailable
          .map((obj, idx) => {
            const h = obj.house;
            const resPeriods = obj.reservations
              .map((r) => {
                return `- ❌ Déjà réservée (${r.status}) du ${new Date(
                  r.checkIn
                ).toDateString()} au ${new Date(
                  r.checkOut
                ).toDateString()}`;
              })
              .join('\n');
            return `Maison NON DISPONIBLE #${idx + 1}: "${h.title || 'Maison'
              }"\n${resPeriods}`;
          })
          .join('\n\n')
        : "Aucune autre maison n'est réservée sur cette période.";

    const systemPrompt =
      "Tu es un assistant immobilier professionnel pour Mahdia et Salakta en Tunisie.\n\n" +
      "Ton objectif : aider le client à trouver les MEILLEURES maisons disponibles dans la base de données.\n\n" +
      "Tu DOIS TOUJOURS:\n" +
      "1) Dire clairement quelles maisons sont DISPONIBLES sur les dates demandées.\n" +
      "2) Dire clairement quelles maisons ne sont PAS disponibles (déjà réservées) et sur quelles dates.\n" +
      "3) Ne JAMAIS proposer une maison qui apparaît dans la liste des maisons NON DISPONIBLES pour les mêmes dates.\n" +
      "4) Si aucune maison n'est disponible, expliquer que les dates sont complètes et proposer de changer de dates, de budget ou de distance.\n\n" +
      "Tu fonctionnes au début en 4 étapes (budget, distance, personnes, période), mais ici tu reçois déjà tous les critères du client et la liste exacte des maisons disponibles et non disponibles.\n\n" +
      "RÈGLES DE RÉPONSE :\n" +
      "• Utilise les numéros de maisons (#1, #2, etc.).\n" +
      "• Pour chaque maison que tu recommandes, précise qu'elle est DISPONIBLE, son prix, ses chambres et la distance de la mer.\n" +
      "• Si la maison souhaitée par le client est dans la liste NON DISPONIBLE, dis clairement que les dates ne sont pas libres pour cette maison et propose d'autres options.\n" +
      "• Tu peux parler en français ou en darja tunisienne (latin), mais reste clair, poli et professionnel.\n\n" +
      periodText +
      "\nLISTE DES MAISONS DISPONIBLES sur la période demandée:\n" +
      availableText +
      "\n\nLISTE DES MAISONS NON DISPONIBLES (déjà réservées) sur la période demandée:\n" +
      unavailableText +
      "\n\nUtilise STRICTEMENT ces informations pour répondre au client et bien gérer la notion de maison réservée ou non.";

    const body = {
      model: 'meta-llama/llama-3.1-8b-instruct',
      messages: [
        { role: 'system', content: systemPrompt },
        { role: 'user', content: message },
      ],
      max_tokens: 400,
      temperature: 0.5,
    };

    const response = await fetch(
      'https://openrouter.ai/api/v1/chat/completions',
      {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${process.env.OPENROUTER_API_KEY}`,
          'HTTP-Referer': 'http://localhost:3000',
          'X-Title': 'MahdiaVacationChatbot',
        },
        body: JSON.stringify(body),
      }
    );

    if (!response.ok) {
      const errorData = await response.json().catch(() => ({}));
      console.error('OpenRouter error:', response.status, errorData);
      if (response.status === 429) {
        return res
          .status(429)
          .json({
            error:
              'Quota OpenRouter dépassé ou trop de requêtes. Réessaie plus tard.',
          });
      }
      return res
        .status(500)
        .json({ error: 'Erreur serveur IA (OpenRouter)', details: errorData });
    }

    const data = await response.json();
    const reply =
      data.choices?.[0]?.message?.content?.trim() ||
      'Désolé, je ne sais pas quoi répondre pour le moment.';

    res.json({
      reply,
      debug: {
        checkIn,
        checkOut,
        availableCount: available.length,
        unavailableCount: unavailable.length,
      },
    });
  } catch (err) {
    console.error('AI chat error (OpenRouter):', err);
    res.status(500).json({ error: 'Erreur serveur IA (OpenRouter)' });
  }
});

/**
 * POST /api/ai-chat/image-search
 * Body: { imageBase64: "data:image/jpeg;base64,..." }
 * 1) Sends the image to Gemini Flash (multimodal via OpenRouter)
 *    → Gets a textual description of the house style/features
 * 2) Searches the DB for houses whose description/fields match best
 * 3) Returns matching houses + AI recommendation text
 */
router.post('/image-search', async (req, res) => {
  try {
    const { imageBase64 } = req.body;

    if (!imageBase64 || !imageBase64.startsWith('data:image')) {
      return res.status(400).json({ error: 'Image base64 invalide ou manquante.' });
    }

    // --- Step 1: Ask Gemini Flash to describe the house in the image ---
    const visionBody = {
      model: 'google/gemini-2.0-flash-001',
      messages: [
        {
          role: 'user',
          content: [
            {
              type: 'image_url',
              image_url: { url: imageBase64 },
            },
            {
              type: 'text',
              text:
                'Décris cette maison ou cet espace en quelques mots clés séparés par des virgules. ' +
                'Inclus uniquement les caractéristiques visibles : style architectural, proximité mer, ' +
                'piscine, terrasse, jardin, nombre de chambres estimé, intérieur/extérieur, vue. ' +
                'Réponds UNIQUEMENT avec les mots-clés en français, sans phrases.',
            },
          ],
        },
      ],
      max_tokens: 120,
      temperature: 0.2,
    };

    const visionResp = await fetch('https://openrouter.ai/api/v1/chat/completions', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${process.env.OPENROUTER_API_KEY}`,
        'HTTP-Referer': 'http://localhost:3000',
        'X-Title': 'MahdiaVacationImageSearch',
      },
      body: JSON.stringify(visionBody),
    });

    if (!visionResp.ok) {
      const errData = await visionResp.json().catch(() => ({}));
      console.error('Gemini vision error:', visionResp.status, errData);
      return res.status(500).json({ error: 'Erreur analyse image (vision IA)', details: errData });
    }

    const visionData = await visionResp.json();
    const keywords = visionData.choices?.[0]?.message?.content?.trim() || '';
    console.log('Image keywords extracted:', keywords);

    // --- Step 2: Fetch all approved houses from DB ---
    const houses = await House.find({ status: 'approved' })
      .populate('validatedBy', 'firstname lastname phone address email')
      .lean();

    if (houses.length === 0) {
      return res.json({
        keywords,
        reply: "Aucune maison disponible dans la base pour le moment. Revenez bientôt !",
        matches: [],
      });
    }

    // --- Step 3: Ask the LLM to rank/match houses against extracted keywords ---
    const houseSummaries = houses
      .map((h, i) => {
        const fields = h.dynamicFields
          ? Object.entries(h.dynamicFields).map(([k, v]) => `${k}: ${v}`).join(', ')
          : '';
        return (
          `Maison #${i + 1} (ID: ${h._id}): "${h.title || 'Sans titre'}". ` +
          `Description: ${h.description || 'N/A'}. ` +
          `Caractéristiques: ${fields || 'N/A'}. ` +
          `Prix: ${h.price} TND/nuit. Chambres: ${h.bedrooms}. ` +
          `Distance mer: ${h.distanceFromSea}m. Clim: ${h.hasAC ? 'Oui' : 'Non'}.`
        );
      })
      .join('\n');

    const matchBody = {
      model: 'meta-llama/llama-3.1-8b-instruct',
      messages: [
        {
          role: 'system',
          content:
            'Tu es un expert immobilier. Un client t\'a envoyé une photo de maison ' +
            'et voici les mots-clés visuels extraits de cette photo: "' + keywords + '".\n\n' +
            'Voici toutes les maisons disponibles dans notre base:\n' +
            houseSummaries +
            '\n\nTon rôle: trouver les 1 à 3 maisons qui correspondent le mieux ' +
            'aux mots-clés visuels. Explique en 3-5 phrases pourquoi ces maisons ' +
            'ressemblent à ce que le client cherche. Mentionne les numéros (#1, #2...). ' +
            'Si aucune maison ne correspond vraiment, dis-le honnêtement et propose ' +
            'la plus proche. Réponds en français.',
        },
        {
          role: 'user',
          content: 'Quelles maisons ressemblent le plus à la photo que j\'ai envoyée ?',
        },
      ],
      max_tokens: 400,
      temperature: 0.4,
    };

    const matchResp = await fetch('https://openrouter.ai/api/v1/chat/completions', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${process.env.OPENROUTER_API_KEY}`,
        'HTTP-Referer': 'http://localhost:3000',
        'X-Title': 'MahdiaVacationImageSearch',
      },
      body: JSON.stringify(matchBody),
    });

    const matchData = await matchResp.json();
    const reply =
      matchData.choices?.[0]?.message?.content?.trim() ||
      'Je n\'arrive pas à analyser la correspondance pour l\'instant.';

    return res.json({
      keywords,
      reply,
      matches: houses, // frontend can display the list
    });
  } catch (err) {
    console.error('image-search error:', err);
    res.status(500).json({ error: 'Erreur lors de la recherche par image.' });
  }
});

/**
 * POST /api/ai-chat/trip-plan
 * Body: { budget: number, people: number, checkIn: "YYYY-MM-DD", checkOut: "YYYY-MM-DD" }
 * Generates a complete vacation plan: best house + day-by-day activities from real data
 */
router.post('/trip-plan', async (req, res) => {
  try {
    const { budget, people, checkIn, checkOut } = req.body;

    if (!budget || !checkIn || !checkOut) {
      return res.status(400).json({ error: 'budget, checkIn et checkOut sont requis.' });
    }

    const checkInDate = dayjs(checkIn).toDate();
    const checkOutDate = dayjs(checkOut).toDate();
    const oneDayMs = 24 * 60 * 60 * 1000;
    const numberOfDays = Math.ceil((checkOutDate - checkInDate) / oneDayMs);

    if (numberOfDays <= 0) {
      return res.status(400).json({ error: 'Dates invalides.' });
    }

    // 1) Load activities from JSON
    const fs = require('fs');
    const path = require('path');
    let activities = [];
    try {
      const raw = fs.readFileSync(path.join(__dirname, '..', 'public', 'salakta', 'activities.json'), 'utf8');
      activities = JSON.parse(raw);
    } catch (e) {
      console.error('Cannot load activities.json:', e.message);
    }

    // 2) Find available houses matching budget
    const maxPricePerNight = Math.floor(budget / numberOfDays);
    const searchResult = await searchAvailableHouses({
      maxPrice: maxPricePerNight,
      minRooms: people ? Math.ceil(people / 2) : null,
      checkIn,
      checkOut,
    });

    // 3) Build context for LLM
    const housesText = searchResult.available.length > 0
      ? searchResult.available.map((h, i) => {
        return `Maison #${i + 1}: "${h.title || 'Sans titre'}", ${h.bedrooms} chambres, ` +
          `${h.price} TND/nuit, ${h.distanceFromSea}m de la mer, Clim: ${h.hasAC ? 'Oui' : 'Non'}. ` +
          `Description: ${h.description || 'N/A'}`;
      }).join('\n')
      : 'Aucune maison disponible pour ce budget et ces dates.';

    const activitiesText = activities.map((a) => {
      return `- ${a.name} (${a.type}) : ${a.description}. Prix moyen: ${a.prixMoyen} TND. Durée: ${a.dureeHeures}h. Pour: ${a.recommandePour}.`;
    }).join('\n');

    const systemPrompt =
      `Tu es un planificateur de vacances expert local pour Salakta et Mahdia en Tunisie. ` +
      `Tu connais très bien la région, ses restaurants, ses cafés, ses plages, ses sites historiques et ses activités.\n\n` +
      `Le client arrive le ${checkIn} et repart le ${checkOut} (${numberOfDays} nuits).\n` +
      `Budget total : ${budget} TND.\n` +
      `Nombre de personnes : ${people || 'non précisé'}.\n\n` +
      `MAISONS DISPONIBLES (depuis notre base de données) :\n${housesText}\n\n` +
      `QUELQUES ACTIVITÉS ET LIEUX CONNUS :\n${activitiesText}\n\n` +
      `INSTRUCTIONS :\n` +
      `1) Recommande LA meilleure maison et calcule le coût total du logement.\n` +
      `2) Calcule le budget restant après le logement.\n` +
      `3) Crée un planning JOUR PAR JOUR. Tu peux utiliser les activités de la liste ci-dessus ` +
      `ET AUSSI ajouter d'autres restaurants, cafés, plages ou lieux que tu connais à Salakta et Mahdia ` +
      `grâce à tes connaissances générales. Estime les prix en TND de façon réaliste pour la Tunisie.\n` +
      `4) Pour chaque lieu que tu ajoutes de tes connaissances, précise un prix estimé réaliste.\n` +
      `5) À la fin, affiche un récapitulatif du budget (logement + activités + reste).\n` +
      `6) Réponds en français, avec des emojis pour chaque jour.\n` +
      `7) Sois chaleureux et enthousiaste comme un vrai guide local de Salakta.`;

    const body = {
      model: 'meta-llama/llama-3.1-8b-instruct',
      messages: [
        { role: 'system', content: systemPrompt },
        { role: 'user', content: `Planifie mes vacances à Salakta ! Budget ${budget} TND, ${people || '?'} personnes, du ${checkIn} au ${checkOut}.` },
      ],
      max_tokens: 800,
      temperature: 0.6,
    };

    const response = await fetch('https://openrouter.ai/api/v1/chat/completions', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${process.env.OPENROUTER_API_KEY}`,
        'HTTP-Referer': 'http://localhost:3000',
        'X-Title': 'MahdiaVacationTripPlanner',
      },
      body: JSON.stringify(body),
    });

    const data = await response.json();
    const reply = data.choices?.[0]?.message?.content?.trim() ||
      'Impossible de générer le plan de vacances pour le moment.';

    return res.json({
      reply,
      debug: {
        numberOfDays,
        maxPricePerNight,
        availableHouses: searchResult.available.length,
        activitiesLoaded: activities.length,
      },
    });
  } catch (err) {
    console.error('trip-plan error:', err);
    res.status(500).json({ error: 'Erreur lors de la planification.' });
  }
});

module.exports = router;

