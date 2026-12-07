import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;

// Set this to your deployed FastAPI base URL, e.g. https://your-service.onrender.com
const String apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://YOUR-RENDER-SERVICE.onrender.com',
);

void main() => runApp(const DeepfakeApp());

class DeepfakeApp extends StatelessWidget {
  const DeepfakeApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Deepfake AI',
    theme: ThemeData(
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF45A7FF), brightness: Brightness.dark),
      scaffoldBackgroundColor: const Color(0xFF07111F),
      useMaterial3: true,
    ),
    home: const DetectorPage(),
  );
}

class DetectorPage extends StatefulWidget {
  const DetectorPage({super.key});
  @override
  State<DetectorPage> createState() => _DetectorPageState();
}

class _DetectorPageState extends State<DetectorPage> {
  final picker = ImagePicker();
  File? image;
  bool loading = false;
  String? error;
  Map<String, dynamic>? result;

  Future<void> chooseImage() async {
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 95);
    if (picked == null) return;
    setState(() { image = File(picked.path); result = null; error = null; });
  }

  Future<void> analyze() async {
    if (image == null || loading) return;
    if (apiBaseUrl.contains('YOUR-RENDER-SERVICE')) {
      setState(() => error = 'Configure API_BASE_URL with your deployed FastAPI address before analysis.');
      return;
    }
    setState(() { loading = true; error = null; result = null; });
    try {
      final request = http.MultipartRequest('POST', Uri.parse('$apiBaseUrl/predict'));
      request.files.add(await http.MultipartFile.fromPath('file', image!.path));
      final streamed = await request.send().timeout(const Duration(seconds: 90));
      final response = await http.Response.fromStream(streamed);
      final body = jsonDecode(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(body is Map ? (body['detail'] ?? 'Server error') : 'Server error');
      }
      setState(() => result = Map<String, dynamic>.from(body));
    } catch (e) {
      setState(() => error = 'Could not analyze image: $e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String pct(dynamic v) {
    final n = (v is num) ? v.toDouble() : double.tryParse('$v') ?? 0;
    return '${(n * 100).toStringAsFixed(2)}%';
  }

  @override
  Widget build(BuildContext context) {
    final prediction = result?['prediction']?.toString() ?? '';
    final isReal = prediction.toLowerCase() == 'real';
    return Scaffold(
      appBar: AppBar(title: const Text('DEEPFAKE AI', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2))),
      body: SafeArea(child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Image authenticity screening', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text('Upload an image to receive an experimental model estimate.', style: TextStyle(color: Colors.blueGrey.shade200)),
          const SizedBox(height: 22),
          Container(
            height: 270, alignment: Alignment.center,
            decoration: BoxDecoration(color: const Color(0xFF101F32), borderRadius: BorderRadius.circular(22), border: Border.all(color: Colors.white12)),
            child: image == null
              ? const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.image_outlined, size: 58, color: Colors.lightBlue), SizedBox(height: 12), Text('Choose an image to begin')])
              : ClipRRect(borderRadius: BorderRadius.circular(18), child: Image.file(image!, fit: BoxFit.contain, width: double.infinity, height: 270)),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(onPressed: loading ? null : chooseImage, icon: const Icon(Icons.photo_library_outlined), label: const Text('Choose from gallery')),
          const SizedBox(height: 10),
          FilledButton.icon(onPressed: image == null || loading ? null : analyze, icon: loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.auto_awesome), label: Text(loading ? 'Analyzing…' : 'Analyze image')),
          if (error != null) ...[
            const SizedBox(height: 16),
            Text(error!, style: const TextStyle(color: Colors.orangeAccent)),
          ],
          if (result != null) ...[
            const SizedBox(height: 22),
            Card(color: const Color(0xFF12243A), child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('ANALYSIS RESULT', style: TextStyle(color: Colors.lightBlueAccent, fontWeight: FontWeight.bold, letterSpacing: 1)),
              const SizedBox(height: 10),
              Text(prediction.toUpperCase(), style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: isReal ? Colors.lightGreenAccent : Colors.orangeAccent)),
              const SizedBox(height: 14),
              scoreRow('Real score', pct(result!['real_score'])),
              scoreRow('Fake score', pct(result!['fake_score'])),
              const SizedBox(height: 12),
              Text(result!['notice']?.toString() ?? 'Experimental model estimate, not proof of authenticity.', style: TextStyle(color: Colors.blueGrey.shade200, fontSize: 12)),
            ]))),
          ],
          const SizedBox(height: 22),
          const Text('Important: A “Real” result does not prove authenticity. The model may miss AI-edited images and unfamiliar generators. Do not use this result as sole evidence for consequential decisions.', style: TextStyle(color: Colors.white60, fontSize: 12)),
        ],
      )),
    );
  }

  Widget scoreRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(label), Text(value, style: const TextStyle(fontWeight: FontWeight.bold))]),
  );
}
