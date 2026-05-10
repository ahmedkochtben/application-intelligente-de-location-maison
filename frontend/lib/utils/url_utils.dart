// lib/utils/url_utils.dart
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:io' show Platform;

/// Base URL principale pour tous les appels API.
///
/// - Web / Desktop : http://localhost:5000
/// - Android (émulateur + téléphone réel sur le même Wi‑Fi) : http://192.168.0.228:5000
String getBaseUrl() {
  if (kIsWeb) {
    // Flutter Web dans le navigateur
    return 'http://localhost:5000';
  }

  if (Platform.isAndroid) {
    // Émulateur Android + téléphone réel, tous les deux peuvent accéder à l'IP locale du PC
    return 'http://192.168.0.228:5000';
  }

  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    // Applications desktop
    return 'http://localhost:5000';
  }

  // Cas par défaut (iOS, etc.)
  return 'http://192.168.0.228:5000';
}

/// Corrige une URL renvoyée par le backend qui contient encore "localhost"
/// pour qu'elle soit accessible depuis Android (émulateur / téléphone).
///
/// Exemple : "http://localhost:5000/uploads/image.jpg"
/// devient   "http://192.168.0.228:5000/uploads/image.jpg" sur Android.
String fixLocalhostUrl(String url) {
  final String base = getBaseUrl();
  return url
      .replaceFirst('http://localhost:5000', base)
      .replaceFirst('http://127.0.0.1:5000', base);
}