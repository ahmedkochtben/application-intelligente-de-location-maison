// backend/routes/aiSearchRoutes.js
const express = require('express');
const router = express.Router();
const House = require('../models/House');
const Booking = require('../models/Booking'); // ou Rent, selon ton projet
const dayjs = require('dayjs');

router.post('/houses', async (req, res) => {
  try {
    const {
      city,
      maxPrice,
      minRooms,
      maxDistanceToSea,
      checkIn,
      checkOut,
    } = req.body;

    const checkInDate = checkIn ? dayjs(checkIn).toDate() : null;
    const checkOutDate = checkOut ? dayjs(checkOut).toDate() : null;

    // 1) Filtrer les maisons de base
    const houseFilter = {
      isActive: true,
    };

    if (city) houseFilter.city = city;
    if (maxPrice) houseFilter.pricePerNight = { $lte: maxPrice };
    if (minRooms) houseFilter.bedrooms = { $gte: minRooms };
    if (maxDistanceToSea) houseFilter.distanceToSeaMeters = { $lte: maxDistanceToSea };

    const houses = await House.find(houseFilter).lean();

    // Si pas de dates -> on renvoie juste la liste filtrée
    if (!checkInDate || !checkOutDate) {
      return res.json({ houses, unavailable: [], checkIn: null, checkOut: null });
    }

    // 2) Récupérer toutes les réservations qui chevauchent la période
    const bookings = await Booking.find({
      houseId: { $in: houses.map((h) => h._id) },
      // Overlap: booking.checkIn < checkOut AND booking.checkOut > checkIn
      checkIn: { $lt: checkOutDate },
      checkOut: { $gt: checkInDate },
      status: { $ne: 'cancelled' },
    }).lean();

    const bookedByHouse = {};
    bookings.forEach((b) => {
      const key = b.houseId.toString();
      if (!bookedByHouse[key]) bookedByHouse[key] = [];
      bookedByHouse[key].push({
        checkIn: b.checkIn,
        checkOut: b.checkOut,
      });
    });

    // 3) Séparer maisons dispo / non dispo pour l’intervalle demandé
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

    // 4) Trier les maisons dispo par “meilleur score” (prix, chambres, distance)
    available.sort((a, b) => {
      const scoreA =
        (a.pricePerNight || 999999) * 1 +
        (a.distanceToSeaMeters || 10000) * 0.5 -
        (a.bedrooms || 0) * 50;
      const scoreB =
        (b.pricePerNight || 999999) * 1 +
        (b.distanceToSeaMeters || 10000) * 0.5 -
        (b.bedrooms || 0) * 50;
      return scoreA - scoreB;
    });

    res.json({
      checkIn: checkInDate,
      checkOut: checkOutDate,
      available,
      unavailable,
    });
  } catch (err) {
    console.error('AI search houses error:', err);
    res.status(500).json({ error: 'Erreur recherche maisons' });
  }
});

module.exports = router;
