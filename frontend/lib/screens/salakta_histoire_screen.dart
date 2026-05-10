import 'package:flutter/material.dart';

class SalaktaHistoireScreen extends StatelessWidget {
  const SalaktaHistoireScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Histoire & peuple de Salakta'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.asset(
              'salakta/salakta2.jpg',
              height: 220,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Salakta, entre histoire et quotidien',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            "Salakta est un village côtier de Tunisie, situé au sud de Mahdia. Le site est connu depuis l’Antiquité sous le nom de Sullecthum, un ancien port romain important pour le commerce.",
          ),
          const SizedBox(height: 8),
          const Text(
            "Des mosaïques et vestiges archéologiques découverts dans la région témoignent de cette histoire, et un musée archéologique de Salakta présente une partie de ce patrimoine.",
          ),
          const SizedBox(height: 8),
          const Text(
            "Aujourd’hui, les habitants de Salakta vivent principalement de la pêche, de l’agriculture et d’un tourisme encore familial. Le village garde une ambiance calme, avec des traditions tunisiennes bien présentes.",
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.asset(
              'salakta/salakta4.jpg',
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
