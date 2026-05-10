import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user.dart';
import '../utils/url_utils.dart';
class AuthProvider with ChangeNotifier {
  User? _user;
  String? _token;

  // On ne fixe plus l'URL ici, on la calcule dynamiquement
  User? get user => _user;
  String? get token => _token;
  bool get isAuthenticated => _token != null;

  // === REGISTER: renvoie maintenant le JSON (message, userId, hasPhone) ===
  Future<Map<String, dynamic>> register(
      String firstname,
      String lastname,
      String email,
      String password,
      String phone,
      String address,
      String role, {
        String? token,
      }) async {
    final String baseUrl =
    getBaseUrl(); // http://192.168.0.228:5000 ou localhost selon la plateforme

    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/register'),
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'firstname': firstname.trim(),
        'lastname': lastname.trim(),
        'email': email.trim(),
        'password': password.trim(),
        'phone': phone.trim(),
        'address': address.trim(),
        'role': role,
      }),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode != 201) {
      throw Exception(data['error'] ?? 'Registration failed');
    }

    return data as Map<String, dynamic>;
  }

  Map<String, dynamic>? _publicAdmin;
  String? _lastError;
  Map<String, dynamic>? get publicAdmin => _publicAdmin;
  String? get lastError => _lastError;

  Future<void> fetchAdminInfo() async {
    _lastError = null;
    final String baseUrl = getBaseUrl();

    print('Fetching admin info from: $baseUrl/api/auth/admin-info');
    try {
      final response =
      await http.get(Uri.parse('$baseUrl/api/auth/admin-info'));
      print('Admin info response status: ${response.statusCode}');
      if (response.statusCode == 200) {
        _publicAdmin = jsonDecode(response.body);
        print('Admin info loaded: $_publicAdmin');
        notifyListeners();
      } else {
        _lastError = 'Server error: ${response.statusCode}';
        print('Failed to load admin info: ${response.body}');
        notifyListeners();
      }
    } catch (e) {
      _lastError = 'Connection error: $e';
      print('Error fetching admin info: $e');
      notifyListeners();
    }
  }

  Future<void> login(String email, String password) async {
    final String baseUrl = getBaseUrl();

    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      _token = data['token'];
      _user = User.fromJson(data['user']);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('token', _token!);
      await prefs.setString('user', jsonEncode(data['user']));
      notifyListeners();
    } else {
      throw Exception(jsonDecode(response.body)['error']);
    }
  }

  Future<void> tryAutoLogin() async {
    final prefs = await SharedPreferences.getInstance();
    if (!prefs.containsKey('token')) return;
    _token = prefs.getString('token');
    _user = User.fromJson(jsonDecode(prefs.getString('user')!));
    notifyListeners();
  }

  Future<void> logout() async {
    _token = null;
    _user = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    notifyListeners();
  }
}