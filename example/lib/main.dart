import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

void main() => runApp(const ExampleApp());

/// A small app with the things that usually make UI tests hard: the camera,
/// a permission dialog, the location, and data that loads from an API.
class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'flowcheck example',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: const Color(0xFF2FCFCA), useMaterial3: true),
        darkTheme: ThemeData(colorSchemeSeed: const Color(0xFF2FCFCA), brightness: Brightness.dark, useMaterial3: true),
        themeMode: ThemeMode.system,
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const ProfilePage(),
      );
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String? _photo;
  String _camera = 'not asked';
  String _location = 'unknown';
  String _note = '';

  Future<void> _sync() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final req = await client.getUrl(Uri.parse('https://example.com/'));
      final res = await req.close();
      await res.drain<void>();
      if (mounted) setState(() => _note = 'Synced (${res.statusCode})');
    } on SocketException {
      if (mounted) setState(() => _note = 'No internet connection');
    } catch (_) {
      if (mounted) setState(() => _note = 'Sync failed');
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _takePhoto() async {
    final status = await Permission.camera.request();
    setState(() => _camera = status.isGranted ? 'granted' : 'denied');
    if (!status.isGranted) {
      setState(() => _note = 'Camera is off. Allow it in settings.');
      return;
    }
    final x = await ImagePicker().pickImage(source: ImageSource.camera);
    setState(() {
      _photo = x?.path;
      _note = x == null ? 'No photo taken' : 'Photo saved';
    });
  }

  Future<void> _findMe() async {
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
      setState(() => _location = 'location denied');
      return;
    }
    final pos = await Geolocator.getCurrentPosition();
    setState(() => _location = '${pos.latitude.toStringAsFixed(3)}, ${pos.longitude.toStringAsFixed(3)}');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr(context, 'My profile'))),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: CircleAvatar(
                radius: 56,
                backgroundImage: _photo == null ? null : FileImage(File(_photo!)),
                child: _photo == null ? const Icon(Icons.person, size: 56) : null,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(onPressed: _takePhoto, icon: const Icon(Icons.photo_camera), label: Text(tr(context, 'Take photo'))),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: _findMe, icon: const Icon(Icons.my_location), label: Text(tr(context, 'Find my location'))),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: _sync, icon: const Icon(Icons.sync), label: Text(tr(context, 'Sync profile'))),
            const SizedBox(height: 20),
            ListTile(leading: const Icon(Icons.verified_user), title: Text(tr(context, 'Camera')), trailing: Text('camera: $_camera')),
            ListTile(leading: const Icon(Icons.place), title: Text(tr(context, 'Location')), trailing: Text(_location)),
            if (_note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_note, textAlign: TextAlign.center)),
          ],
        ),
      );
}

/// The few words the example shows, in English and Arabic (an RTL language,
/// so `"locales": ["ar"]` in a flow mirrors the whole page).
String tr(BuildContext context, String en) {
  if (Localizations.localeOf(context).languageCode != 'ar') return en;
  const ar = {
    'My profile': 'ملفي الشخصي',
    'Take photo': 'التقط صورة',
    'Find my location': 'حدد موقعي',
    'Camera': 'الكاميرا',
    'Location': 'الموقع',
    'Sync profile': 'مزامنة الملف',
  };
  return ar[en] ?? en;
}
