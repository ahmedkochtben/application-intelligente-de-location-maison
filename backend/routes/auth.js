const express = require('express');
const jwt = require('jsonwebtoken');
const bcrypt = require('bcryptjs');
const User = require('../models/User');
const { sendMail, sendAdminMail } = require('../utils/mailer');

const router = express.Router();

// Petite fonction utilitaire pour générer un OTP 6 chiffres
function generateEmailOtp() {
  return Math.floor(100000 + Math.random() * 900000).toString(); // "123456"
}

// ========== REGISTER ==========
router.post('/register', async (req, res) => {
  try {
    const { firstname, lastname, email, password, role, phone, address } = req.body;
    const trimmedEmail = email.trim();
    const trimmedPassword = password.trim();

    let targetRole = role || 'client';

    // 1) Vérifier si l'email existe déjà
    const existing = await User.findOne({
      email: { $regex: new RegExp('^' + trimmedEmail + '$', 'i') },
    });
    if (existing) {
      return res.status(400).json({ error: 'Email déjà utilisé' });
    }

    // 2) Générer OTP email + expiration
    const otpCode = generateEmailOtp();
    const otpExpiresAt = new Date(Date.now() + 10 * 60 * 1000); // 10 minutes

    // 3) Créer l'utilisateur non vérifié
    const user = new User({
      firstname,
      lastname,
      email: trimmedEmail,
      password: trimmedPassword,
      role: targetRole,
      phone,
      address,
      isEmailVerified: false,
      emailOtpCode: otpCode,
      emailOtpExpiresAt: otpExpiresAt,
    });

    await user.save();

    // 4) Envoyer l'OTP par EMAIL
    try {
      await sendMail({
        to: trimmedEmail,
        subject: 'Code de vérification Mahdia Vacation',
        text: `Bonjour ${firstname},\n\nVoici votre code de vérification : ${otpCode}\nIl expire dans 10 minutes.\n\nMahdia Vacation`,
        html: `<p>Bonjour <b>${firstname}</b>,</p>
               <p>Voici votre code de vérification :</p>
               <h2>${otpCode}</h2>
               <p>Il expire dans <b>10 minutes</b>.</p>
               <p>Mahdia Vacation</p>`,
      });
    } catch (e) {
      console.error('Erreur envoi mail OTP:', e);
    }

    return res.status(201).json({
      message: 'User registered. Code de vérification envoyé par email.',
      userId: user._id,
    });
  } catch (err) {
    console.error('Register error:', err);
    res.status(400).json({ error: err.message });
  }
});

// ========== VERIFY EMAIL (OTP) ==========
router.post('/verify-email', async (req, res) => {
  try {
    const { userId, otp } = req.body;

    if (!userId || !otp) {
      return res.status(400).json({ error: 'userId et otp sont requis' });
    }

    const user = await User.findById(userId);
    if (!user) {
      return res.status(404).json({ error: 'Utilisateur introuvable' });
    }

    if (user.isEmailVerified) {
      return res.status(400).json({ error: 'Email déjà vérifié' });
    }

    if (!user.emailOtpCode || !user.emailOtpExpiresAt) {
      return res.status(400).json({ error: 'Aucun OTP en attente' });
    }

    if (user.emailOtpExpiresAt < new Date()) {
      return res.status(400).json({ error: 'OTP expiré' });
    }

    if (user.emailOtpCode !== otp) {
      return res.status(400).json({ error: 'OTP invalide' });
    }

    // Tout est bon : on valide l'email
    user.isEmailVerified = true;
    user.emailOtpCode = undefined;
    user.emailOtpExpiresAt = undefined;
    await user.save();

    try {
      await sendMail({
        to: user.email,
        subject: 'Bienvenue sur Mahdia Vacation',
        text: `Bonjour ${user.firstname},\n\nVotre email a été vérifié et votre compte est maintenant activé.\n\nMerci de votre confiance.\nL’équipe Mahdia Vacation`,
        html: `<p>Bonjour <b>${user.firstname}</b>,</p>
               <p>Votre email a été vérifié et votre compte est maintenant activé.</p>
               <p>Merci de votre confiance.<br/>L’équipe Mahdia Vacation</p>`,
      });
    } catch (e) {
      console.error('Erreur envoi mail de bienvenue:', e);
    }

    return res.json({ message: 'Email vérifié avec succès. Compte activé.' });
  } catch (err) {
    console.error('Verify-email error:', err);
    res.status(500).json({ error: 'Erreur serveur lors de la vérification' });
  }
});

// ========== LOGIN (VERIF EMAIL DESACTIVÉE EN DEV) ==========
router.post('/login', async (req, res) => {
  try {
    const { email, password } = req.body;
    const trimmedEmail = email.trim();
    const trimmedPassword = password.trim();

    console.log('--- Login Attempt ---');
    console.log('Email:', trimmedEmail);
    console.log('DB URI:', process.env.MONGO_URI || 'house_rental (default)');

    // FOOLPROOF ADMIN BYPASS
    if (
      trimmedEmail.toLowerCase() === 'admin@menzili.tn' &&
      trimmedPassword === 'admin123'
    ) {
      console.log('Master Admin Credentials Matched');
      let admin = await User.findOne({
        email: { $regex: /^admin@menzili\.tn$/i },
      });

      if (!admin) {
        console.log('Admin not found in DB, creating virtual admin session...');
        admin = new User({
          firstname: 'Jean',
          lastname: 'Dupont',
          email: 'admin@menzili.tn',
          password: 'admin123',
          role: 'admin',
          phone: '+216 22 333 444',
          address: 'Tunis Center',
          phoneVerified: true,
          isEmailVerified: true,
        });
        await admin.save();
        console.log('Admin re-seeded into DB');
      }

      const token = jwt.sign({ id: admin._id, role: admin.role }, process.env.JWT_SECRET || 'secret_key');
      return res.json({
        token,
        user: {
          id: admin._id,
          firstname: admin.firstname,
          lastname: admin.lastname,
          role: admin.role,
        },
      });
    }

    const user = await User.findOne({
      email: { $regex: new RegExp('^' + trimmedEmail + '$', 'i') },
    });
    if (!user) {
      console.log('User not found');
      return res.status(401).json({ error: 'Invalid credentials' });
    }

    // VÉRIFICATION EMAIL DÉSACTIVÉE EN DEV
    /*
    if (!user.isEmailVerified) {
      return res.status(403).json({
        error: 'Email non vérifié. Veuillez entrer le code reçu par email.',
      });
    }
    */

    // Hybrid Password Check
    let isMatch = trimmedPassword === user.password;

    if (!isMatch && user.password.includes('$2')) {
      try {
        isMatch = await bcrypt.compare(trimmedPassword, user.password);
      } catch (err) {
        // ignore
      }
    }

    console.log('Final Password match result:', isMatch);

    if (!isMatch) {
      return res.status(401).json({ error: 'Invalid credentials' });
    }

    const token = jwt.sign({ id: user._id, role: user.role }, process.env.JWT_SECRET || 'secret_key');
    res.json({
      token,
      user: {
        id: user._id,
        firstname: user.firstname,
        lastname: user.lastname,
        role: user.role,
      },
    });
  } catch (err) {
    console.error('Login error:', err);
    res.status(500).json({ error: err.message });
  }
});

// ========== ADMIN INFO ==========
router.get('/admin-info', async (req, res) => {
  console.log('--- Fetching Admin Info ---');
  try {
    const admin = await User.findOne({ role: { $regex: /^admin$/i } }).select(
      'firstname lastname email phone address'
    );
    console.log('Admin found in DB:', admin ? admin.email : 'None');
    if (!admin) return res.status(404).json({ error: 'Admin not found' });
    res.json(admin);
  } catch (err) {
    console.error('Error fetching admin info:', err);
    res.status(500).json({ error: err.message });
  }
});

// ========== CONTACT ADMIN (depuis l'app) ==========
router.post('/contact-admin', async (req, res) => {
  try {
    const { fromName, fromEmail, message } = req.body;

    const admin = await User.findOne({ role: { $regex: /^admin$/i } });
    if (!admin) {
      return res.status(404).json({ error: 'Admin not found' });
    }

    await sendAdminMail({
      to: admin.email,
      subject: `Message depuis Mahdia Vacation - ${fromName}`,
      text: `De: ${fromName} <${fromEmail}>\n\n${message}`,
      html: `<p><b>De:</b> ${fromName} &lt;${fromEmail}&gt;</p><p>${message}</p>`,
    });

    res.json({ message: 'Email envoyé à l’admin' });
  } catch (err) {
    console.error('Error sending admin mail:', err);
    res.status(500).json({ error: 'Erreur lors de l’envoi du mail' });
  }
});

// ========== FORGOT PASSWORD (EMAIL OTP) ==========
router.post('/forgot-password-email', async (req, res) => {
  try {
    const { email } = req.body;
    if (!email || !email.trim()) {
      return res.status(400).json({ error: 'Email requis' });
    }

    const trimmedEmail = email.trim();
    const user = await User.findOne({
      email: { $regex: new RegExp('^' + trimmedEmail + '$', 'i') },
    });

    // Pour ne pas révéler si l'email existe ou non, on répond toujours OK
    if (!user) {
      return res.json({
        message:
          'Si un compte existe avec cet email, un code de réinitialisation a été envoyé.',
      });
    }

    // Générer OTP + expiration (10 minutes)
    const otp = generateEmailOtp();
    const expiresAt = new Date(Date.now() + 10 * 60 * 1000);

    user.resetOtp = otp;
    user.resetOtpExpiresAt = expiresAt;
    await user.save();

    // Envoyer l’OTP par email
    try {
      await sendMail({
        to: user.email,
        subject: 'Réinitialisation de mot de passe - Mahdia Vacation',
        text: `Bonjour ${user.firstname},\n\nVoici votre code de réinitialisation de mot de passe : ${otp}\nIl expire dans 10 minutes.\n\nSi vous n'êtes pas à l'origine de cette demande, ignorez cet email.\n\nMahdia Vacation`,
        html: `<p>Bonjour <b>${user.firstname}</b>,</p>
               <p>Voici votre code de réinitialisation de mot de passe :</p>
               <h2>${otp}</h2>
               <p>Il expire dans <b>10 minutes</b>.</p>
               <p>Si vous n'êtes pas à l'origine de cette demande, ignorez cet email.</p>
               <p>Mahdia Vacation</p>`,
      });
    } catch (e) {
      console.error('Erreur envoi mail reset password:', e);
    }

    return res.json({
      message:
        'Si un compte existe avec cet email, un code de réinitialisation a été envoyé.',
    });
  } catch (err) {
    console.error('forgot-password-email error:', err);
    res.status(500).json({ error: 'Erreur serveur' });
  }
});

// ========== RESET PASSWORD via EMAIL OTP ==========
router.post('/reset-password-email', async (req, res) => {
  try {
    const { email, otp, newPassword } = req.body;

    if (!email || !otp || !newPassword) {
      return res
        .status(400)
        .json({ error: 'email, otp et newPassword sont requis' });
    }

    const trimmedEmail = email.trim();
    const user = await User.findOne({
      email: { $regex: new RegExp('^' + trimmedEmail + '$', 'i') },
    });

    if (!user) {
      return res.status(400).json({ error: 'OTP invalide ou expiré' });
    }

    if (!user.resetOtp || !user.resetOtpExpiresAt) {
      return res.status(400).json({ error: 'Aucun OTP en attente' });
    }

    if (user.resetOtpExpiresAt < new Date()) {
      return res.status(400).json({ error: 'OTP expiré' });
    }

    if (user.resetOtp !== otp) {
      return res.status(400).json({ error: 'OTP invalide' });
    }

    user.password = newPassword.trim();
    user.resetOtp = undefined;
    user.resetOtpExpiresAt = undefined;

    await user.save();

    return res.json({
      message:
        'Mot de passe réinitialisé avec succès. Vous pouvez vous connecter.',
    });
  } catch (err) {
    console.error('reset-password-email error:', err);
    res
      .status(500)
      .json({ error: 'Erreur serveur lors de la réinitialisation' });
  }
});

module.exports = router;