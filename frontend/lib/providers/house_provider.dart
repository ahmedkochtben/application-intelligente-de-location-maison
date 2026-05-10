import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import '../models/house.dart';
import '../utils/url_utils.dart';
class HouseProvider with ChangeNotifier {
  List<House> _houses = [];
  List<House> _pendingHouses = [];
  List<House> _myValidatedHouses = [];
  List<House> _deleteRequests = [];

  // On ne garde plus de baseUrl codé en dur ici
  // final String baseUrl = kIsWeb
  //     ? 'http://localhost:5000/api/houses'
  //     : 'http://10.0.2.2:5000/api/houses';
  //
  // final String bookingBaseUrl = kIsWeb
  //     ? 'http://localhost:5000/api/bookings'
  //     : 'http://10.0.2.2:5000/api/bookings';

  List<House> get houses => _houses;
  List<House> get pendingHouses => _pendingHouses;
  List<House> get myValidatedHouses => _myValidatedHouses;
  List<House> get deleteRequests => _deleteRequests;

  Future<List<String>> uploadImages(List<XFile> images) async {
    final String apiBase = getBaseUrl();
    final request =
    http.MultipartRequest('POST', Uri.parse('$apiBase/api/houses/upload'));

    for (var image in images) {
      final bytes = await image.readAsBytes();
      request.files.add(http.MultipartFile.fromBytes(
        'images',
        bytes,
        filename: image.name,
        contentType: MediaType('image', 'jpeg'),
      ));
    }

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return List<String>.from(data['urls']);
    } else {
      debugPrint('Upload failed: ${response.statusCode} - ${response.body}');
      throw Exception(
        'Upload failed (${response.statusCode}): ${response.body}',
      );
    }
  }

  /// Valide une image via l'IA (Gemini Flash) pour vérifier que c'est bien une maison
  Future<Map<String, dynamic>> validateImage(XFile image) async {
    final String apiBase = getBaseUrl();
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$apiBase/api/houses/validate-image'),
    );

    final bytes = await image.readAsBytes();
    request.files.add(http.MultipartFile.fromBytes(
      'image',
      bytes,
      filename: image.name,
      contentType: MediaType('image', 'jpeg'),
    ));

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return {
        'isHouse': data['isHouse'] ?? true,
        'reason': data['reason'] ?? '',
      };
    } else {
      debugPrint('validateImage error: ${response.statusCode} - ${response.body}');
      // En cas d'erreur, on accepte par défaut
      return {'isHouse': true, 'reason': 'Validation indisponible'};
    }
  }

  Future<void> fetchHouses() async {
    final String apiBase = getBaseUrl();
    final response = await http.get(Uri.parse('$apiBase/api/houses'));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as List;
      _houses = data.map((h) => House.fromJson(h)).toList();
      notifyListeners();
    } else {
      debugPrint(
        'fetchHouses error: ${response.statusCode} - ${response.body}',
      );
    }
  }

  Future<void> addHouse(Map<String, dynamic> houseData, String token) async {
    final String apiBase = getBaseUrl();
    final response = await http.post(
      Uri.parse('$apiBase/api/houses'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(houseData),
    );
    if (response.statusCode != 201) {
      debugPrint(
        'addHouse error: ${response.statusCode} - ${response.body}',
      );
      throw Exception(jsonDecode(response.body)['error']);
    }
  }

  Future<void> fetchPendingHouses(String token) async {
    final String apiBase = getBaseUrl();
    final response = await http.get(
      Uri.parse('$apiBase/api/houses/pending'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as List;
      _pendingHouses = data.map((h) => House.fromJson(h)).toList();
      notifyListeners();
    } else {
      debugPrint(
        'fetchPendingHouses error: ${response.statusCode} - ${response.body}',
      );
    }
  }

  Future<void> validateHouse(String id, String status, String token) async {
    final String apiBase = getBaseUrl();
    final response = await http.put(
      Uri.parse('$apiBase/api/houses/$id/validate'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'status': status}),
    );

    if (response.statusCode == 200) {
      final idx = _pendingHouses.indexWhere((h) => h.id == id);
      House? validated;
      if (idx != -1) {
        validated = _pendingHouses[idx];
        _pendingHouses.removeAt(idx);
      }
      if (status == 'approved' && validated != null) {
        _myValidatedHouses.add(validated);
      }

      notifyListeners();

      try {
        await fetchPendingHouses(token);
        if (status == 'approved') {
          await fetchMyValidatedHouses(token);
        }
      } catch (e) {
        debugPrint(
          'Warning: failed to refresh lists after validateHouse: $e',
        );
      }

      return;
    }

    debugPrint(
      'validateHouse error: ${response.statusCode} - ${response.body}',
    );
    throw Exception(
      'Validation failed (${response.statusCode}): ${response.body}',
    );
  }

  // ----- Deletion request workflow -----
  Future<void> requestDeleteHouse(String id, String token) async {
    final String apiBase = getBaseUrl();
    final response = await http.post(
      Uri.parse('$apiBase/api/houses/$id/delete-request'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (response.statusCode == 200) {
      _houses.removeWhere((h) => h.id == id);
      _pendingHouses.removeWhere((h) => h.id == id);
      notifyListeners();
      await fetchDeleteRequests(token);
      return;
    }
    debugPrint(
      'requestDeleteHouse error: ${response.statusCode} - ${response.body}',
    );
    throw Exception('Request delete failed: ${response.body}');
  }

  Future<void> fetchDeleteRequests(String token) async {
    final String apiBase = getBaseUrl();
    final response = await http.get(
      Uri.parse('$apiBase/api/houses/delete-requests'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as List;
      _deleteRequests = data.map((h) => House.fromJson(h)).toList();
      notifyListeners();
    } else {
      debugPrint(
        'fetchDeleteRequests error: ${response.statusCode} - ${response.body}',
      );
    }
  }

  Future<void> approveDeleteHouse(String id, String token) async {
    final String apiBase = getBaseUrl();
    final response = await http.put(
      Uri.parse('$apiBase/api/houses/$id/delete-approve'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (response.statusCode == 200) {
      _deleteRequests.removeWhere((h) => h.id == id);
      _myValidatedHouses.removeWhere((h) => h.id == id);
      _houses.removeWhere((h) => h.id == id);
      notifyListeners();
      return;
    }
    debugPrint(
      'approveDeleteHouse error: ${response.statusCode} - ${response.body}',
    );
    throw Exception('Approve delete failed: ${response.body}');
  }

  Future<void> rejectDeleteHouse(String id, String token) async {
    final String apiBase = getBaseUrl();
    final response = await http.put(
      Uri.parse('$apiBase/api/houses/$id/delete-reject'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (response.statusCode == 200) {
      _deleteRequests.removeWhere((h) => h.id == id);
      notifyListeners();
      return;
    }
    debugPrint(
      'rejectDeleteHouse error: ${response.statusCode} - ${response.body}',
    );
    throw Exception('Reject delete failed: ${response.body}');
  }

  Future<void> fetchMyValidatedHouses(String token) async {
    final String apiBase = getBaseUrl();
    final response = await http.get(
      Uri.parse('$apiBase/api/houses/my-validated'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as List;
      _myValidatedHouses = data.map((h) => House.fromJson(h)).toList();
      notifyListeners();
    } else {
      debugPrint(
        'fetchMyValidatedHouses error: ${response.statusCode} - ${response.body}',
      );
    }
  }

  // ----- Créer une réservation (Booking) -----
  Future<Map<String, dynamic>> createBooking({
    required String houseId,
    required DateTime startDate,
    required DateTime endDate,
    required String token,
  }) async {
    final String apiBase = getBaseUrl();
    final url = Uri.parse('$apiBase/api/bookings');

    final body = jsonEncode({
      'houseId': houseId,
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
    });

    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: body,
    );

    if (response.statusCode == 201) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      // data contient { message, booking, rent }
      return data;
    } else if (response.statusCode == 409) {
      final data = jsonDecode(response.body);
      throw Exception(data['error'] ?? 'Maison indisponible sur cette période');
    } else {
      debugPrint(
        'createBooking error: ${response.statusCode} - ${response.body}',
      );
      final data = jsonDecode(response.body);
      throw Exception(data['error'] ?? 'Erreur création réservation');
    }
  }

  // ----- Marquer une réservation comme payée -----
  Future<Map<String, dynamic>> markBookingPaid({
    required String bookingId,
    required int paidPercent, // 50 ou 100
    required String txHash, // hash de la transaction Ethereum
    required String token,
  }) async {
    final String apiBase = getBaseUrl();
    final url = Uri.parse('$apiBase/api/bookings/$bookingId/mark-paid');

    final body = jsonEncode({
      'paidPercent': paidPercent,
      'txHash': txHash,
    });

    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: body,
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      // data contient { message, booking }
      return data;
    } else {
      debugPrint(
        'markBookingPaid error: ${response.statusCode} - ${response.body}',
      );
      final data = jsonDecode(response.body);
      throw Exception(data['error'] ?? 'Erreur mise à jour paiement');
    }
  }

  // ----- Récupérer dynamiquement le montant à payer en wei -----
  Future<String> fetchAmountWei({
    required String bookingId,
    required int paidPercent, // ex: 50 ou 100
    required String token,
  }) async {
    final String apiBase = getBaseUrl();
    final url = Uri.parse(
      '$apiBase/api/bookings/$bookingId/amount-wei?paidPercent=$paidPercent',
    );

    final response = await http.get(
      url,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final amountWei = data['amountWei'] as String;
      return amountWei;
    } else {
      debugPrint(
        'fetchAmountWei error: ${response.statusCode} - ${response.body}',
      );
      final data = jsonDecode(response.body);
      throw Exception(
        data['error'] ?? 'Erreur calcul du montant à payer (amountWei)',
      );
    }
  }
}