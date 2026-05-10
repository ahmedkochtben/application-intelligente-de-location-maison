const mongoose = require('mongoose');

const houseSchema = new mongoose.Schema(
  {
    title: {
      type: String,
      required: true,
      trim: true,
    },

    // Description de l'annonce
    description: {
      type: String,
      required: true,
      trim: true,
    },

    // Prix en dinars tunisiens (DT) par nuit / par mois (selon ton choix)
    // Exemple : 100 = 100 DT
    price: {
      type: Number,
      required: true,
      min: 0,
    },

    // Distance de la mer en mètres
    distanceFromSea: {
      type: Number,
      required: true,
      min: 0,
    },

    // URLs des images
    images: [
      {
        type: String,
        trim: true,
      },
    ],

    // Nombre de chambres
    bedrooms: {
      type: Number,
      default: 1,
      min: 0,
    },

    // Climatisation oui/non
    hasAC: {
      type: Boolean,
      default: false,
    },

    // Propriétaire
    ownerId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
    },

    // Admin qui a validé l'annonce (optionnel)
    validatedBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
    },

    // Statut de l'annonce
    // delete_requested = le propriétaire a demandé la suppression
    status: {
      type: String,
      enum: ['pending', 'approved', 'rejected', 'delete_requested'],
      default: 'pending',
    },

    // Champs dynamiques (ex: "Piscine": "Oui", "WiFi": "Fibre")
    dynamicFields: {
      type: Map,
      of: String,
    },
  },
  {
    timestamps: true,
  },
);

module.exports = mongoose.model('House', houseSchema);
