import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'device_settings.dart';

/// Answers the permission and location plugins on their own channels, so no
/// system dialog ever opens and the app gets the answer the flow chose.
///
/// Works for permission_handler and geolocator without depending on them.
class PluginChannels {
  PluginChannels(this._settings, {required this.onCall});

  DeviceSettings Function() _settings;
  final void Function(String what) onCall;
  final _installed = <String>{};

  set settings(DeviceSettings Function() s) => _settings = s;

  TestDefaultBinaryMessenger get _m => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// Installs the handlers the current settings need (call again after a change).
  void apply() {
    final s = _settings();
    _installScanner();
    _installStorage();
    _installAudioRecorder();
    if (s.touchesPermissions) _on(_permissionChannel, _permissions);
    if (s.location != null || s.touchesPermissions) {
      for (final c in _geoChannels) {
        _on(c, _geolocator);
      }
    }
    for (final c in s.channels.keys) {
      _on(c, (call) async {
        final answers = _settings().channels[c] ?? const {};
        onCall('$c · ${call.method}');
        return answers.containsKey(call.method) ? answers[call.method] : answers['*'];
      });
    }
  }

  /// Answers every call on [name] with null, unless the flow already set it.
  void stub(String name) {
    if (_installed.contains(name)) return;
    _on(name, (call) async => null);
  }

  void dispose() {
    for (final c in _installed) {
      _m.setMockMethodCallHandler(MethodChannel(c), null);
    }
    _installed.clear();
  }

  void _on(String name, Future<Object?> Function(MethodCall) h) {
    _m.setMockMethodCallHandler(MethodChannel(name), h);
    _installed.add(name);
  }

  // mobile_scanner -----------------------------------------------------------

  static const _scannerMethods = 'dev.steenbakker.mobile_scanner/scanner/method';
  static const _scannerEvents = ['dev.steenbakker.mobile_scanner/scanner/event', 'dev.steenbakker.mobile_scanner/scanner/deviceOrientation'];

  /// A QR scanner with no camera behind it: permission is answered from the flow,
  /// `start` fails the way a phone with no camera does (the app's own error UI
  /// shows), and `stop`/`dispose` answer quietly instead of throwing later.
  void _installScanner() {
    if (_installed.contains(_scannerMethods) || _settings().channels.containsKey(_scannerMethods)) return;
    _on(_scannerMethods, (call) async {
      switch (call.method) {
        case 'state':
          return _settings().answerFor('camera') == PermissionAnswer.grant ? 1 : 2;
        case 'request':
          return _settings().answerFor('camera') == PermissionAnswer.grant;
        case 'start':
          onCall('QR scanner opened (no camera here: it answers "no camera")');
          throw PlatformException(code: 'MOBILE_SCANNER_GENERIC_ERROR', message: 'flowcheck: no camera on this device');
      }
      return null;
    });
    for (final c in _scannerEvents) {
      _on(c, (call) async => null);
    }
  }

  // startup storage ----------------------------------------------------------

  static const _secureStorage = 'plugins.it_nomads.com/flutter_secure_storage';
  static const _sharedPrefs = 'plugins.flutter.io/shared_preferences';
  static const _pathProvider = 'plugins.flutter.io/path_provider';

  static final _secureData = <String, String>{};
  static final _prefs = <String, Object?>{};
  static String? _tmp;

  /// Clears the in-memory storage backing secure_storage and shared_preferences.
  static void resetStorage() {
    _secureData.clear();
    _prefs.clear();
  }

  /// In-memory answers for the storage plugins apps read while starting
  /// (flutter_secure_storage, shared_preferences) and a temp folder for
  /// path_provider. A flowcheck run never touches the phone's real keystore:
  /// every flow starts with empty storage, which is exactly the fresh state
  /// the per-flow runs promise. A flow can still answer these channels itself
  /// via device settings (its handlers win - see apply()).
  void _installStorage() {
    if (!_installed.contains(_secureStorage)) {
      _on(_secureStorage, (call) async {
        final args = call.arguments as Map?;
        final key = args?['key'] as String?;
        switch (call.method) {
          case 'read':
            return _secureData[key];
          case 'write':
            final val = args?['value'] as String?;
            if (key != null) {
              if (val == null) {
                _secureData.remove(key);
              } else {
                _secureData[key] = val;
              }
            }
          case 'delete':
            _secureData.remove(key);
          case 'deleteAll':
            _secureData.clear();
          case 'readAll':
            return Map<String, String>.of(_secureData);
          case 'containsKey':
            return _secureData.containsKey(key);
          case 'isProtectedDataAvailable':
            return true;
        }
        return null;
      });
    }
    if (!_installed.contains(_sharedPrefs)) {
      _on(_sharedPrefs, (call) async {
        final args = call.arguments as Map?;
        final key = args?['key'] as String?;
        bool matchesFilter(String k) {
          final prefix = args?['prefix'] as String?;
          if (prefix != null && prefix.isNotEmpty && !k.startsWith(prefix)) return false;
          final allow = (args?['allowList'] as List?)?.cast<String>().toSet();
          if (allow != null && !allow.contains(k)) return false;
          return true;
        }

        switch (call.method) {
          case 'getAll':
            return Map<String, Object?>.of(_prefs);
          case 'getAllWithPrefix':
          case 'getAllWithParameters':
            return {
              for (final e in _prefs.entries)
                if (matchesFilter(e.key)) e.key: e.value,
            };
          case 'setValue':
          case 'setBool':
          case 'setInt':
          case 'setDouble':
          case 'setString':
          case 'setStringList':
            if (key != null) _prefs[key] = args?['value'];
            return true;
          case 'remove':
            _prefs.remove(key);
            return true;
          case 'clear':
            _prefs.clear();
            return true;
          case 'clearWithPrefix':
          case 'clearWithParameters':
            _prefs.removeWhere((k, _) => matchesFilter(k));
            return true;
          case 'commit':
            return true;
        }
        return null;
      });
    }
    if (!_installed.contains(_pathProvider)) {
      _on(_pathProvider, (call) async {
        _tmp ??= Directory.systemTemp.createTempSync('flowcheck').path;
        final sub = switch (call.method) {
          'getTemporaryDirectory' => 'tmp',
          'getApplicationSupportDirectory' => 'support',
          'getLibraryDirectory' => 'lib',
          'getExternalStorageDirectory' || 'getExternalStorageDirectories' => 'ext',
          'getDownloadsDirectory' => 'downloads',
          _ => 'docs',
        };
        final dir = Directory('$_tmp/$sub')..createSync(recursive: true);
        return call.method == 'getExternalStorageDirectories' ? [dir.path] : dir.path;
      });
    }
  }


  // record (fake microphone / audio recording) -------------------------------

  static const _recordChannel = 'com.llfbandit.record/messages';
  bool _recording = false;
  bool _paused = false;
  String? _recordedPath;

  /// Generates a small valid PCM 16-bit mono WAV file of silence.
  static Uint8List silentWav({int durationMs = 100, int sampleRate = 8000}) {
    final numSamples = (sampleRate * durationMs) ~/ 1000;
    final dataSize = numSamples * 2;
    final bytes = ByteData(44 + dataSize);
    void ascii(int offset, String s) {
      for (var i = 0; i < s.length; i++) {
        bytes.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    ascii(0, 'RIFF');
    bytes.setUint32(4, 36 + dataSize, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    bytes.setUint32(16, 16, Endian.little); // PCM chunk size
    bytes.setUint16(20, 1, Endian.little); // PCM format
    bytes.setUint16(22, 1, Endian.little); // mono
    bytes.setUint32(24, sampleRate, Endian.little);
    bytes.setUint32(28, sampleRate * 2, Endian.little); // byte rate
    bytes.setUint16(32, 2, Endian.little); // block align
    bytes.setUint16(34, 16, Endian.little); // bits per sample
    ascii(36, 'data');
    bytes.setUint32(40, dataSize, Endian.little);
    return bytes.buffer.asUint8List();
  }

  /// Answers the `record` plugin channel so apps checking mic permission,
  /// starting/stopping audio recording, or reading amplitude work without real
  /// microphone hardware.
  void _installAudioRecorder() {
    if (_installed.contains(_recordChannel) || _settings().channels.containsKey(_recordChannel)) return;
    _on(_recordChannel, (call) async {
      final args = call.arguments is Map ? call.arguments as Map : const <Object?, Object?>{};
      final granted = _settings().answerFor('microphone') == PermissionAnswer.grant;
      switch (call.method) {
        case 'create':
          return null;
        case 'hasPermission':
          onCall('microphone permission asked → ${granted ? 'granted' : 'denied'}');
          return granted;
        case 'start':
          if (!granted) {
            onCall('audio recording blocked (microphone permission denied)');
            throw PlatformException(code: 'PERMISSION_DENIED', message: 'microphone permission denied by the flow');
          }
          final requestedPath = args['path'] as String?;
          final ext = _audioExt(_settings().audioName);
          final targetPath = (requestedPath != null && requestedPath.isNotEmpty)
              ? requestedPath
              : '${Directory.systemTemp.path}/flowcheck_audio_${DateTime.now().microsecondsSinceEpoch}$ext';
          final file = File(targetPath);
          file.parent.createSync(recursive: true);
          file.writeAsBytesSync(_settings().audio ?? silentWav());
          _recordedPath = file.path;
          _recording = true;
          _paused = false;
          onCall('audio recording started (${_settings().audio != null ? _settings().audioName ?? 'fixture' : 'silent wav'})');
          return null;
        case 'stop':
          _recording = false;
          _paused = false;
          final path = _recordedPath;
          onCall('audio recording stopped');
          return path;
        case 'cancel':
          _recording = false;
          _paused = false;
          _recordedPath = null;
          onCall('audio recording cancelled');
          return null;
        case 'pause':
          _paused = true;
          return null;
        case 'resume':
          _paused = false;
          return null;
        case 'isRecording':
          return _recording;
        case 'isPaused':
          return _paused;
        case 'getAmplitude':
          return {'current': _recording && !_paused ? -18.0 : -160.0, 'max': -12.0};
        case 'isEncoderSupported':
          return true;
        case 'listInputDevices':
          return [
            {'id': 'flowcheck_mic', 'label': 'Flowcheck Fake Microphone'},
          ];
        case 'dispose':
          _recording = false;
          _paused = false;
          return null;
      }
      return null;
    });
  }

  static String _audioExt(String? name) {
    if (name == null || !name.contains('.')) return '.wav';
    final dot = name.lastIndexOf('.');
    final ext = name.substring(dot);
    return ext.length <= 6 ? ext : '.wav';
  }

  // permission_handler -------------------------------------------------------

  static const _permissionChannel = 'flutter.baseflow.com/permissions/methods';

  /// permission_handler's Permission enum, by index.
  static const permissionNames = <int, String>{
    0: 'calendar', 1: 'camera', 2: 'contacts', 3: 'location', 4: 'location_always', 5: 'location_when_in_use',
    6: 'media_library', 7: 'microphone', 8: 'phone', 9: 'photos', 10: 'photos_add_only', 11: 'reminders',
    12: 'sensors', 13: 'sms', 14: 'speech', 15: 'storage', 16: 'ignore_battery_optimizations', 17: 'notification',
    18: 'access_media_location', 19: 'activity_recognition', 21: 'bluetooth', 22: 'manage_external_storage',
    23: 'system_alert_window', 24: 'request_install_packages', 25: 'app_tracking_transparency', 26: 'critical_alerts',
    27: 'access_notification_policy', 28: 'bluetooth_scan', 29: 'bluetooth_advertise', 30: 'bluetooth_connect',
    31: 'nearby_wifi_devices', 32: 'videos', 33: 'audio', 34: 'schedule_exact_alarm',
    35: 'sensors_always', 36: 'calendar_write_only', 37: 'calendar_full_access',
    38: 'assistant', 39: 'background_refresh', 40: 'access_local_network',
  };

  int _status(int p) {
    final name = permissionNames[p] ?? 'permission_$p';
    // "location" covers its two narrower kinds unless they are named.
    final s = _settings();
    final key = s.permissions.containsKey(name) ? name : (name.startsWith('location') ? 'location' : name);
    return s.answerFor(key).code;
  }

  Future<Object?> _permissions(MethodCall call) async {
    switch (call.method) {
      case 'checkPermissionStatus':
        return _status(call.arguments as int);
      case 'checkServiceStatus':
        return 1; // enabled
      case 'requestPermissions':
        final asked = (call.arguments as List).cast<int>();
        final out = {for (final p in asked) p: _status(p)};
        onCall('permission asked: ${[for (final p in asked) '${permissionNames[p] ?? p} → ${_word(out[p]!)}'].join(', ')}');
        return out;
      case 'shouldShowRequestPermissionRationale':
        return false;
      case 'openAppSettings':
        onCall('app settings opened');
        return true;
    }
    return null;
  }

  static String _word(int code) => const {0: 'denied', 1: 'granted', 2: 'restricted', 3: 'limited', 4: 'denied forever'}[code] ?? '$code';

  // geolocator ---------------------------------------------------------------

  static const _geoChannels = ['flutter.baseflow.com/geolocator', 'flutter.baseflow.com/geolocator_android', 'flutter.baseflow.com/geolocator_apple'];

  int _geoPermission() {
    final a = _settings().answerFor('location');
    // geolocator: denied 0, deniedForever 1, whileInUse 2, always 3
    return switch (a) { PermissionAnswer.grant || PermissionAnswer.limited => 2, PermissionAnswer.denyForever => 1, _ => 0 };
  }

  Future<Object?> _geolocator(MethodCall call) async {
    final loc = _settings().location;
    switch (call.method) {
      case 'checkPermission':
        return _geoPermission();
      case 'requestPermission':
        onCall('location permission asked → ${const ['denied', 'denied forever', 'granted', 'always'][_geoPermission()]}');
        return _geoPermission();
      case 'isLocationServiceEnabled':
        return true;
      case 'getCurrentPosition':
      case 'getLastKnownPosition':
        if (_geoPermission() < 2) {
          throw PlatformException(code: 'PERMISSION_DENIED', message: 'location permission denied by the flow');
        }
        onCall('location read: ${loc?.lat}, ${loc?.lng}');
        if (loc == null) return null;
        return {
          'latitude': loc.lat,
          'longitude': loc.lng,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
          'accuracy': 5.0,
          'altitude': 0.0,
          'altitude_accuracy': 1.0,
          'heading': 0.0,
          'heading_accuracy': 1.0,
          'speed': 0.0,
          'speed_accuracy': 1.0,
          'is_mocked': true,
        };
      case 'getLocationAccuracy':
        return 0; // precise
    }
    return null;
  }
}
