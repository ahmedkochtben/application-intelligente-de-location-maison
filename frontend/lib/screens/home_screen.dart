import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/house_provider.dart';
import 'house_detail_screen.dart';
import 'add_house_screen.dart';
import 'admin_dashboard_screen.dart';
import 'chat_list_screen.dart';
import '../providers/chat_provider.dart';
import '../models/house.dart';
import 'chat_room_screen.dart';
import 'package:flutter/services.dart';
import 'ai_chat_screen.dart';
import 'package:frontend/utils/url_utils.dart';
import '../providers/wallet_provider.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final houseProvider =
      Provider.of<HouseProvider>(context, listen: false);

      if (auth.user?.role == 'admin') {
        houseProvider.fetchMyValidatedHouses(auth.token!);
      } else {
        houseProvider.fetchHouses();
      }

      if (auth.isAuthenticated) {
        final chatProvider = Provider.of<ChatProvider>(context, listen: false);
        chatProvider.initSocket(auth.user!.id, auth.token!);
        chatProvider.fetchConversations(auth.token!);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final houseProvider = Provider.of<HouseProvider>(context);
    final wallet = Provider.of<WalletProvider>(context);

    final isAdmin = auth.user?.role == 'admin';
    final displayHouses =
    isAdmin ? houseProvider.myValidatedHouses : houseProvider.houses;

    final size = MediaQuery.of(context).size;
    final isDesktop = size.width > 800;
    final chatProvider = Provider.of<ChatProvider>(context);
    final unreadCount = chatProvider.totalUnreadCount;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Salakta Beach Vibes',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 24),
        ),
        centerTitle: false,
        actions: [
          IconButton(
            onPressed: () {
              Navigator.of(context).pushNamed('/salakta-explorer');
            },
            icon: const Icon(Icons.explore),
            tooltip: 'Explorer Salakta',
          ),
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ChatListScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.chat_bubble_outline),
                tooltip: 'Messages',
              ),
              if (unreadCount > 0)
                Positioned(
                  right: 4,
                  top: 4,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 18,
                      minHeight: 18,
                    ),
                    child: Text(
                      unreadCount > 9 ? '+9' : '$unreadCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              if (value == 'admin') {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const AdminDashboardScreen(),
                  ),
                );
              } else if (value == 'ai') {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const AiChatScreen(),
                  ),
                );
              } else if (value == 'logout') {
                Provider.of<ChatProvider>(context, listen: false).disconnect();
                auth.logout();
              }
            },
            itemBuilder: (ctx) => [
              if (auth.user?.role == 'admin')
                const PopupMenuItem(
                  value: 'admin',
                  child: Text('Admin'),
                ),
              const PopupMenuItem(
                value: 'ai',
                child: Text('AI Chat'),
              ),
              const PopupMenuItem(
                value: 'logout',
                child: Text('Logout'),
              ),
            ],
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.network(
              'https://images.unsplash.com/photo-1510414842594-a61c69b5ae57?auto=format&fit=crop&w=1920&q=80',
              fit: BoxFit.cover,
            ),
          ),
          Positioned.fill(
            child: Container(
              color: BeachVibes.background.withOpacity(0.75),
            ),
          ),
          SafeArea(
            child: Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Text(
                          wallet.isConnected
                              ? 'Wallet connecté: ${wallet.address}'
                              : 'Wallet non connecté',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: displayHouses.isEmpty
                          ? Center(
                        child: Text(
                          isAdmin
                              ? 'Vous n\'avez approuvé aucune maison.'
                              : 'No houses available.',
                          style: const TextStyle(color: Colors.white),
                        ),
                      )
                          : ListView.builder(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 24,
                        ),
                        itemCount: displayHouses.length,
                        itemBuilder: (ctx, i) {
                          final house = displayHouses[i];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 24),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.08),
                                width: 1.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.35),
                                  blurRadius: 18,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: Material(
                                color: BeachVibes.surface
                                    .withOpacity(0.95),
                                child: InkWell(
                                  onTap: () =>
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              HouseDetailScreen(house: house),
                                        ),
                                      ),
                                  child: isDesktop
                                      ? SizedBox(
                                    height: 260,
                                    child: Row(
                                      crossAxisAlignment:
                                      CrossAxisAlignment
                                          .stretch,
                                      children:
                                      _buildHouseCardContent(
                                        house,
                                        isRow: true,
                                      ),
                                    ),
                                  )
                                      : Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children:
                                    _buildHouseCardContent(
                                      house,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: ElevatedButton(
                        onPressed: () async {
                          if (!wallet.isConnected) {
                            await wallet.connectWallet();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Wallet connecté, reclique sur TEST Paiement',
                                ),
                              ),
                            );
                            return;
                          }

                          final amountWei =
                          BigInt.from(100000000000000); // 0.0001 ETH

                          final txHash = await wallet.sendEthTransaction(
                            toAddress: wallet.address!,
                            amountWei: amountWei,
                            // chainId: 'eip155:11155111',
                          );

                          if (txHash == null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Transaction rejetée ou erreur (voir logs)',
                                ),
                              ),
                            );
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Tx envoyée: $txHash'),
                              ),
                            );
                          }
                        },
                        child:
                        const Text('TEST Paiement ETH (vers moi-même)'),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: auth.user?.role == 'client'
          ? FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const AddHouseScreen(),
          ),
        ),
        label: const Text('Add Property'),
        icon: const Icon(Icons.add),
        backgroundColor: BeachVibes.primary,
      )
          : null,
    );
  }

  List<Widget> _buildHouseCardContent(House house, {bool isRow = false}) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final imageWidget = SizedBox(
      width: isRow ? 320 : double.infinity,
      height: isRow ? double.infinity : 210,
      child: ClipRRect(
        borderRadius: isRow
            ? const BorderRadius.only(
          topLeft: Radius.circular(24),
          bottomLeft: Radius.circular(24),
        )
            : const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: house.images.isNotEmpty
                  ? Image.network(
                fixLocalhostUrl(house.images[0]),
                fit: BoxFit.cover,
                errorBuilder:
                    (context, error, stackTrace) => Container(
                  color: const Color(0xFF334155),
                  child: const Icon(
                    Icons.broken_image,
                    color: Colors.white24,
                    size: 40,
                  ),
                ),
              )
                  : Container(
                color: const Color(0xFF334155),
                child: const Icon(
                  Icons.house_rounded,
                  color: Colors.white24,
                  size: 40,
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 70,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Color(0xCC0A1628),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.7),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.waves,
                      size: 14,
                      color: BeachVibes.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${house.distanceFromSea}m',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 12,
              top: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: Colors.white24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(
                      Icons.verified_rounded,
                      size: 14,
                      color: BeachVibes.success,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Verified',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final detailsChild = Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  house.title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${house.price} DT',
                    style: TextStyle(
                      fontSize: 18,
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Text(
                    'par mois',
                    style: TextStyle(
                      color: Color(0xFF94A3B8),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _buildAmenityBadge(
                Icons.king_bed_outlined,
                '${house.bedrooms} chambres',
              ),
              const SizedBox(width: 8),
              if (house.hasAC)
                _buildAmenityBadge(Icons.ac_unit, 'Climatisé'),
            ],
          ),
          const SizedBox(height: 10),
          if (house.description.isNotEmpty)
            Text(
              house.description,
              style: const TextStyle(
                color: Color(0xFFCBD5E1),
                fontSize: 13,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 16,
                color: Color(0xFF94A3B8),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  (auth.user?.role == 'admin')
                      ? (house.ownerAddress ?? 'Adresse proprio non fournie')
                      : (house.adminAddress ?? 'Adresse admin non fournie'),
                  style: const TextStyle(
                    color: Color(0xFFCBD5E1),
                    fontSize: 12,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: BeachVibes.surface,
                    child: Text(
                      (house.adminName ?? 'A')[0].toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    house.adminName ?? 'Admin',
                    style: const TextStyle(
                      color: Color(0xFF94A3B8),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    iconSize: 20,
                    onPressed: () {
                      final adminId = Provider.of<AuthProvider>(
                        context,
                        listen: false,
                      ).publicAdmin?['_id'] ??
                          '';
                      final currentUserId =
                          Provider.of<AuthProvider>(context,
                              listen: false)
                              .user
                              ?.id;
                      if (adminId.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Admin info not available'),
                          ),
                        );
                        return;
                      }
                      if (adminId == currentUserId) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Impossible de démarrer un chat avec vous‑même',
                            ),
                          ),
                        );
                        return;
                      }
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ChatRoomScreen(
                            receiverId: adminId,
                            receiverName: house.adminName ?? 'Admin',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.chat_bubble_outline,
                      color: BeachVibes.primary,
                    ),
                    tooltip: 'Contacter l’admin',
                  ),
                  if (house.adminPhone != null)
                    IconButton(
                      padding: const EdgeInsets.only(left: 4),
                      constraints: const BoxConstraints(),
                      iconSize: 18,
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: house.adminPhone!),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Numéro copié'),
                          ),
                        );
                      },
                      icon: const Icon(
                        Icons.copy,
                        color: Color(0xFF94A3B8),
                      ),
                      tooltip: 'Copier le numéro',
                    ),
                  if (Provider.of<AuthProvider>(context, listen: false)
                      .user
                      ?.id ==
                      house.ownerId)
                    IconButton(
                      padding: const EdgeInsets.only(left: 4),
                      constraints: const BoxConstraints(),
                      iconSize: 18,
                      onPressed: () async {
                        final auth = Provider.of<AuthProvider>(
                          context,
                          listen: false,
                        );
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title:
                            const Text('Demander la suppression'),
                            content: const Text(
                              'Voulez‑vous demander à l\'admin d\'approuver la suppression de cette annonce ?',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () =>
                                    Navigator.of(ctx).pop(false),
                                child: const Text('Annuler'),
                              ),
                              TextButton(
                                onPressed: () =>
                                    Navigator.of(ctx).pop(true),
                                child: const Text('Oui'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed != true) return;
                        try {
                          final houseProv =
                          Provider.of<HouseProvider>(context,
                              listen: false);
                          final chat = Provider.of<ChatProvider>(
                            context,
                            listen: false,
                          );
                          await houseProv.requestDeleteHouse(
                            house.id,
                            auth.token!,
                          );
                          final adminId =
                              auth.publicAdmin?['_id'] ?? '';
                          if (adminId.isNotEmpty) {
                            chat.sendMessage(
                              auth.user!.id,
                              adminId,
                              'Demande de suppression pour l\'annonce "${house.title}"',
                            );
                          }
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Demande de suppression envoyée',
                              ),
                            ),
                          );
                        } catch (e) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content:
                              Text('Erreur : $e'),
                            ),
                          );
                        }
                      },
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Colors.redAccent,
                      ),
                      tooltip: 'Demander suppression',
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    if (isRow) {
      return [
        imageWidget,
        Expanded(child: detailsChild),
      ];
    }

    return [
      imageWidget,
      detailsChild,
    ];
  }

  Widget _buildAmenityBadge(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: const Color(0xFF94A3B8)),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFCBD5E1),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}