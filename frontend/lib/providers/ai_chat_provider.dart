import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../utils/url_utils.dart';
class AiMessage {
  final bool fromUser;
  final String text;

  AiMessage({required this.fromUser, required this.text});
}

enum AiChatStep {
  askBudget,
  askDistance,
  askPeople,
  askPeriod,
  readyToSearch,
}

class AiChatProvider with ChangeNotifier {
  final List<AiMessage> _messages = [];

  List<AiMessage> get messages => List.unmodifiable(_messages);

  // On n’utilise plus une URL codée en dur ici
  // String get _baseUrl =>
  //     kIsWeb ? 'http://localhost:5000' : 'http://10.0.2.2:5000';

  // État de la conversation (filtres)
  AiChatStep _step = AiChatStep.askBudget;
  double? _maxPrice;
  double? _maxDistance;
  int? _people;
  DateTime? _checkIn;
  DateTime? _checkOut;

  AiChatStep get step => _step;

  void addUserMessage(String text) {
    _messages.add(AiMessage(fromUser: true, text: text));
    notifyListeners();
  }

  void addAiMessage(String text) {
    _messages.add(AiMessage(fromUser: false, text: text));
    notifyListeners();
  }

  void resetConversation() {
    _messages.clear();
    _step = AiChatStep.askBudget;
    _maxPrice = null;
    _maxDistance = null;
    _people = null;
    _checkIn = null;
    _checkOut = null;
    notifyListeners();
  }

  // Appelé par l’écran quand l’utilisateur envoie un texte
  Future<void> handleUserInput(String text) async {
    addUserMessage(text);

    switch (_step) {
      case AiChatStep.askBudget:
        final value = _parseDouble(text);
        if (value == null) {
          addAiMessage(
              "Je n'ai pas bien compris ton budget. Donne un nombre, par exemple 150 TND/nuit.");
          return;
        }
        _maxPrice = value;

        // 1) Après budget : afficher TOUTES les maisons et indiquer celles qui respectent le budget
        await _queryBackendAndAnswer(
          userQuestion:
          "Le client vient de donner son budget maximum par nuit: $_maxPrice TND. "
              "Affiche toutes les maisons avec leurs prix et explique clairement lesquelles rentrent dans ce budget ou non.",
        );

        _step = AiChatStep.askDistance;
        addAiMessage(
            "Merci ! 👍 Maintenant, quelle est la distance maximale de la plage ? (en mètres, par exemple 500)");
        break;

      case AiChatStep.askDistance:
        final value = _parseDouble(text);
        if (value == null) {
          addAiMessage(
              "Je n'ai pas bien compris la distance. Donne un nombre en mètres, par exemple 300.");
          return;
        }
        _maxDistance = value;

        // 2) Après distance : filtrer par budget + distance
        await _queryBackendAndAnswer(
          userQuestion:
          "Le client vient de donner la distance maximale de la plage: $_maxDistance mètres. "
              "Affiche les maisons qui respectent le budget et cette distance, et explique pourquoi certaines sont éliminées.",
        );

        _step = AiChatStep.askPeople;
        addAiMessage(
            "Parfait. Combien de personnes/chambres tu veux ? (par exemple 4 personnes, 2 chambres)");
        break;

      case AiChatStep.askPeople:
        final value = _parseInt(text);
        if (value == null) {
          addAiMessage(
              "Je n'ai pas bien compris le nombre de personnes. Donne un nombre, par exemple 4.");
          return;
        }
        _people = value;

        // 3) Après personnes : filtrer budget + distance + personnes
        await _queryBackendAndAnswer(
          userQuestion:
          "Le client vient de donner le nombre de personnes/chambres: $_people. "
              "Affiche les maisons qui respectent le budget, la distance et ce nombre de personnes, "
              "et explique pourquoi les autres ne conviennent pas.",
        );

        _step = AiChatStep.askPeriod;
        addAiMessage(
            "Top. Donne-moi maintenant la période exacte, par exemple : \"du 10-08-2026 au 15-08-2026\".");
        break;

      case AiChatStep.askPeriod:
        final range = _parseDateRange(text);
        if (range == null) {
          addAiMessage(
              "Je n'ai pas bien compris les dates. Écris comme ça : \"du 10-08-2026 au 15-08-2026\".");
          return;
        }
        _checkIn = range.item1;
        _checkOut = range.item2;
        _step = AiChatStep.readyToSearch;
        addAiMessage(
            "Merci pour toutes les infos 🙌 Je vérifie maintenant quelles maisons sont vraiment libres sur ces dates et je te donne la meilleure.");

        // 4) À la fin : tenir compte aussi des réservations et choisir la meilleure
        await _queryBackendAndAnswer(
          userQuestion:
          "Le client vient de donner les dates: du ${_formatDate(_checkIn!)} au ${_formatDate(_checkOut!)}. "
              "En tenant compte du budget, de la distance maximale, du nombre de personnes ET de la DISPONIBILITÉ réelle (réservations), "
              "affiche les maisons encore possibles et mets en avant LA meilleure maison avec une explication claire.",
        );

        _step = AiChatStep.askBudget; // prêt pour une nouvelle recherche
        break;

      case AiChatStep.readyToSearch:
        addAiMessage(
            "Je traite déjà ta demande. Attends un peu avant de lancer une nouvelle recherche.");
        break;
    }
  }

  // Called by the screen when the user picks an image for visual search
  Future<void> handleImageInput(File imageFile) async {
    addUserMessage('🖼️ Recherche par photo...');

    try {
      // Convert image to base64
      final bytes = await imageFile.readAsBytes();
      final ext = imageFile.path.split('.').last.toLowerCase();
      final mime = (ext == 'jpg' || ext == 'jpeg') ? 'image/jpeg' : 'image/png';
      final base64Str = 'data:$mime;base64,${base64Encode(bytes)}';

      final String baseUrl = getBaseUrl();
      final uri = Uri.parse('$baseUrl/api/ai-chat/image-search');

      addAiMessage('⏳ J\'analyse votre photo, un instant...');

      final res = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'imageBase64': base64Str}),
      ).timeout(const Duration(seconds: 30));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final keywords = data['keywords'] as String? ?? '';
        final reply = data['reply'] as String? ?? 'Pas de réponse.';

        // Remove the "analyzing..." bubble
        _messages.removeLast();

        if (keywords.isNotEmpty) {
          addAiMessage('🔍 Caractéristiques détectées dans votre photo:\n$keywords');
        }
        addAiMessage(reply);
      } else {
        _messages.removeLast();
        debugPrint('image-search error: ${res.statusCode} ${res.body}');
        addAiMessage('Désolé, une erreur est survenue lors de l\'analyse de votre photo (${res.statusCode}).');
      }
    } catch (e) {
      debugPrint('handleImageInput error: $e');
      if (_messages.isNotEmpty && !_messages.last.fromUser) {
        _messages.removeLast();
      }
      addAiMessage('Erreur de connexion lors de l\'analyse de la photo.');
    }
  }

  /// Called to generate a complete vacation plan
  Future<void> handleTripPlan({
    required double budget,
    required int people,
    required String checkIn,
    required String checkOut,
  }) async {
    addUserMessage('🗺️ Planification de vacances : ${budget.toInt()} TND, $people pers, du $checkIn au $checkOut');

    try {
      final String baseUrl = getBaseUrl();
      final uri = Uri.parse('$baseUrl/api/ai-chat/trip-plan');

      addAiMessage('⏳ Je prépare votre plan de vacances personnalisé...');

      final res = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'budget': budget,
          'people': people,
          'checkIn': checkIn,
          'checkOut': checkOut,
        }),
      ).timeout(const Duration(seconds: 45));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final reply = data['reply'] as String? ?? 'Pas de plan disponible.';

        _messages.removeLast(); // remove "Je prépare..."
        addAiMessage(reply);
      } else {
        _messages.removeLast();
        debugPrint('trip-plan error: ${res.statusCode} ${res.body}');
        addAiMessage('Erreur lors de la planification (${res.statusCode}).');
      }
    } catch (e) {
      debugPrint('handleTripPlan error: $e');
      if (_messages.isNotEmpty && !_messages.last.fromUser) {
        _messages.removeLast();
      }
      addAiMessage('Erreur de connexion pour la planification.');
    }
  }

  // Envoie la requête au backend /api/ai-chat avec les filtres actuels
  Future<void> _queryBackendAndAnswer({required String userQuestion}) async {
    final String baseUrl = getBaseUrl();
    final uri = Uri.parse('$baseUrl/api/ai-chat');

    final filters = {
      "city": null, // pas utilisé pour l’instant
      "maxPrice": _maxPrice,
      "minRooms": _people,
      "maxDistanceToSea": _maxDistance,
      "checkIn": _checkIn != null ? _formatDate(_checkIn!) : null,
      "checkOut": _checkOut != null ? _formatDate(_checkOut!) : null,
    };

    try {
      final body = jsonEncode({
        'message': userQuestion,
        'filters': filters,
      });

      final res = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: body,
      );

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final reply = data['reply'] as String? ??
            'Désolé, ma réponse est vide pour le moment.';
        addAiMessage(reply);

        if (data['debug'] != null) {
          debugPrint('AI debug: ${data['debug']}');
        }
      } else if (res.statusCode == 429) {
        addAiMessage(
            "Désolé, le service IA est saturé. Réessaie dans quelques instants.");
      } else {
        debugPrint('AI server error: ${res.statusCode} ${res.body}');
        addAiMessage(
            "Désolé, une erreur est survenue côté serveur IA (${res.statusCode}).");
      }
    } catch (e) {
      debugPrint('AI connection error: $e');
      addAiMessage(
          "Désolé, problème de connexion au serveur. Vérifie ta connexion.");
    }
  }

  // Utils parsing
  double? _parseDouble(String text) {
    final cleaned =
    text.replaceAll(RegExp(r'[^0-9.,]'), '').replaceAll(',', '.');
    return double.tryParse(cleaned);
  }

  int? _parseInt(String text) {
    final cleaned = text.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(cleaned);
  }

  // Retourne un tuple simple (DateTime, DateTime)
  _DateTuple? _parseDateRange(String text) {
    // format attendu: "du 10-08-2026 au 15-08-2026"
    final regex = RegExp(
        r'(\d{1,2})[-/](\d{1,2})[-/](\d{4}).*(\d{1,2})[-/](\d{1,2})[-/](\d{4})');
    final match = regex.firstMatch(text);
    if (match == null) return null;

    final d1 = int.parse(match.group(1)!);
    final m1 = int.parse(match.group(2)!);
    final y1 = int.parse(match.group(3)!);
    final d2 = int.parse(match.group(4)!);
    final m2 = int.parse(match.group(5)!);
    final y2 = int.parse(match.group(6)!);

    final checkIn = DateTime(y1, m1, d1);
    final checkOut = DateTime(y2, m2, d2);
    if (!checkOut.isAfter(checkIn)) return null;

    return _DateTuple(checkIn, checkOut);
  }

  String _formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    return "$y-$m-$d"; // format "2026-08-10"
  }
}

class _DateTuple {
  final DateTime item1;
  final DateTime item2;

  _DateTuple(this.item1, this.item2);
}