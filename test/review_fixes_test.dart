import 'dart:io';

import 'package:flowcheck/src/cli/project.dart';
import 'package:flowcheck/src/device/device_settings.dart';
import 'package:flowcheck/src/device/device_sim.dart';
import 'package:flowcheck/src/device/fake_image_picker.dart';
import 'package:flowcheck/src/device/plugin_channels.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PluginChannels startup storage', () {
    late PluginChannels channels;

    setUp(() {
      PluginChannels.resetStorage();
      channels = PluginChannels(() => DeviceSettings(), onCall: (_) {})..apply();
    });

    tearDown(() {
      channels.dispose();
      PluginChannels.resetStorage();
    });

    test('shared_preferences handles typed setters and filtered getAll/clear', () async {
      const ch = MethodChannel('plugins.flutter.io/shared_preferences');
      expect(await ch.invokeMethod<bool>('setString', {'key': 'flutter.token', 'value': 'abc'}), isTrue);
      expect(await ch.invokeMethod<bool>('setBool', {'key': 'flutter.seen', 'value': true}), isTrue);
      expect(await ch.invokeMethod<bool>('setInt', {'key': 'flutter.count', 'value': 7}), isTrue);
      expect(await ch.invokeMethod<bool>('setDouble', {'key': 'other.rate', 'value': 1.5}), isTrue);
      expect(await ch.invokeMethod<bool>('setStringList', {'key': 'flutter.tags', 'value': ['a', 'b']}), isTrue);

      final all = await ch.invokeMapMethod<String, Object?>('getAll');
      expect(all, hasLength(5));

      final prefixed = await ch.invokeMapMethod<String, Object?>('getAllWithParameters', {
        'prefix': 'flutter.',
        'allowList': null,
      });
      expect(prefixed!.keys, unorderedEquals(['flutter.token', 'flutter.seen', 'flutter.count', 'flutter.tags']));

      final allowed = await ch.invokeMapMethod<String, Object?>('getAllWithParameters', {
        'prefix': 'flutter.',
        'allowList': ['flutter.token'],
      });
      expect(allowed, {'flutter.token': 'abc'});

      expect(await ch.invokeMethod<bool>('clearWithParameters', {'prefix': 'flutter.', 'allowList': null}), isTrue);
      final afterClear = await ch.invokeMapMethod<String, Object?>('getAll');
      expect(afterClear, {'other.rate': 1.5});
    });

    test('flutter_secure_storage handles write/read/null-delete/isProtectedDataAvailable', () async {
      const ch = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
      expect(await ch.invokeMethod<bool>('isProtectedDataAvailable'), isTrue);
      await ch.invokeMethod<void>('write', {'key': 'jwt', 'value': 'secret'});
      expect(await ch.invokeMethod<String>('read', {'key': 'jwt'}), 'secret');
      expect(await ch.invokeMethod<bool>('containsKey', {'key': 'jwt'}), isTrue);
      await ch.invokeMethod<void>('write', {'key': 'jwt', 'value': null});
      expect(await ch.invokeMethod<bool>('containsKey', {'key': 'jwt'}), isFalse);
    });
  });

  group('Project.androidApplicationId', () {
    test('reads Kotlin DSL double-quoted and Groovy single-quoted applicationId', () {
      final tmp = Directory.systemTemp.createTempSync('flowcheck_proj_');
      addTearDown(() => tmp.deleteSync(recursive: true));

      final groovyDir = Directory('${tmp.path}/groovy')..createSync();
      File('${groovyDir.path}/android/app/build.gradle')
        ..createSync(recursive: true)
        ..writeAsStringSync("defaultConfig { applicationId 'com.example.groovy_app' }");
      expect(Project(groovyDir, 'groovy_app', '').androidApplicationId(), 'com.example.groovy_app');

      final ktsDir = Directory('${tmp.path}/kts')..createSync();
      File('${ktsDir.path}/android/app/build.gradle.kts')
        ..createSync(recursive: true)
        ..writeAsStringSync('defaultConfig { applicationId = "com.example.kts_app" }');
      expect(Project(ktsDir, 'kts_app', '').androidApplicationId(), 'com.example.kts_app');
    });
  });

  testWidgets('DeviceSim reinstall does not capture FakeImagePicker as real picker', (tester) async {
    final before = ImagePickerPlatform.instance;
    final sim = DeviceSim(tester, DeviceSettings(imageCancel: true));
    await sim.install();
    expect(ImagePickerPlatform.instance, isA<FakeImagePicker>());
    // Calling install() again (e.g. startup + runner) keeps the original platform picker.
    await sim.install();
    sim.dispose();
    expect(ImagePickerPlatform.instance, same(before));
  });
}
