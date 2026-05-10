import 'package:flutter/material.dart';
import '../widgets/pay_booking_button.dart';

class BookingDetailScreen extends StatelessWidget {
  final String bookingId;

  const BookingDetailScreen({
    super.key,
    required this.bookingId,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Détails de la réservation')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // TODO : afficher ici les infos de la réservation (dates, maison, prix…)

            const SizedBox(height: 24),

            // BOUTON PAIEMENT
            PayBookingButton(bookingId: bookingId),
          ],
        ),
      ),
    );
  }
}