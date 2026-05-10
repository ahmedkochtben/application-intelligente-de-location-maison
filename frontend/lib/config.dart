import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:io' show Platform;

String getBaseUrl() {
  if (kIsWeb) {
    // Flutter Web dans le navigateur
    return 'http://localhost:5000';
  }

  // Pour les applis natives (Android, Windows, etc.)
  if (Platform.isAndroid) {
    // Émulateur Android + téléphone réel sur le même Wi‑Fi
    return 'http://192.168.0.228:5000';
  }

  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    // Applications desktop
    return 'http://localhost:5000';
  }

  // Cas par défaut (iOS, etc.)
  return 'http://192.168.0.228:5000';
}