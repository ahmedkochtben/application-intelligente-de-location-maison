import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/wallet_provider.dart';
import '../services/booking_service.dart';

class PayBookingButton extends StatefulWidget {
  final String bookingId;

  const PayBookingButton({
    super.key,
    required this.bookingId,
  });

  @override
  State<PayBookingButton> createState() => _PayBookingButtonState();
}

class _PayBookingButtonState extends State<PayBookingButton> {
  bool _isLoading = false;

  Future<void> _pay50Percent() async {
    final auth = context.read<AuthProvider>();
    final wallet = context.read<WalletProvider>();

    if (!auth.isAuthenticated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Connecte d\'abord ton compte')),
      );
      return;
    }

    final token = auth.token; // assure-toi que AuthProvider expose token
    if (token == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Token manquant')),
      );
      return;
    }

    // 1) Connecter le wallet si besoin
    if (!wallet.isConnected) {
      await wallet.connectWallet();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Wallet connecté, reclique sur Payer')),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // 2) Demander au backend combien payer en wei pour 50 %
      final amountData = await BookingService.getAmountWei(
        token: token,
        bookingId: widget.bookingId,
        paidPercent: 50,
      );

      final amountWeiStr = amountData['amountWei'] as String;
      final amountWei = BigInt.parse(amountWeiStr);

      // Adresse de destination : pour l’instant on s’envoie à soi-même pour test
      final to = wallet.address!;
      debugPrint('WC TX from=${wallet.address} to=$to value=$amountWeiStr');

      // 3) Envoyer la transaction via WalletConnect (MetaMask)
      final txHash = await wallet.sendEthTransaction(
        toAddress: to,
        amountWei: amountWei,
        // chainId: 'eip155:11155111', // si tu testes sur Sepolia
      );

      if (txHash == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Transaction rejetée ou erreur')),
        );
        return;
      }

      // 4) Dire au backend que 50 % ont été payés
      await BookingService.markBookingPaid(
        token: token,
        bookingId: widget.bookingId,
        paidPercent: 50,
        txHash: txHash,
      );

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Paiement 50 % confirmé !')),
      );
    } catch (e) {
      debugPrint('Erreur paiement 50%: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Erreur pendant le paiement')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: _isLoading ? null : _pay50Percent,
      child: _isLoading
          ? const SizedBox(
        height: 20,
        width: 20,
        child: CircularProgressIndicator(strokeWidth: 2),
      )
          : const Text('Payer 50 % du loyer'),
    );
  }
}