// backend/services/smsService.js
const twilio = require('twilio');

// Ces variables doivent exister dans ton .env
const accountSid = process.env.TWILIO_ACCOUNT_SID;
const authToken  = process.env.TWILIO_AUTH_TOKEN;
const fromNumber = process.env.TWILIO_PHONE_NUMBER; // numéro Twilio

const client = twilio(accountSid, authToken);

// Génère un OTP numérique à 6 chiffres
function generateOtp(length = 6) {
  let otp = '';
  const digits = '0123456789';
  for (let i = 0; i < length; i++) {
    otp += digits[Math.floor(Math.random() * digits.length)];
  }
  return otp;
}

// Envoie un SMS OTP vers un numéro +216xxxxxxxx
async function sendOtpSms(phone, otp) {
  // Normalisation basique : enlever les espaces
  const to = phone.replace(/\s+/g, '');

  // Optionnel : vérifier que ça ressemble à un +216 + 8 chiffres
  // Exemple: +21612345678 (12 caractères)
  if (!/^\+216\d{8}$/.test(to)) {
    console.warn('Numéro tunisien invalide pour OTP:', to);
  }

  const body = `Votre code de vérification Mahdia Vacation est : ${otp}`;

  const message = await client.messages.create({
    body,
    from: fromNumber,
    to,
  });

  console.log('Twilio SMS envoyé, SID =', message.sid);
}

module.exports = {
  generateOtp,
  sendOtpSms,
};
