import 'dart:convert';
import 'dart:io';

import 'package:flowcheck/src/cli/flow_files.dart';
import 'package:flowcheck/src/device/device_settings.dart';
import 'package:flowcheck/src/device/plugin_channels.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DeviceSettings', () {
    test('parses permissions string, map, wildcard, audio, image, location and channels', () {
      final s = DeviceSettings.parse({
        'permissions': {'*': 'deny', 'camera': 'grant', 'microphone': 'granted'},
        'image': {'base64': base64Encode([1, 2, 3])},
        'audio': {'base64': base64Encode([4, 5, 6, 7]), 'name': 'voice.wav'},
        'location': {'lat': 31.5, 'lng': 34.46},
        'channels': {
          'custom/ch': {'ping': 'pong'}
        },
      })!;

      expect(s.answerFor('camera'), PermissionAnswer.grant);
      expect(s.answerFor('microphone'), PermissionAnswer.grant);
      expect(s.answerFor('photos'), PermissionAnswer.deny);
      expect(s.image, [1, 2, 3]);
      expect(s.audio, [4, 5, 6, 7]);
      expect(s.audioName, 'voice.wav');
      expect(s.location, (lat: 31.5, lng: 34.46));
      expect(s.channels['custom/ch']!['ping'], 'pong');
      expect(s.touchesAudio, isTrue);

      final merged = s.merge(DeviceSettings(permissions: {'microphone': PermissionAnswer.deny}));
      expect(merged.answerFor('microphone'), PermissionAnswer.deny);
      expect(merged.answerFor('camera'), PermissionAnswer.grant);
      expect(merged.audio, [4, 5, 6, 7]);
    });
  });

  group('permission_handler codes', () {
    test('matches exact permission_handler_platform_interface integer values', () {
      expect(PluginChannels.permissionNames[1], 'camera');
      expect(PluginChannels.permissionNames[3], 'location');
      expect(PluginChannels.permissionNames[7], 'microphone');
      expect(PluginChannels.permissionNames[9], 'photos');
      expect(PluginChannels.permissionNames[15], 'storage');
      expect(PluginChannels.permissionNames[17], 'notification');
    });

    test('answers microphone permission requests according to device settings', () async {
      final log = <String>[];
      var settings = DeviceSettings(permissions: {'microphone': PermissionAnswer.grant});
      final ch = PluginChannels(() => settings, onCall: log.add)..apply();
      addTearDown(ch.dispose);

      const permCh = MethodChannel('flutter.baseflow.com/permissions/methods');
      expect(await permCh.invokeMethod<int>('checkPermissionStatus', 7), 1);

      settings = DeviceSettings(permissions: {'microphone': PermissionAnswer.deny});
      final req = await permCh.invokeMapMethod<int, int>('requestPermissions', [7]);
      expect(req, {7: 0});
      expect(log.last, contains('microphone → denied'));
    });
  });

  group('fake microphone / record plugin channel', () {
    const recordCh = MethodChannel('com.llfbandit.record/messages');

    test('records a valid silent WAV file by default and tracks state', () async {
      final log = <String>[];
      final settings = DeviceSettings(permissions: {'microphone': PermissionAnswer.grant});
      final ch = PluginChannels(() => settings, onCall: log.add)..apply();
      addTearDown(ch.dispose);

      expect(await recordCh.invokeMethod<bool>('hasPermission'), isTrue);
      expect(await recordCh.invokeMethod<bool>('isRecording'), isFalse);

      await recordCh.invokeMethod<void>('start', {'encoder': 'wav'});
      expect(await recordCh.invokeMethod<bool>('isRecording'), isTrue);
      final amp = await recordCh.invokeMapMethod<String, dynamic>('getAmplitude');
      expect((amp!['current'] as num), greaterThan(-50));

      await recordCh.invokeMethod<void>('pause');
      expect(await recordCh.invokeMethod<bool>('isPaused'), isTrue);
      await recordCh.invokeMethod<void>('resume');
      expect(await recordCh.invokeMethod<bool>('isPaused'), isFalse);

      final path = await recordCh.invokeMethod<String>('stop');
      expect(path, isNotNull);
      expect(await recordCh.invokeMethod<bool>('isRecording'), isFalse);

      final f = File(path!);
      addTearDown(() {
        if (f.existsSync()) f.deleteSync();
      });
      final bytes = f.readAsBytesSync();
      expect(bytes.length, greaterThan(44));
      expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE');
      expect(log, anyElement(contains('audio recording started')));
      expect(log, anyElement(contains('audio recording stopped')));
    });

    test('writes custom audio fixture bytes to requested path', () async {
      final tmp = Directory.systemTemp.createTempSync('flowcheck_audio_');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final customBytes = [0x52, 0x49, 0x46, 0x46, 1, 2, 3, 4];
      final settings = DeviceSettings(
        permissions: {'microphone': PermissionAnswer.grant},
        audio: customBytes,
        audioName: 'hello.wav',
      );
      final ch = PluginChannels(() => settings, onCall: (_) {})..apply();
      addTearDown(ch.dispose);

      final outPath = '${tmp.path}/out.wav';
      await recordCh.invokeMethod<void>('start', {'path': outPath});
      final returned = await recordCh.invokeMethod<String>('stop');
      expect(returned, outPath);
      expect(File(outPath).readAsBytesSync(), customBytes);
    });

    test('rejects start with PERMISSION_DENIED when microphone is denied', () async {
      final settings = DeviceSettings(permissions: {'microphone': PermissionAnswer.deny});
      final ch = PluginChannels(() => settings, onCall: (_) {})..apply();
      addTearDown(ch.dispose);

      expect(await recordCh.invokeMethod<bool>('hasPermission'), isFalse);
      await expectLater(
        () => recordCh.invokeMethod<void>('start', {}),
        throwsA(isA<PlatformException>().having((e) => e.code, 'code', 'PERMISSION_DENIED')),
      );
    });

    test('FlowFiles inlines device.audio fixture path as base64', () {
      final tmp = Directory.systemTemp.createTempSync('flowcheck_ff_');
      addTearDown(() => tmp.deleteSync(recursive: true));
      File('${tmp.path}/clip.wav').writeAsBytesSync(PluginChannels.silentWav(durationMs: 20));
      final flowFile = File('${tmp.path}/mic.json')
        ..writeAsStringSync(jsonEncode({
          'name': 'mic test',
          'device': {'permissions': {'microphone': 'grant'}, 'audio': 'clip.wav'},
          'steps': [{'wait': 10}],
        }));
      final loaded = jsonDecode(FlowFiles.load(flowFile.path)) as Map<String, dynamic>;
      final dev = loaded['device'] as Map<String, dynamic>;
      expect((dev['audio'] as Map)['base64'], isA<String>());
      expect((dev['audio'] as Map)['name'], 'clip.wav');
    });
  });
}
