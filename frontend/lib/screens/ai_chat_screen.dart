// lib/screens/ai_chat_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../providers/ai_chat_provider.dart';
import '../utils/app_theme.dart';

class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key});

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final TextEditingController _controller = TextEditingController();
  bool _isSending = false;
  bool _isSearchingByImage = false;

  @override
  void initState() {
    super.initState();
    final aiProv = Provider.of<AiChatProvider>(context, listen: false);

    if (aiProv.messages.isEmpty) {
      aiProv.addAiMessage(
        "Bienvenue 👋 Je suis ton assistant IA immobilier pour Mahdia et Salakta.\n\n"
            "💬 Réponds à mes questions pour trouver ta maison idéale.\n\n"
            "📸 Appuie sur 🟡 pour envoyer une photo → je cherche les annonces similaires.\n\n"
            "🗺️ Appuie sur 🟢 pour générer un plan de vacances complet !\n\n"
            "Commence par me donner TON BUDGET MAXIMUM par nuit (en TND).",
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isSending) return;

    final aiProv = Provider.of<AiChatProvider>(context, listen: false);

    setState(() {
      _isSending = true;
      _controller.clear();
    });

    await aiProv.handleUserInput(text);

    if (mounted) setState(() => _isSending = false);
  }

  Future<void> _pickImageAndSearch() async {
    if (_isSearchingByImage) return;

    final picker = ImagePicker();
    final XFile? picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 60,
      maxWidth: 800,
    );

    if (picked == null) return;

    final aiProv = Provider.of<AiChatProvider>(context, listen: false);

    setState(() => _isSearchingByImage = true);

    try {
      await aiProv.handleImageInput(File(picked.path));
    } finally {
      if (mounted) setState(() => _isSearchingByImage = false);
    }
  }

  Future<void> _openTripPlanner() async {
    final budgetCtrl = TextEditingController();
    final peopleCtrl = TextEditingController();
    DateTime? checkIn;
    DateTime? checkOut;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: BeachVibes.surface,
              title: const Text(
                '🗺️ Planificateur de Vacances',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: budgetCtrl,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Budget total (TND)',
                        labelStyle: const TextStyle(color: BeachVibes.textMuted),
                        prefixIcon: const Icon(Icons.monetization_on, color: BeachVibes.secondary),
                        enabledBorder: const UnderlineInputBorder(
                          borderSide: BorderSide(color: BeachVibes.borderLight),
                        ),
                        focusedBorder: const UnderlineInputBorder(
                          borderSide: BorderSide(color: BeachVibes.primary),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: peopleCtrl,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Nombre de personnes',
                        labelStyle: const TextStyle(color: BeachVibes.textMuted),
                        prefixIcon: const Icon(Icons.people, color: BeachVibes.secondary),
                        enabledBorder: const UnderlineInputBorder(
                          borderSide: BorderSide(color: BeachVibes.borderLight),
                        ),
                        focusedBorder: const UnderlineInputBorder(
                          borderSide: BorderSide(color: BeachVibes.primary),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.calendar_today, color: BeachVibes.primary),
                      title: Text(
                        checkIn != null
                            ? 'Arrivée : ${_fmt(checkIn!)}'
                            : 'Choisir la date d\'arrivée',
                        style: const TextStyle(color: BeachVibes.textSecondary, fontSize: 14),
                      ),
                      onTap: () async {
                        final d = await showDatePicker(
                          context: ctx,
                          initialDate: DateTime.now().add(const Duration(days: 7)),
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (d != null) setDialogState(() => checkIn = d);
                      },
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.calendar_today, color: BeachVibes.accent),
                      title: Text(
                        checkOut != null
                            ? 'Départ : ${_fmt(checkOut!)}'
                            : 'Choisir la date de départ',
                        style: const TextStyle(color: BeachVibes.textSecondary, fontSize: 14),
                      ),
                      onTap: () async {
                        final d = await showDatePicker(
                          context: ctx,
                          initialDate: (checkIn ?? DateTime.now()).add(const Duration(days: 3)),
                          firstDate: (checkIn ?? DateTime.now()).add(const Duration(days: 1)),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (d != null) setDialogState(() => checkOut = d);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Annuler', style: TextStyle(color: BeachVibes.textMuted)),
                ),
                ElevatedButton.icon(
                  onPressed: () {
                    final budget = double.tryParse(budgetCtrl.text);
                    final people = int.tryParse(peopleCtrl.text);
                    if (budget == null || people == null || checkIn == null || checkOut == null) return;
                    Navigator.pop(ctx, {
                      'budget': budget,
                      'people': people,
                      'checkIn': _fmtApi(checkIn!),
                      'checkOut': _fmtApi(checkOut!),
                    });
                  },
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Générer le plan'),
                  style: ElevatedButton.styleFrom(backgroundColor: BeachVibes.primary),
                ),
              ],
            );
          },
        );
      },
    );

    if (result == null) return;

    final aiProv = Provider.of<AiChatProvider>(context, listen: false);

    setState(() => _isSending = true);
    try {
      await aiProv.handleTripPlan(
        budget: result['budget'],
        people: result['people'],
        checkIn: result['checkIn'],
        checkOut: result['checkOut'],
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  String _fmtApi(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final aiProv = Provider.of<AiChatProvider>(context);
    final messages = aiProv.messages;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '🏡 Assistant IA',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Réinitialiser',
            onPressed: () => aiProv.resetConversation(),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              itemCount: messages.length,
              reverse: true,
              itemBuilder: (context, index) {
                final msg = messages[messages.length - 1 - index];
                final isUser = msg.fromUser;
                final align =
                    isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start;
                final bgColor = isUser
                    ? BeachVibes.primary
                    : BeachVibes.surface;
                final radius = isUser
                    ? const BorderRadius.only(
                        topLeft: Radius.circular(18),
                        topRight: Radius.circular(18),
                        bottomLeft: Radius.circular(18),
                      )
                    : const BorderRadius.only(
                        topLeft: Radius.circular(18),
                        topRight: Radius.circular(18),
                        bottomRight: Radius.circular(18),
                      );

                return Column(
                  crossAxisAlignment: align,
                  children: [
                    Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: bgColor,
                        borderRadius: radius,
                      ),
                      child: Text(
                        msg.text,
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          const Divider(height: 1),

          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              color: BeachVibes.background,
              child: Row(
                children: [
                  // Image search
                  IconButton(
                    tooltip: 'Chercher par photo',
                    icon: _isSearchingByImage
                        ? const SizedBox(
                            width: 22, height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2, color: BeachVibes.secondary,
                            ),
                          )
                        : const Icon(Icons.image_search_rounded),
                    color: BeachVibes.secondary,
                    onPressed: _isSearchingByImage ? null : _pickImageAndSearch,
                  ),
                  // Trip planner
                  IconButton(
                    tooltip: 'Planifier vacances',
                    icon: const Icon(Icons.map_rounded),
                    color: BeachVibes.success,
                    onPressed: _isSending ? null : _openTripPlanner,
                  ),
                  // Text input
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 4,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        hintText: 'Budget, distance, personnes, dates...',
                        hintStyle: TextStyle(color: BeachVibes.textMuted),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  // Send
                  IconButton(
                    onPressed: _isSending ? null : _sendMessage,
                    icon: _isSending
                        ? const SizedBox(
                            width: 20, height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_rounded),
                    color: BeachVibes.primary,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      backgroundColor: BeachVibes.background,
    );
  }
}
