const express = require('express');
const mongoose = require('mongoose');
const Rent = require('../models/Rent');

const router = express.Router();

/**
 * Route de test pour forcer la création de la collection "rents"
 * URL : POST /api/rents/test
 */
router.post('/test', async (req, res) => {
  try {
    const rent = await Rent.create({
      bookingId: new mongoose.Types.ObjectId(),   // faux IDs juste pour test
      landlordUserId: new mongoose.Types.ObjectId(),
      tenantUserId: new mongoose.Types.ObjectId(),
      amountWei: '1000000000000000000',  // 1 ETH en wei (exemple)
      rentIdOnChain: 0,
      contractAddress: '0x0000000000000000000000000000000000000000',
      network: 'sepolia',
    });

    res.json({ message: 'Rent de test créé', rent });
  } catch (err) {
    console.error('Erreur création rent de test:', err);
    res.status(500).json({ error: 'Erreur création rent de test' });
  }
});

/**
 * Route réelle pour créer un rent lié à une réservation
 * URL : POST /api/rents/create
 * Body JSON attendu :
 * {
 *   "bookingId": "...",
 *   "landlordUserId": "...",
 *   "tenantUserId": "...",
 *   "amountWei": "1000000000000000000",
 *   "rentIdOnChain": 0,
 *   "contractAddress": "0x...",
 *   "network": "sepolia"
 * }
 */
router.post('/create', async (req, res) => {
  try {
    const {
      bookingId,
      landlordUserId,
      tenantUserId,
      amountWei,
      rentIdOnChain,
      contractAddress,
      network,
    } = req.body;

    if (!bookingId || !landlordUserId || !tenantUserId || !amountWei || !contractAddress || !network) {
      return res.status(400).json({ error: 'Champs obligatoires manquants' });
    }

    const rent = await Rent.create({
      bookingId,
      landlordUserId,
      tenantUserId,
      amountWei,
      rentIdOnChain: rentIdOnChain ?? 0, // pour l’instant 0, on mettra le vrai ID on-chain plus tard
      contractAddress,
      network,
      paidOnChain: false,
    });

    res.status(201).json({ message: 'Rent créé', rent });
  } catch (err) {
    console.error('Erreur création rent:', err);
    res.status(500).json({ error: 'Erreur création rent' });
  }
});

module.exports = router;
