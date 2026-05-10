const mongoose = require('mongoose');
const bcrypt = require('bcryptjs');

const userSchema = new mongoose.Schema({
  firstname: { type: String, required: true },
  lastname:  { type: String, required: true },
  email:     { type: String, required: true, unique: true },
  password:  { type: String, required: true },
  role:      { type: String, enum: ['client', 'admin'], default: 'client' },

  phone:     { type: String, required: false }, // facultatif
  address:   { type: String, required: true },

  // === Vérification EMAIL par OTP ===
  isEmailVerified: {
    type: Boolean,
    default: false,
  },
  emailOtpCode: {
    type: String,
  },
  emailOtpExpiresAt: {
    type: Date,
  },

  // (Optionnel) Si tu ne veux plus rien par téléphone, tu peux supprimer tout ça :
  phoneVerified: {
    type: Boolean,
    default: false,
  },
  otpCode: String,
  otpExpiresAt: Date,

  // (Optionnel) OTP pour reset mot de passe par téléphone (si tu ne l’utilises plus, supprime)
  resetOtp: String,
  resetOtpExpiresAt: Date,
}, { timestamps: true });

/*
// si tu veux revenir au hashage automatique plus tard
userSchema.pre('save', async function (next) {
  if (!this.isModified('password')) return next();
  console.log('Hashing password for user:', this.email);
  this.password = await bcrypt.hash(this.password, 10);
  next();
});
*/

module.exports = mongoose.model('User', userSchema);
