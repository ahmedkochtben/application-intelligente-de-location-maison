import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:walletconnect_flutter_v2/walletconnect_flutter_v2.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../config.dart' hide getBaseUrl;

import '../utils/url_utils.dart';

import '../models/house.dart';
import '../providers/auth_provider.dart';
import '../providers/chat_provider.dart';
import '../providers/house_provider.dart';
import '../providers/wallet_provider.dart';
import 'chat_room_screen.dart';

class HouseDetailScreen extends StatefulWidget {
  final House house;
  const HouseDetailScreen({super.key, required this.house});

  @override
  State<HouseDetailScreen> createState() => _HouseDetailScreenState();
}

class _HouseDetailScreenState extends State<HouseDetailScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(
          () => Provider.of<AuthProvider>(context, listen: false).fetchAdminInfo(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final admin = auth.publicAdmin;
    final walletProv = Provider.of<WalletProvider>(context);

    return Scaffold(
      backgroundColor: BeachVibes.background,
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverAppBar(
                backgroundColor: BeachVibes.surface,
                foregroundColor: Colors.white,
                pinned: true,
                elevation: 0.5,
                title: Text(
                  widget.house.title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              SliverToBoxAdapter(
                child: Container(
                  color: BeachVibes.background,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 20,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 900),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: BeachVibes.primary.withOpacity(0.2),
                                child: Text(
                                  (widget.house.ownerName.isNotEmpty
                                      ? widget.house.ownerName[0]
                                      : 'O')
                                      .toUpperCase(),
                                  style: const TextStyle(
                                    color: BeachVibes.primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  auth.user?.role == 'admin' 
                                      ? 'Propriétaire: ${widget.house.ownerName}'
                                      : 'Géré par ${widget.house.adminName ?? 'Admin'}',
                                  style: const TextStyle(
                                    color: BeachVibes.textSecondary,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          _buildDetailsCard(),
                          const SizedBox(height: 16),
                          _buildDescriptionCard(),
                          const SizedBox(height: 16),
                          _buildAdditionalFeatures(),
                          const SizedBox(height: 20),
                          _buildContactSection(context, admin, auth),
                          const SizedBox(height: 80),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          _buildBottomBar(context, auth, admin, walletProv),
        ],
      ),
    );
  }

  // ---------- BOTTOM BAR ----------
  Widget _buildBottomBar(
      BuildContext context,
      AuthProvider auth,
      Map<String, dynamic>? admin,
      WalletProvider walletProv,
      ) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: BeachVibes.surface,
          border: const Border(
            top: BorderSide(color: Color(0xFFE5E7EB), width: 1),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'À partir de',
                    style: TextStyle(
                      color: Color(0xFF9CA3AF),
                      fontSize: 11,
                    ),
                  ),
                  Text(
                    '${widget.house.price} DT / mois',
                    style: const TextStyle(
                      color: Color(0xFF111827),
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: () async {
                      final uri = await walletProv.connectWallet();
                      if (uri != null) {
                        if (!mounted) return;
                        showDialog(
                          context: context,
                          builder: (ctx) {
                            return AlertDialog(
                              title: const Text('Scanner avec MetaMask'),
                              content: SingleChildScrollView(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SizedBox(
                                      height: 240,
                                      width: 240,
                                      child: Center(
                                        child: QrImageView(
                                          data: uri.toString(),
                                          version: QrVersions.auto,
                                          size: 220,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'Ouvre MetaMask sur ton téléphone,\n'
                                          'choisis "Scanner un code QR"\n'
                                          'et scanne ce code pour te connecter.',
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.of(ctx).pop(),
                                  child: const Text('Fermer'),
                                ),
                              ],
                            );
                          },
                        );
                      } else {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Erreur de connexion WalletConnect',
                            ),
                          ),
                        );
                      }
                    },
                    child: Text(
                      walletProv.isConnected
                          ? 'Wallet: ${walletProv.address!.substring(0, 6)}...'
                          : 'Connecter mon wallet',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              // ======= BOUTON RÉSERVER =======
              SizedBox(
                height: 44,
                child: ElevatedButton(
                  onPressed: () => _onReservePressed(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: BeachVibes.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 0,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Réserver',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // ======= BOUTON CONTACTER =======
              SizedBox(
                height: 44,
                child: ElevatedButton.icon(
                onPressed: () {
                    // Pour le client, le contact est l'admin qui a validé
                    final adminId = widget.house.adminName != null ? 
                        (admin?['_id'] ?? auth.publicAdmin?['_id'] ?? '') : '';
                    
                    if (adminId.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Admin info not available')),
                      );
                      return;
                    }

                    if (adminId == auth.user?.id) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Impossible de démarrer un chat avec vous‑même'),
                        ),
                      );
                      return;
                    }
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ChatRoomScreen(
                          receiverId: adminId,
                          receiverName: widget.house.adminName ?? 'Admin',
                        ),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: BeachVibes.surfaceLight,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 0,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.chat_bubble_outline_rounded),
                  label: const Text(
                    'Contacter',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _onReservePressed(BuildContext context) async {
    final authProv = Provider.of<AuthProvider>(context, listen: false);
    final wallet = Provider.of<WalletProvider>(context, listen: false);

    if (authProv.token == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez vous connecter pour réserver'),
        ),
      );
      return;
    }

    if (!wallet.isConnected || wallet.web3App == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez d’abord connecter votre wallet'),
        ),
      );
      return;
    }

    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 1),
    );
    if (picked == null) return;

    try {
      final houseProv = Provider.of<HouseProvider>(context, listen: false);

      // 1) Création de la réservation
      final result = await houseProv.createBooking(
        houseId: widget.house.id,
        startDate: picked.start,
        endDate: picked.end,
        token: authProv.token!,
      );

      final booking = result['booking'];
      final bookingId = booking['_id'];
      final total = booking['totalPriceAfterDiscount'];
      final discount = booking['discountPercent'];

      final rent = result['rent'];
      final contractAddress =
          (rent['contractAddress'] as String?) ??
              '0x70dB15A05baC95A601E1dde4eDee94242933b170';

      // 2) Récupérer amountWei (50 %)
      final amountWeiStr = await houseProv.fetchAmountWei(
        bookingId: bookingId,
        paidPercent: 50,
        token: authProv.token!,
      );

      final amountWei = BigInt.parse(amountWeiStr);
      final halfAmountHex = '0x${amountWei.toRadixString(16)}';

      final fromAddress = wallet.address!;
      final toAddress = contractAddress;

      debugPrint(
        'WC TX from=$fromAddress to=$toAddress value=$halfAmountHex',
      );

      final wc = wallet.web3App;
      if (wc == null || !wallet.hasActiveSession) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Aucune session WalletConnect active. Connectez votre wallet.',
            ),
          ),
        );
        return;
      }

      final sessions = wc.sessions.getAll();
      if (sessions.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Aucune session WalletConnect active. Reconnectez votre wallet.',
            ),
          ),
        );
        return;
      }
      final session = sessions.first;

      final txRequest = {
        'from': fromAddress,
        'to': toAddress,
        'value': halfAmountHex,
      };

      final dynamic txHash = await wc.request(
        topic: session.topic,
        chainId: 'eip155:1', // Ethereum mainnet
        request: SessionRequestParams(
          method: 'eth_sendTransaction',
          params: [txRequest],
        ),
      );

      debugPrint('Wallet txHash: $txHash');

      // 3) Informer le backend que 50 % est payé
      await houseProv.markBookingPaid(
        bookingId: bookingId,
        paidPercent: 50,
        txHash: txHash as String,
        token: authProv.token!,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Réservation créée, acompte 50% payé : total $total DT (remise $discount%)\nTx: $txHash',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Erreur réservation/paiement via wallet : $e',
          ),
        ),
      );
    }
  }

  // ---------- DETAILS CARD (avec image corrigée) ----------
  Widget _buildDetailsCard() {
    final hasImage =
        widget.house.images.isNotEmpty && widget.house.images.first.isNotEmpty;

    String? imageUrl;
    if (hasImage) {
      // On corrige localhost -> baseUrl / 10.0.2.2
      final raw = widget.house.images.first;
      imageUrl = fixLocalhostUrl(
        raw.replaceFirst(
          'http://localhost:5000',
          getBaseUrl(),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            flex: 4,
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: hasImage && imageUrl != null
                    ? Image.network(
                  imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (ctx, error, stack) {
                    return Container(
                      color: const Color(0xFFE2E8F0),
                      child: const Icon(
                        Icons.house_rounded,
                        color: Colors.white54,
                        size: 40,
                      ),
                    );
                  },
                )
                    : Container(
                  color: const Color(0xFFE2E8F0),
                  child: const Icon(
                    Icons.house_rounded,
                    color: Colors.white54,
                    size: 40,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Flexible(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        widget.house.title,
                        style: const TextStyle(
                          color: Color(0xFF111827),
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${widget.house.price} DT',
                          style: const TextStyle(
                            fontSize: 18,
                            color: Color(0xFF2563EB),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Text(
                          'par mois',
                          style: TextStyle(
                            color: Color(0xFF6B7280),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _buildDetailChip(
                      Icons.king_bed_rounded,
                      '${widget.house.bedrooms} chambres',
                    ),
                    if (widget.house.hasAC)
                      _buildDetailChip(
                        Icons.ac_unit_rounded,
                        'Climatisation',
                      ),
                    _buildDetailChip(
                      Icons.waves_rounded,
                      '${widget.house.distanceFromSea}m de la mer',
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 18,
                      color: Color(0xFF6B7280),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        widget.house.ownerAddress ??
                            widget.house.adminAddress ??
                            'Adresse non fournie',
                        style: const TextStyle(
                          color: Color(0xFF4B5563),
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDescriptionCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Description',
            style: TextStyle(
              color: Color(0xFF111827),
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            widget.house.description,
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF4B5563),
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdditionalFeatures() {
    if (widget.house.dynamicFields == null ||
        widget.house.dynamicFields!.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Équipements & plus',
            style: TextStyle(
              color: Color(0xFF111827),
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          ...widget.house.dynamicFields!.entries.map(
                (e) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    size: 18,
                    color: Color(0xFF22C55E),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${e.key}: ${e.value}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF4B5563),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFE5F0FF),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: const Color(0xFF2563EB)),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF1E3A8A),
              fontWeight: FontWeight.w500,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactSection(
      BuildContext context,
      Map<String, dynamic>? admin,
      AuthProvider auth,
      ) {
    final adminName = widget.house.adminName ??
        (admin != null
            ? '${admin['firstname']} ${admin['lastname']}'
            : 'Admin');
    final adminEmail =
        widget.house.adminEmail ?? (admin != null ? admin['email'] : '...');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Contact',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 12),
          if (auth.user?.role == 'admin') ...[
            _buildInfoRow(
              Icons.person_outline_rounded,
              'Propriétaire',
              widget.house.ownerName,
            ),
            if (widget.house.ownerPhone != null)
              _buildInfoRow(
                Icons.phone_outlined,
                'Téléphone Proprio',
                widget.house.ownerPhone!,
              ),
            const Divider(height: 28, color: Color(0xFFE5E7EB)),
          ],
          _buildInfoRow(
            Icons.admin_panel_settings_outlined,
            'Gestionnaire (Admin)',
            adminName,
          ),
          _buildInfoRow(
            Icons.alternate_email_rounded,
            'Email Contact',
            adminEmail,
          ),
          const SizedBox(height: 8),
          if (widget.house.adminPhone != null)
            _buildInfoRow(
              Icons.phone_iphone_rounded,
              'Téléphone Contact',
              widget.house.adminPhone!,
            ),
          const SizedBox(height: 16),
          if (auth.user?.id == widget.house.ownerId)
            OutlinedButton.icon(
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Demander la suppression'),
                    content: const Text(
                      'Voulez‑vous envoyer une demande de suppression à l\'administrateur ? La suppression sera effective après approbation.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: const Text('Annuler'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(true),
                        child: const Text('Envoyer'),
                      ),
                    ],
                  ),
                );
                if (confirm != true) return;

                try {
                  final authProv = Provider.of<AuthProvider>(
                    context,
                    listen: false,
                  );
                  final houseProv = Provider.of<HouseProvider>(
                    context,
                    listen: false,
                  );
                  final chat = Provider.of<ChatProvider>(
                    context,
                    listen: false,
                  );

                  await houseProv.requestDeleteHouse(
                    widget.house.id,
                    authProv.token!,
                  );

                  final adminId = admin?['_id'] ?? '';
                  final message =
                      'Demande de suppression pour l\'annonce "${widget.house.title}" (id: ${widget.house.id})';
                  if (adminId.isNotEmpty) {
                    chat.sendMessage(authProv.user!.id, adminId, message);
                  }

                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Demande envoyée — en attente d\'approbation',
                      ),
                    ),
                  );
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Erreur: $e')),
                  );
                }
              },
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: Colors.redAccent,
              ),
              label: const Text(
                'Demander suppression',
                style: TextStyle(color: Colors.redAccent),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
                side: const BorderSide(color: Colors.redAccent),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 18, color: const Color(0xFF6B7280)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFF9CA3AF),
                    fontSize: 11,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    color: Color(0xFF111827),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}