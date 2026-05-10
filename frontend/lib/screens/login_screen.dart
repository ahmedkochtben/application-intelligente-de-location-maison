import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;

import '../providers/auth_provider.dart';
import 'signup_screen.dart';
import 'forgot_password_email_screen.dart';
import 'package:frontend/utils/url_utils.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;

  // === Slideshow Salakta ===
  List<String> _salaktaImages = [];
  int _currentImageIndex = 0;
  Timer? _slideshowTimer;

  @override
  void initState() {
    super.initState();
    _loadSalaktaImages();
  }

  @override
  void dispose() {
    _slideshowTimer?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loadSalaktaImages() async {
    try {
      // Depuis l'émulateur Android, localhost PC = 10.0.2.2
      // (si tu veux, tu peux utiliser getBaseUrl ici aussi)
      final uri = Uri.parse('http://10.0.2.2:5000/api/salakta/images');
      final res = await http.get(uri);

      if (res.statusCode == 200) {
        final List<dynamic> data = json.decode(res.body);
        // on force le typage en String
        final List<String> images = data.cast<String>();

        if (mounted && images.isNotEmpty) {
          setState(() {
            // corrige "http://localhost:5000" -> URL compatible émulateur
            _salaktaImages = images
                .map((e) => fixLocalhostUrl(e))
                .toList();
            _currentImageIndex = 0;
          });
          _startSlideshow();
        }
      } else {
        debugPrint('Erreur images Salakta: ${res.statusCode}');
      }
    } catch (e) {
      debugPrint('Exception images Salakta: $e');
    }
  }

  void _startSlideshow() {
    _slideshowTimer?.cancel();
    _slideshowTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (!mounted || _salaktaImages.isEmpty) return;
      setState(() {
        _currentImageIndex =
            (_currentImageIndex + 1) % _salaktaImages.length;
      });
    });
  }

  void _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);
    try {
      await Provider.of<AuthProvider>(context, listen: false).login(
        _emailController.text.trim(),
        _passwordController.text.trim(),
      );
    } catch (e) {
      final msg = e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Widget _buildSlideshowBackground() {
    if (_salaktaImages.isEmpty) {
      // fallback si API ne répond pas
      return Image.network(
        'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?auto=format&fit=crop&w=1353&q=80',
        fit: BoxFit.cover,
      );
    }

    final url = _salaktaImages[_currentImageIndex];

    return Image.network(
      url,
      fit: BoxFit.cover,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BeachVibes.background,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          // ARRIÈRE-PLAN PLEIN ÉCRAN : SLIDESHOW
          Positioned.fill(child: _buildSlideshowBackground()),
          // Overlay sombre
          Positioned.fill(
            child: Container(
              color: BeachVibes.background.withOpacity(0.75),
            ),
          ),
          // CONTENU PAR-DESSUS
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 32,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: _buildFormContent(
                    context,
                    showTopImage: false,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormContent(
      BuildContext context, {
        required bool showTopImage,
      }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.beach_access_rounded,
          color: BeachVibes.primary,
          size: 42,
        ),
        const SizedBox(height: 16),
        Text(
          'Salakta Beach\nVibes',
          style: TextStyle(
            fontSize: 40,
            fontWeight: FontWeight.w900,
            color: Colors.white,
            height: 1.1,
            letterSpacing: -1.0,
            shadows: [
              Shadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Your premium gateway to the Mediterranean paradise.',
          style: TextStyle(
            color: Color(0xFF94A3B8),
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 24),
        _buildInputField(
          _emailController,
          'Email Address',
          Icons.email_outlined,
        ),
        const SizedBox(height: 14),
        _buildInputField(
          _passwordController,
          'Password',
          Icons.lock_outline,
          obscure: true,
        ),
        const SizedBox(height: 16),
        _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed: _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: BeachVibes.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              elevation: 6,
              shadowColor:
              const Color(0xFF00BFA6).withOpacity(0.5),
            ),
            child: const Text(
              'Sign In',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: TextButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const ForgotPasswordEmailScreen(),
                ),
              );
            },
            child: const Text(
              'Mot de passe oublié ?',
              style: TextStyle(color: Color(0xFF94A3B8)),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const SignupScreen(),
              ),
            ),
            child: RichText(
              text: TextSpan(
                text: "Don't have an account? ",
                style: const TextStyle(color: Color(0xFF94A3B8)),
                children: [
                  TextSpan(
                    text: "Join now",
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: TextButton.icon(
            onPressed: () {
              Navigator.of(context).pushNamed('/salakta-explorer');
            },
            icon: const Icon(
              Icons.explore,
              size: 18,
              color: BeachVibes.primary,
            ),
            label: const Text(
              'Explorer Salakta sans compte',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: BeachVibes.primary,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInputField(
      TextEditingController controller,
      String label,
      IconData icon, {
        bool obscure = false,
      }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Color(0xFF64748B)),
        prefixIcon: Icon(icon, color: const Color(0xFF64748B)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide.none,
        ),
        filled: true,
        fillColor: BeachVibes.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 16,
        ),
      ),
    );
  }
}