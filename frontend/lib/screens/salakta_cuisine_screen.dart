import 'package:flutter/material.dart';

class SalaktaCuisineScreen extends StatelessWidget {
  const SalaktaCuisineScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final images = [
      'salakta/cuisine1.jpeg',
      'salakta/cuisine2.jpeg',
      'salakta/cuisine3.jpeg',
      'salakta/cuisine4.jpeg',
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cuisine de Salakta'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SizedBox(
            height: 220,
            child: PageView.builder(
              itemCount: images.length,
              controller: PageController(viewportFraction: 0.9),
              itemBuilder: (ctx, index) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.asset(
                      images[index],
                      fit: BoxFit.cover,
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Saveurs de Salakta',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            "La cuisine de Salakta s’inscrit dans la tradition tunisienne : poissons frais, fruits de mer, couscous, salades comme la slata méchouia, et pâtisseries aux amandes et au miel.",
          ),
          const SizedBox(height: 12),
          const Text(
            "Grâce à sa position côtière, les habitants de Salakta utilisent beaucoup de poissons et de produits de la mer dans leurs plats, souvent accompagnés d’huile d’olive, de harissa et d’épices locales.",
          ),
        ],
      ),
    );
  }
}
