const express = require('express');
const jwt = require('jsonwebtoken');
const House = require('../models/House');
const multer = require('multer');
const path = require('path');
const fs = require('fs');
const fetch = require('node-fetch');
require('dotenv').config();
const router = express.Router();

// ---------- MULTER (upload images) ----------
const storage = multer.diskStorage({
  destination: (req, file, cb) => {
    const uploadDir = 'uploads/';
    if (!fs.existsSync(uploadDir)) {
      fs.mkdirSync(uploadDir);
    }
    cb(null, uploadDir);
  },
  filename: (req, file, cb) => {
    cb(null, Date.now() + path.extname(file.originalname));
  },
});

const upload = multer({ storage: storage });

// Multi-image upload route
router.post('/upload', upload.array('images', 5), (req, res) => {
  console.log('--- Image Upload Attempt ---');
  try {
    if (!req.files || req.files.length === 0) {
      console.log('No files received');
      return res.status(400).json({ error: 'No files uploaded' });
    }
    console.log('Files received:', req.files.length);
    const fileUrls = req.files.map(
      (file) => `http://localhost:5000/uploads/${file.filename}`
    );
    console.log('Generated URLs:', fileUrls);
    res.json({ urls: fileUrls });
  } catch (err) {
    console.error('Upload Error:', err);
    res.status(500).json({ error: err.message });
  }
});

// ---------- AI IMAGE VALIDATION (Gemini Flash via OpenRouter) ----------
router.post('/validate-image', upload.single('image'), async (req, res) => {
  try {
    if (!req.file) {
      return res.status(400).json({ isHouse: false, reason: 'Aucun fichier reçu.' });
    }

    // Lire le fichier uploadé et le convertir en base64
    const filePath = req.file.path;
    const imageBuffer = fs.readFileSync(filePath);
    const base64Image = `data:image/${path.extname(req.file.originalname).replace('.', '') || 'jpeg'};base64,${imageBuffer.toString('base64')}`;

    // Supprimer le fichier temporaire après lecture
    fs.unlinkSync(filePath);

    const apiKey = process.env.OPENROUTER_API_KEY;
    if (!apiKey) {
      console.warn('OPENROUTER_API_KEY manquante, validation IA ignorée');
      return res.json({ isHouse: true, reason: 'Validation IA indisponible, image acceptée par défaut.' });
    }

    // Demander à Gemini Flash si c'est une photo de maison
    const visionBody = {
      model: 'google/gemini-2.0-flash-001',
      messages: [
        {
          role: 'user',
          content: [
            {
              type: 'image_url',
              image_url: { url: base64Image },
            },
            {
              type: 'text',
              text:
                'Analyse cette image. Est-ce que cette image montre une maison, un appartement, un immeuble, ' +
                'une villa, un bâtiment résidentiel ou un intérieur de logement (salon, chambre, cuisine, salle de bain) ? ' +
                'Réponds UNIQUEMENT avec un JSON valide sans aucun texte supplémentaire, au format: ' +
                '{"isHouse": true, "reason": "explication courte"} ou {"isHouse": false, "reason": "explication courte"}. ' +
                'Si l\'image montre un animal, une personne, un paysage sans bâtiment, de la nourriture, ' +
                'un véhicule ou tout autre chose qui n\'est PAS un logement, réponds isHouse: false.',
            },
          ],
        },
      ],
      max_tokens: 100,
      temperature: 0.1,
    };

    const visionResp = await fetch('https://openrouter.ai/api/v1/chat/completions', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${apiKey}`,
        'HTTP-Referer': 'http://localhost:3000',
        'X-Title': 'HouseImageValidation',
      },
      body: JSON.stringify(visionBody),
    });

    if (!visionResp.ok) {
      const errData = await visionResp.json().catch(() => ({}));
      console.error('Gemini vision validation error:', visionResp.status, errData);
      // En cas d'erreur IA, on accepte par défaut
      return res.json({ isHouse: true, reason: 'Erreur IA, image acceptée par défaut.' });
    }

    const visionData = await visionResp.json();
    const rawContent = visionData.choices?.[0]?.message?.content?.trim() || '';
    console.log('[AI Validation] Raw response:', rawContent);

    // Parser la réponse JSON de l'IA
    try {
      // Nettoyer les éventuels blocs markdown ```json ... ```
      const cleaned = rawContent.replace(/```json\s*/gi, '').replace(/```/g, '').trim();
      const parsed = JSON.parse(cleaned);
      return res.json({
        isHouse: !!parsed.isHouse,
        reason: parsed.reason || (parsed.isHouse ? 'Image validée' : 'Image non reconnue comme un logement'),
      });
    } catch (parseErr) {
      console.error('[AI Validation] Failed to parse AI response:', rawContent);
      // Si on ne peut pas parser, chercher des indices dans le texte
      const lower = rawContent.toLowerCase();
      if (lower.includes('"ishouse": true') || lower.includes('"ishouse":true')) {
        return res.json({ isHouse: true, reason: 'Image validée par IA.' });
      }
      return res.json({ isHouse: false, reason: 'L\'IA n\'a pas pu confirmer que cette image est un logement.' });
    }
  } catch (err) {
    console.error('validate-image error:', err);
    res.json({ isHouse: true, reason: 'Erreur serveur, image acceptée par défaut.' });
  }
});

// ---------- AUTH MIDDLEWARE ----------
const verifyToken = (req, res, next) => {
  const authHeader = req.headers['authorization'];
  if (!authHeader) {
    return res.status(403).json({ error: 'No token provided' });
  }

  // support "Bearer xxx" OU juste "xxx"
  const token = authHeader.startsWith('Bearer ')
    ? authHeader.slice(7)
    : authHeader;

  jwt.verify(token, 'secret_key', (err, decoded) => {
    if (err) return res.status(500).json({ error: 'Failed to authenticate' });
    req.userId = decoded.id;
    req.userRole = decoded.role;
    next();
  });
};

// ---------- ROUTES MAISONS ----------

// Create House (Client)
router.post('/', verifyToken, async (req, res) => {
  try {
    const house = new House({ ...req.body, ownerId: req.userId });
    await house.save();
    res.status(201).json(house);
  } catch (err) {
    res.status(400).json({ error: err.message });
  }
});

// Get Approved Houses (Public + clients)
router.get('/', async (req, res) => {
  try {
    const houses = await House.find({ status: 'approved' })
      .populate('ownerId', 'firstname lastname phone address')
      .populate('validatedBy', 'firstname lastname phone address email');

    res.json(houses);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Get Pending Houses (Admin only)
router.get('/pending', verifyToken, async (req, res) => {
  if (req.userRole !== 'admin')
    return res.status(403).json({ error: 'Access denied' });

  try {
    const houses = await House.find({ status: 'pending' }).populate(
      'ownerId',
      'firstname lastname phone address'
    );
    res.json(houses);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Get My Validated Houses (Admin only, dashboard + home admin)
router.get('/my-validated', verifyToken, async (req, res) => {
  if (req.userRole !== 'admin')
    return res.status(403).json({ error: 'Access denied' });

  try {
    const houses = await House.find({
      status: 'approved',      // seulement approuvées
      validatedBy: req.userId, // VALIDÉES PAR CET ADMIN
    })
      .populate('ownerId', 'firstname lastname phone address')
      .populate('validatedBy', 'firstname lastname phone address email');

    res.json(houses);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Fetch houses where owner asked for deletion (Admin only)
router.get('/delete-requests', verifyToken, async (req, res) => {
  if (req.userRole !== 'admin')
    return res.status(403).json({ error: 'Access denied' });
  try {
    const houses = await House.find({ status: 'delete_requested' }).populate(
      'ownerId',
      'firstname lastname phone address'
    );
    res.json(houses);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Owner requests deletion (Owner only)
router.post('/:id/delete-request', verifyToken, async (req, res) => {
  try {
    const house = await House.findById(req.params.id);
    if (!house) return res.status(404).json({ error: 'House not found' });
    if (house.ownerId.toString() !== req.userId)
      return res.status(403).json({ error: 'Only owner can request deletion' });

    house.status = 'delete_requested';
    await house.save();
    res.json(house);
  } catch (err) {
    res.status(400).json({ error: err.message });
  }
});

// Admin approves deletion (Admin only)
router.put('/:id/delete-approve', verifyToken, async (req, res) => {
  if (req.userRole !== 'admin')
    return res.status(403).json({ error: 'Access denied' });
  try {
    const house = await House.findByIdAndDelete(req.params.id);
    if (!house) return res.status(404).json({ error: 'House not found' });
    res.json({ message: 'House deleted', house });
  } catch (err) {
    res.status(400).json({ error: err.message });
  }
});

// Admin rejects deletion request and restores previous status
router.put('/:id/delete-reject', verifyToken, async (req, res) => {
  if (req.userRole !== 'admin')
    return res.status(403).json({ error: 'Access denied' });
  try {
    const house = await House.findById(req.params.id);
    if (!house) return res.status(404).json({ error: 'House not found' });
    house.status = 'approved';
    await house.save();
    res.json(house);
  } catch (err) {
    res.status(400).json({ error: err.message });
  }
});

// Validate House (Admin only)
router.put('/:id/validate', verifyToken, async (req, res) => {
  if (req.userRole !== 'admin')
    return res.status(403).json({ error: 'Access denied' });

  try {
    const { status } = req.body; // 'approved' ou 'rejected'
    const updateData = { status };

    if (status === 'approved') {
      updateData.validatedBy = req.userId; // associer l'admin
    } else {
      updateData.validatedBy = null;       // si rejet, on enlève
    }

    const house = await House.findByIdAndUpdate(req.params.id, updateData, {
      new: true,
    })
      .populate('ownerId', 'firstname lastname phone address')
      .populate('validatedBy', 'firstname lastname phone address email');

    if (!house) {
      return res.status(404).json({ error: 'House not found' });
    }

    res.json(house);
  } catch (err) {
    res.status(400).json({ error: err.message });
  }
});

module.exports = router;
