import 'package:flutter/material.dart';

class SalaktaPlageScreen extends StatelessWidget {
  const SalaktaPlageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Plage de Salakta'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.asset(
              'salakta/salakta3.jpg',
              height: 220,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Une plage calme et familiale',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            "La plage de Salakta est appréciée pour son calme, son sable et son eau claire. Elle reste moins touristique que d’autres grandes stations, ce qui en fait un endroit reposant.",
          ),
          const SizedBox(height: 8),
          const Text(
            "Ces dernières années, la Tunisie est souvent mise en avant pour ses plages, comme celles de Djerba, Hammamet, Mahdia ou Kerkennah. Salakta s’inscrit dans cette côte tunisienne, mais avec une ambiance plus authentique et locale.",
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.asset(
              'salakta/salakta1.jpg',
              height: 200,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
        ],
      ),
    );
  }
}
