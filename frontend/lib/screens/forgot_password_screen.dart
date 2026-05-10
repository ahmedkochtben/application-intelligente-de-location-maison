import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'reset_password_screen.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _phoneController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  String? _error;
  String? _success;

  Future<void> _sendOtp() async {
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isLoading = true;
      _error = null;
      _success = null;
    });

    try {
      final response = await http.post(
        Uri.parse('http://10.0.2.2:5000/api/auth/forgot-password'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'phone': _phoneController.text.trim(),
        }),
      );

      final data = jsonDecode(response.body);

      if (!mounted) return;

      if (response.statusCode == 200) {
        // lire la date d’expiration envoyée par le backend (expiresAt)
        final expiresAtStr = data['expiresAt'] as String?;
        DateTime? expiresAt;
        if (expiresAtStr != null) {
          expiresAt = DateTime.parse(expiresAtStr).toLocal();
        }

        setState(() {
          if (expiresAt != null) {
            final formatted =
                '${expiresAt.hour.toString().padLeft(2, '0')}:'
                '${expiresAt.minute.toString().padLeft(2, '0')}';
            _success =
            'OTP envoyé par SMS. Il expire à $formatted.';
          } else {
            _success = 'OTP envoyé par SMS. Vérifiez votre téléphone.';
          }
        });

        // Naviguer vers l'écran de reset avec le téléphone pré-rempli
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ResetPasswordScreen(
              phone: _phoneController.text.trim(),
            ),
          ),
        );
      } else {
        setState(() {
          _error = data['error'] ?? 'Erreur lors de l’envoi de l’OTP';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Erreur réseau';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mot de passe oublié')),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Entrez votre numéro de téléphone pour recevoir un code SMS.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Téléphone (+216...)',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Téléphone requis';
                    }
                    if (!value.trim().startsWith('+216')) {
                      return 'Le numéro doit commencer par +216';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                if (_error != null) ...[
                  Text(
                    _error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                  const SizedBox(height: 8),
                ],
                if (_success != null) ...[
                  Text(
                    _success!,
                    style: const TextStyle(color: Colors.green),
                  ),
                  const SizedBox(height: 8),
                ],
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _sendOtp,
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text('Envoyer le code'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
