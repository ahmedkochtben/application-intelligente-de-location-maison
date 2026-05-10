const mongoose = require('mongoose');

const rentSchema = new mongoose.Schema(
  {
    bookingId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Booking',
      required: true,
    },
    landlordUserId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
    },
    tenantUserId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
    },

    // Montant total en crypto (wei). Optionnel maintenant,
    // car le montant est calculé dynamiquement au moment du paiement.
    amountWei: {
      type: String,
      required: false,
    },

    // Lien avec le smart contract : id du loyer on-chain
    rentIdOnChain: {
      type: Number,
      default: 0,
    },

    // Adresse du contrat qui reçoit les paiements
    contractAddress: {
      type: String,
      required: true,
    },

    // Réseau utilisé : mainnet, sepolia, polygon, ...
    network: {
      type: String,
      default: 'mainnet',
    },

    // Indique si le loyer a été payé on-chain
    paidOnChain: {
      type: Boolean,
      default: false,
    },

    // Hash de la transaction de paiement (optionnel)
    paidTxHash: {
      type: String,
    },
  },
  {
    timestamps: true,
  },
);

module.exports = mongoose.model('Rent', rentSchema);
