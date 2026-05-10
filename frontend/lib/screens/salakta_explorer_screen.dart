import 'package:flutter/material.dart';

class SalaktaExplorerScreen extends StatelessWidget {
  const SalaktaExplorerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Explorer Salakta'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Image de Salakta en haut
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.asset(
              'salakta/salakta1.jpg',
              height: 200,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Découvrez Salakta',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            "Salakta est un village côtier de Tunisie, connu pour son histoire antique, sa plage calme et sa cuisine typique.",
          ),
          const SizedBox(height: 24),

          _SalaktaCard(
            title: 'Cuisine de Salakta',
            subtitle: 'Spécialités locales et cuisine tunisienne',
            imagePath: 'salakta/cuisine1.jpeg',
            onTap: () {
              Navigator.of(context).pushNamed('/salakta-cuisine');
            },
          ),
          const SizedBox(height: 16),
          _SalaktaCard(
            title: 'Histoire & Peuple',
            subtitle: 'Origines, culture et musée archéologique',
            imagePath: 'salakta/salakta2.jpg',
            onTap: () {
              Navigator.of(context).pushNamed('/salakta-histoire');
            },
          ),
          const SizedBox(height: 16),
          _SalaktaCard(
            title: 'Plage de Salakta',
            subtitle: 'Une des belles plages familiales de Tunisie',
            imagePath: 'salakta/salakta3.jpg',
            onTap: () {
              Navigator.of(context).pushNamed('/salakta-plage');
            },
          ),
        ],
      ),
    );
  }
}

class _SalaktaCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String imagePath;
  final VoidCallback onTap;

  const _SalaktaCard({
    required this.title,
    required this.subtitle,
    required this.imagePath,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(16),
              ),
              child: Image.asset(
                imagePath,
                width: 110,
                height: 90,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 4,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.grey.shade700,
                        fontSize: 13,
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
  }
}
