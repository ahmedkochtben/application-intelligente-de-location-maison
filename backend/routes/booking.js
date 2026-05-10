const express = require('express');
const jwt = require('jsonwebtoken');
const axios = require('axios'); // pour appeler l'API CoinGecko [web:674]
const Booking = require('../models/Booking');
const House = require('../models/House');
const Rent = require('../models/Rent');

const router = express.Router();

/** Middleware d’auth (même logique que dans house.js) */
const verifyToken = (req, res, next) => {
  const authHeader = req.headers['authorization'];
  if (!authHeader) {
    return res.status(403).json({ error: 'No token provided' });
  }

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

/**
 * POST /api/bookings
 * Crée une réservation en DT (sans montant ETH/wei)
 */
router.post('/', verifyToken, async (req, res) => {
  try {
    const { houseId, startDate, endDate } = req.body;

    if (!houseId || !startDate || !endDate) {
      return res
        .status(400)
        .json({ error: 'houseId, startDate, endDate sont obligatoires' });
    }

    const start = new Date(startDate);
    const end = new Date(endDate);

    if (isNaN(start.getTime()) || isNaN(end.getTime()) || end <= start) {
      return res.status(400).json({ error: 'Dates invalides' });
    }

    // 1) Récupérer la maison
    const house = await House.findById(houseId).populate('ownerId');
    if (!house) {
      return res.status(404).json({ error: 'Maison introuvable' });
    }

    if (!house.ownerId) {
      return res
        .status(400)
        .json({
          error:
            'Cette maison n’a pas de propriétaire (ownerId) défini ou valide',
        });
    }

    const landlordUserId = house.ownerId._id;
    const tenantUserId = req.userId;

    // 2) Vérifier la disponibilité (chevauchement)
    const overlapping = await Booking.findOne({
      houseId,
      status: 'confirmed', // seules les réservations confirmées bloquent le calendrier
      startDate: { $lt: end },
      endDate: { $gt: start },
    });

    if (overlapping) {
      return res
        .status(409)
        .json({ error: 'Maison indisponible sur cette période (déjà réservée)' });
    }

    // 3) Calcul du nombre de jours
    const oneDayMs = 24 * 60 * 60 * 1000;
    const numberOfDays = Math.ceil((end - start) / oneDayMs);

    // 4) Calcul du prix et remises (en DT)
    const pricePerDay = house.price; // en DT
    const totalPriceBeforeDiscount = pricePerDay * numberOfDays;

    let discountPercent = 0;
    if (numberOfDays >= 1) {
      discountPercent = 5;
    }
    if (numberOfDays > 10) {
      discountPercent = 20;
    }

    const totalPriceAfterDiscount =
      totalPriceBeforeDiscount * (1 - discountPercent / 100);

    // 5) Créer le Booking (en DT, sans ETH)
    const booking = await Booking.create({
      houseId,
      tenantUserId,
      landlordUserId,
      startDate: start,
      endDate: end,
      pricePerDay,                // DT
      numberOfDays,
      totalPriceBeforeDiscount,   // DT
      discountPercent,
      totalPriceAfterDiscount,    // DT
      status: 'pending',
      paymentStatus: 'unpaid',
      paidPercentage: 0,
    });

    // 6) Créer un Rent lié, sans montant wei (calculé plus tard)
    const rent = await Rent.create({
      bookingId: booking._id,
      landlordUserId,
      tenantUserId,
      // amountWei: sera calculé au moment du paiement
      rentIdOnChain: 0,
      contractAddress: '0x70dB15A05baC95A601E1dde4eDee94242933b170',
      network: 'mainnet',
      paidOnChain: false,
    });

    booking.rentId = rent._id;
    await booking.save();

    res.status(201).json({
      message: 'Réservation créée avec succès',
      booking,
      rent,
    });
  } catch (err) {
    console.error('Erreur création réservation:', err);
    res
      .status(500)
      .json({ error: 'Erreur lors de la création de la réservation' });
  }
});

/**
 * GET /api/bookings/:id/amount-wei?paidPercent=50
 * Calcule le montant en wei au moment du paiement
 * - Lit le booking (prix en DT)
 * - Convertit DT -> USD -> ETH via prix ETH live (CoinGecko)
 * - Retourne amountWei (string)
 */
router.get('/:id/amount-wei', verifyToken, async (req, res) => {
  try {
    const bookingId = req.params.id;
    const paidPercent = Number(req.query.paidPercent || 100); // 50 ou 100

    const booking = await Booking.findById(bookingId);
    if (!booking) {
      return res.status(404).json({ error: 'Booking introuvable' });
    }

    // 1) Montant en DT à payer maintenant
    const totalDt = booking.totalPriceAfterDiscount; // en DT
    const dtToPay = (totalDt * paidPercent) / 100;

    // 2) Récupérer le prix de l'ETH en USD (CoinGecko simple price) [web:673]
    const cgResp = await axios.get(
      'https://api.coingecko.com/api/v3/simple/price',
      {
        params: {
          ids: 'ethereum',
          vs_currencies: 'usd',
        },
      },
    );
    const ethPriceUsd = cgResp.data?.ethereum?.usd;
    if (!ethPriceUsd) {
      return res
        .status(500)
        .json({ error: 'Impossible de récupérer le prix ETH/USD' });
    }

    // 3) Conversion DT -> USD (approx : 1 USD ≈ 2.9 TND) [web:654][web:676]
    const usdPerDt = 1 / 2.9;
    const amountUsd = dtToPay * usdPerDt;

    // 4) USD -> ETH
    const amountEth = amountUsd / ethPriceUsd;

    // 5) ETH -> wei
    const amountWeiBig = BigInt(
      Math.round(amountEth * 1e18),
    );
    const amountWei = amountWeiBig.toString();

    return res.json({
      bookingId,
      paidPercent,
      totalDt,
      dtToPay,
      ethPriceUsd,
      amountWei,
    });
  } catch (err) {
    console.error('Erreur calcul amountWei:', err);
    return res
      .status(500)
      .json({ error: 'Erreur lors du calcul du montant en wei' });
  }
});

/**
 * POST /api/bookings/:id/mark-paid
 * (inchangé)
 */
router.post('/:id/mark-paid', verifyToken, async (req, res) => {
  try {
    const bookingId = req.params.id;
    const { paidPercent, txHash } = req.body;

    if (paidPercent == null) {
      return res
        .status(400)
        .json({ error: 'paidPercent est obligatoire (50 ou 100)' });
    }

    const booking = await Booking.findById(bookingId).populate('houseId');
    if (!booking) {
      return res.status(404).json({ error: 'Booking introuvable' });
    }

    booking.paidPercentage = paidPercent;

    if (txHash) {
      booking.txHash = txHash;
    }

    if (paidPercent >= 50 && paidPercent < 100) {
      booking.paymentStatus = 'partial';
      booking.status = 'confirmed';
    }

    if (paidPercent >= 100) {
      booking.paymentStatus = 'paid';
      booking.status = 'confirmed';
    }

    await booking.save();

    res.json({
      message: 'Booking mis à jour après paiement (dates bloquées)',
      booking,
    });
  } catch (err) {
    console.error('Erreur maj paiement booking:', err);
    res
      .status(500)
      .json({ error: 'Erreur maj paiement booking' });
  }
});

module.exports = router;
