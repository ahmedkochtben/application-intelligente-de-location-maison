import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/chat_provider.dart';
import '../providers/house_provider.dart';

class AddHouseScreen extends StatefulWidget {
  const AddHouseScreen({super.key});

  @override
  State<AddHouseScreen> createState() => _AddHouseScreenState();
}

class _AddHouseScreenState extends State<AddHouseScreen> {
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _priceController = TextEditingController();
  final _distanceController = TextEditingController();
  final _bedroomsController = TextEditingController(text: '1');
  bool _hasAC = false;
  final Map<String, TextEditingController> _dynamicControllers = {};
  final List<XFile> _selectedImages = [];
  bool _isLoading = false;

  bool _isValidating = false;

  void _pickImages() async {
    final ImagePicker picker = ImagePicker();
    final List<XFile> images = await picker.pickMultiImage();
    if (images.isEmpty) return;

    setState(() => _isValidating = true);

    final houseProvider = Provider.of<HouseProvider>(context, listen: false);
    final List<XFile> accepted = [];
    final List<String> rejected = [];

    for (final image in images) {
      try {
        final result = await houseProvider.validateImage(image);
        if (result['isHouse'] == true) {
          accepted.add(image);
        } else {
          rejected.add(result['reason'] ?? 'Image non reconnue comme un logement');
        }
      } catch (e) {
        // En cas d'erreur réseau, on accepte par défaut
        accepted.add(image);
      }
    }

    setState(() {
      _selectedImages.addAll(accepted);
      _isValidating = false;
    });

    if (rejected.isNotEmpty) {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.orange),
              const SizedBox(width: 8),
              const Text('Images refusées par l\'IA'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${rejected.length} image(s) rejetée(s) car elles ne représentent pas un logement :',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                ...rejected.asMap().entries.map((entry) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.close, color: Colors.red, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('Image ${entry.key + 1}: ${entry.value}'),
                      ),
                    ],
                  ),
                )),
                if (accepted.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${accepted.length} image(s) validée(s) et ajoutée(s).',
                    style: const TextStyle(color: Colors.green),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Compris'),
            ),
          ],
        ),
      );
    }
  }

  void _addDynamicField() {
    String fieldName = '';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Custom Field'),
        content: TextField(
            onChanged: (val) => fieldName = val,
            decoration:
                const InputDecoration(hintText: 'Field Name (e.g. Garden)')),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () {
                if (fieldName.isNotEmpty) {
                  setState(() =>
                      _dynamicControllers[fieldName] = TextEditingController());
                }
                Navigator.of(ctx).pop();
              },
              child: const Text('Add')),
        ],
      ),
    );
  }

  void _submit() async {
    if (_selectedImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select at least one image.')));
      return;
    }

    setState(() => _isLoading = true);
    try {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final houseProvider = Provider.of<HouseProvider>(context, listen: false);

      // 1. Upload images first
      final imageUrls = await houseProvider.uploadImages(_selectedImages);

      // 2. Create house with image URLs
      final houseData = {
        'title': _titleController.text,
        'description': _descController.text,
        'price': double.parse(_priceController.text),
        'distanceFromSea': double.parse(_distanceController.text),
        'bedrooms': int.parse(_bedroomsController.text),
        'hasAC': _hasAC,
        'images': imageUrls,
        'dynamicFields': _dynamicControllers
            .map((key, controller) => MapEntry(key, controller.text)),
      };
      await houseProvider.addHouse(houseData, auth.token!);

      // ensure admin info is available and offer to notify admin via chat
      await auth.fetchAdminInfo();
      final chat = Provider.of<ChatProvider>(context, listen: false);
      final adminId = auth.publicAdmin?['_id'] ?? '';

      final shouldSend = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Notifier l\'administrateur'),
          content: Text(
              'Souhaitez‑vous envoyer un message pré‑rempli à l\'admin pour l\'informer de votre nouvelle annonce "${_titleController.text}" ?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Non')),
            TextButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Oui')),
          ],
        ),
      );

      if (shouldSend == true && adminId.isNotEmpty) {
        chat.sendMessage(auth.user!.id, adminId,
            'J\'ai ajouté une nouvelle annonce "${_titleController.text}" — merci de la valider.');
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Notification envoyée à l\'admin')));
      }

      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('House added! Waiting for admin validation.')));
      Navigator.of(context).pop();
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add House')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            TextField(
                controller: _titleController,
                decoration: const InputDecoration(labelText: 'Title')),
            TextField(
                controller: _descController,
                decoration: const InputDecoration(labelText: 'Description'),
                maxLines: 3),
            TextField(
                controller: _priceController,
                decoration: const InputDecoration(
                    labelText: 'Price per month (DT)',
                    prefixIcon: Icon(Icons.money_rounded)),
                keyboardType: TextInputType.number),
            TextField(
                controller: _distanceController,
                decoration: const InputDecoration(
                    labelText: 'Distance from Sea (meters)',
                    prefixIcon: Icon(Icons.waves_rounded)),
                keyboardType: TextInputType.number),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextField(
                      controller: _bedroomsController,
                      decoration: const InputDecoration(
                          labelText: 'Bedrooms',
                          prefixIcon: Icon(Icons.king_bed_outlined)),
                      keyboardType: TextInputType.number),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: SwitchListTile(
                    title: const Text('Climatisé (AC)',
                        style: TextStyle(fontSize: 14)),
                    secondary: const Icon(Icons.ac_unit_rounded, size: 20),
                    value: _hasAC,
                    onChanged: (val) => setState(() => _hasAC = val),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Image Selection UI
            Row(
              children: [
                const Text('Property Images',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.auto_awesome, size: 14, color: Colors.blue),
                      SizedBox(width: 4),
                      Text('Vérifié par IA', style: TextStyle(fontSize: 11, color: Colors.blue, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'L\'IA vérifie automatiquement que chaque image est bien une photo de logement.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            if (_isValidating)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 8),
                    Text('🤖 Validation IA en cours...', style: TextStyle(fontSize: 13, color: Colors.blue)),
                  ],
                ),
              ),
            if (_selectedImages.isNotEmpty)
              SizedBox(
                height: 100,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _selectedImages.length,
                  itemBuilder: (ctx, i) => Stack(
                    children: [
                      Container(
                        margin: const EdgeInsets.only(right: 8),
                        width: 100,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.green.shade300, width: 2),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: kIsWeb
                            ? Image.network(_selectedImages[i].path,
                                fit: BoxFit.cover)
                            : Image.file(File(_selectedImages[i].path),
                                fit: BoxFit.cover),
                      ),
                      Positioned(
                        top: 4,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: Colors.green,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.check, size: 12, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _isValidating ? null : _pickImages,
              icon: Icon(_isValidating ? Icons.hourglass_top : Icons.add_a_photo_outlined),
              label: Text(
                  _isValidating ? 'Validation en cours...' :
                  _selectedImages.isEmpty ? 'Add Images' : 'Add More Images'),
            ),

            const SizedBox(height: 20),
            const Text('Custom Fields',
                style: TextStyle(fontWeight: FontWeight.bold)),
            ..._dynamicControllers.entries.map((entry) => TextField(
                controller: entry.value,
                decoration: InputDecoration(labelText: entry.key))),
            TextButton.icon(
                onPressed: _addDynamicField,
                icon: const Icon(Icons.add),
                label: const Text('Add Dynamic Field')),
            const SizedBox(height: 32),
            _isLoading
                ? const CircularProgressIndicator()
                : ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _submit,
                    child: const Text('Submit Listing'),
                  ),
          ],
        ),
      ),
    );
  }
}
