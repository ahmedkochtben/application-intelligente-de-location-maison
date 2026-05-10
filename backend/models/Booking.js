const mongoose = require('mongoose');

const bookingSchema = new mongoose.Schema({
  houseId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'House',
    required: true,
  },
  tenantUserId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true,
  },
  landlordUserId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true,
  },

  // Période de réservation
  startDate: {
    type: Date,
    required: true,
  },
  endDate: {
    type: Date,
    required: true,
  },

  // Détails de prix
  pricePerDay: {
    type: Number,
    required: true,
  },
  numberOfDays: {
    type: Number,
    required: true,
  },
  totalPriceBeforeDiscount: {
    type: Number,
    required: true,
  },
  discountPercent: {
    type: Number,
    required: true,
  },
  totalPriceAfterDiscount: {
    type: Number,
    required: true,
  },

  // Statut de la réservation (logique métier)
  // pending  : créée mais pas encore payée
  // confirmed: payée (au moins acompte) et dates bloquées
  // cancelled: annulée
  status: {
    type: String,
    enum: ['pending', 'confirmed', 'cancelled'],
    default: 'pending',
  },

  // Statut de paiement
  // unpaid  : aucun paiement
  // partial : acompte (ex: 50%) payé
  // paid    : payé à 100%
  paymentStatus: {
    type: String,
    enum: ['unpaid', 'partial', 'paid'],
    default: 'unpaid',
  },

  // Pourcentage payé (0, 50, 100, etc.)
  paidPercentage: {
    type: Number,
    default: 0,
  },

  // Lien éventuel avec Rent (paiement on-chain)
  rentId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'Rent',
  },

  // Hash de la transaction Ethereum (preuve on-chain)
  txHash: {
    type: String,
  },

  createdAt: {
    type: Date,
    default: Date.now,
  },
});

module.exports = mongoose.model('Booking', bookingSchema);
