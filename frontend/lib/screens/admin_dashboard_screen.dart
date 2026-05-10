import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/house_provider.dart';
import '../models/house.dart';
import 'signup_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  @override
  void initState() {
    super.initState();
    final auth = Provider.of<AuthProvider>(context, listen: false);
    Future.microtask(() {
      final houseProvider = Provider.of<HouseProvider>(context, listen: false);
      houseProvider.fetchPendingHouses(auth.token!);
      houseProvider.fetchMyValidatedHouses(auth.token!);
      houseProvider.fetchDeleteRequests(auth.token!);
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final houseProvider = Provider.of<HouseProvider>(context);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Admin Console'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Pending Verification'),
              Tab(text: 'My Validations'),
              Tab(text: 'Deletion Requests'),
            ],
            indicatorColor: Colors.blue,
            labelStyle: TextStyle(fontWeight: FontWeight.bold),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.person_add_rounded),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => const SignupScreen(isAddingAdmin: true)),
              ),
            ),
          ],
        ),
        body: TabBarView(
          children: [
            // Tab 1: Pending Houses
            Column(
              children: [
                _buildStatsHeader('Pending Properties',
                    houseProvider.pendingHouses.length, Colors.amber),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () async =>
                        await houseProvider.fetchPendingHouses(auth.token!),
                    child: houseProvider.pendingHouses.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(
                                  height: 200,
                                  child: Center(
                                      child: Text(
                                          'All properties are verified! ✨')))
                            ],
                          )
                        : _buildHouseList(houseProvider.pendingHouses,
                            isPending: true),
                  ),
                ),
              ],
            ),
            // Tab 2: My Validations
            Column(
              children: [
                _buildStatsHeader('My Contributions',
                    houseProvider.myValidatedHouses.length, Colors.blue),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () async =>
                        await houseProvider.fetchMyValidatedHouses(auth.token!),
                    child: houseProvider.myValidatedHouses.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(
                                  height: 200,
                                  child: Center(
                                      child: Text(
                                          'Vous n\'avez approuvé aucune maison.')))
                            ],
                          )
                        : _buildHouseList(houseProvider.myValidatedHouses,
                            isPending: false),
                  ),
                ),
              ],
            ),

            // Tab 3: Deletion Requests
            Column(
              children: [
                _buildStatsHeader('Requests to Delete',
                    houseProvider.deleteRequests.length, Colors.red),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () async =>
                        await houseProvider.fetchDeleteRequests(auth.token!),
                    child: houseProvider.deleteRequests.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(
                                  height: 200,
                                  child: Center(
                                      child: Text('No deletion requests')))
                            ],
                          )
                        : _buildDeletionRequestList(
                            houseProvider.deleteRequests),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHouseList(List<House> houses, {required bool isPending}) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final houseProvider = Provider.of<HouseProvider>(context, listen: false);

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: houses.length,
      itemBuilder: (ctx, i) {
        final house = houses[i];
        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(house.title,
                              style: Theme.of(context).textTheme.titleLarge),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: (isPending ? Colors.amber : Colors.green)
                                .withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(isPending ? 'PENDING' : 'APPROVED',
                              style: TextStyle(
                                  color:
                                      isPending ? Colors.amber : Colors.green,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildInfoRow(
                        Icons.person_outline, house.ownerName ?? 'Unknown'),
                    _buildInfoRow(
                        Icons.phone_outlined, house.ownerPhone ?? 'No phone'),
                    _buildInfoRow(
                        Icons.attach_money_rounded, '${house.price} DT/mo'),
                    _buildInfoRow(Icons.waves_rounded,
                        '${house.distanceFromSea}m from sea'),
                  ],
                ),
              ),
              if (isPending)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.02),
                    borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(24)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextButton.icon(
                          onPressed: () async {
                            try {
                              await houseProvider.validateHouse(
                                  house.id, 'rejected', auth.token!);
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(const SnackBar(
                                content: Text('Maison rejetée'),
                                backgroundColor: Colors.redAccent,
                              ));
                            } catch (e) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(SnackBar(
                                content: Text('Erreur : $e'),
                                backgroundColor: Colors.redAccent,
                              ));
                            }
                          },
                          icon: const Icon(Icons.close_rounded,
                              color: Colors.red),
                          label: const Text('Reject',
                              style: TextStyle(color: Colors.red)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            try {
                              await houseProvider.validateHouse(
                                  house.id, 'approved', auth.token!);
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(const SnackBar(
                                content: Text('Maison approuvée'),
                                backgroundColor: Colors.green,
                              ));
                            } catch (e) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(SnackBar(
                                content: Text('Erreur : $e'),
                                backgroundColor: Colors.redAccent,
                              ));
                            }
                          },
                          label: const Text('Approve'),
                          icon: const Icon(Icons.check_rounded),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            minimumSize: const Size(0, 48),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDeletionRequestList(List<House> houses) {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final houseProvider = Provider.of<HouseProvider>(context, listen: false);

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: houses.length,
      itemBuilder: (ctx, i) {
        final house = houses[i];
        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(house.title,
                              style: Theme.of(context).textTheme.titleLarge),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.red.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text('DELETE REQUEST',
                              style: TextStyle(
                                  color: Colors.red,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildInfoRow(
                        Icons.person_outline, house.ownerName ?? 'Unknown'),
                    _buildInfoRow(
                        Icons.attach_money_rounded, '${house.price} DT/mo'),
                    _buildInfoRow(Icons.waves_rounded,
                        '${house.distanceFromSea}m from sea'),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.02),
                  borderRadius:
                      const BorderRadius.vertical(bottom: Radius.circular(24)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextButton.icon(
                        onPressed: () async {
                          try {
                            await houseProvider.rejectDeleteHouse(
                                house.id, auth.token!);
                            ScaffoldMessenger.of(context)
                                .showSnackBar(const SnackBar(
                              content: Text('Rejet de suppression effectué'),
                              backgroundColor: Colors.orangeAccent,
                            ));
                          } catch (e) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              content: Text('Erreur : $e'),
                              backgroundColor: Colors.redAccent,
                            ));
                          }
                        },
                        icon:
                            const Icon(Icons.close_rounded, color: Colors.red),
                        label: const Text('Reject',
                            style: TextStyle(color: Colors.red)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          try {
                            await houseProvider.approveDeleteHouse(
                                house.id, auth.token!);
                            ScaffoldMessenger.of(context)
                                .showSnackBar(const SnackBar(
                              content: Text('Suppression approuvée'),
                              backgroundColor: Colors.green,
                            ));
                          } catch (e) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              content: Text('Erreur : $e'),
                              backgroundColor: Colors.redAccent,
                            ));
                          }
                        },
                        label: const Text('Approve & Delete'),
                        icon: const Icon(Icons.delete_forever_rounded),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          minimumSize: const Size(0, 48),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatsHeader(String title, int count, Color color) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: TextStyle(
                    color: color, fontWeight: FontWeight.bold, fontSize: 12)),
            const SizedBox(height: 4),
            Text('$count',
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.white.withOpacity(0.5)),
          const SizedBox(width: 8),
          Text(text, style: TextStyle(color: Colors.white.withOpacity(0.7))),
        ],
      ),
    );
  }
}
