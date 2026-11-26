import 'package:flowcheck/src/cli/device_picker.dart';
import 'package:flowcheck/src/cli/run_printer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseDevicesJson', () {
    test('parses phones, emulators, desktop, and web devices', () {
      const json = '''
Some flutter preamble warning before JSON
[
  {
    "name": "Redmi Note 13",
    "id": "b33145a",
    "isSupported": true,
    "targetPlatform": "android-arm64",
    "emulator": false,
    "sdk": "Android 14 (API 34)"
  },
  {
    "name": "sdk gphone64 x86 64",
    "id": "emulator-5554",
    "isSupported": true,
    "targetPlatform": "android-x64",
    "emulator": true,
    "emulatorId": "Pixel_7_API_34",
    "sdk": "Android 14 (API 34)"
  },
  {
    "name": "iPhone 16 Pro",
    "id": "A1B2C3D4-E5F6",
    "isSupported": true,
    "targetPlatform": "ios",
    "emulator": true,
    "sdk": "iOS 18.0"
  },
  {
    "name": "Windows",
    "id": "windows",
    "isSupported": true,
    "targetPlatform": "windows-x64",
    "emulator": false
  },
  {
    "name": "Linux",
    "id": "linux",
    "isSupported": true,
    "targetPlatform": "linux-x64",
    "emulator": false
  },
  {
    "name": "Chrome",
    "id": "chrome",
    "isSupported": true,
    "targetPlatform": "web-javascript",
    "emulator": false
  },
  {
    "name": "Unsupported Device",
    "id": "bad",
    "isSupported": false,
    "targetPlatform": "android-arm64",
    "emulator": false
  }
]
''';
      final devices = DevicePicker.parseDevicesJson(json);
      expect(devices, hasLength(6));

      expect(devices[0].id, 'b33145a');
      expect(devices[0].kind, DeviceKind.phone);
      expect(devices[0].platform, 'android');
      expect(devices[0].isDesktop, isFalse);
      expect(devices[0].needsLaunch, isFalse);

      expect(devices[1].id, 'emulator-5554');
      expect(devices[1].kind, DeviceKind.emulator);
      expect(devices[1].emulatorId, 'Pixel_7_API_34');

      expect(devices[2].kind, DeviceKind.emulator);
      expect(devices[2].platform, 'ios');

      expect(devices[3].kind, DeviceKind.desktop);
      expect(devices[3].platform, 'windows');
      expect(devices[3].isDesktop, isTrue);

      expect(devices[4].kind, DeviceKind.desktop);
      expect(devices[4].platform, 'linux');

      expect(devices[5].kind, DeviceKind.web);
      expect(devices[5].platform, 'web');
    });

    test('returns empty list on empty or invalid output', () {
      expect(DevicePicker.parseDevicesJson(''), isEmpty);
      expect(DevicePicker.parseDevicesJson('no devices'), isEmpty);
      expect(DevicePicker.parseDevicesJson('[]'), isEmpty);
    });
  });

  group('parseEmulatorsText', () {
    test('parses bullet-separated emulator table and skips header/footer', () {
      const text = '''
2 available emulators:

Id             • Name           • Manufacturer • Platform

Pixel_7_API_34 • Pixel 7 API 34 • Google       • android
apple_ios_sim  • iOS Simulator  • Apple        • ios

To run an emulator, run 'flutter emulators --launch <emulator id>'.
''';
      final emus = DevicePicker.parseEmulatorsText(text);
      expect(emus, hasLength(2));
      expect(emus[0].id, 'Pixel_7_API_34');
      expect(emus[0].name, 'Pixel 7 API 34');
      expect(emus[0].platform, 'android');
      expect(emus[0].kind, DeviceKind.availableEmulator);
      expect(emus[0].needsLaunch, isTrue);

      expect(emus[1].id, 'apple_ios_sim');
      expect(emus[1].platform, 'ios');
    });
  });

  group('merge and deduplication', () {
    test('removes unlaunched emulators that are already running and orders phones first', () {
      const connected = [
        DeviceTarget(id: 'chrome', name: 'Chrome', platform: 'web', kind: DeviceKind.web),
        DeviceTarget(id: 'linux', name: 'Linux', platform: 'linux', kind: DeviceKind.desktop),
        DeviceTarget(id: 'emulator-5554', name: 'sdk gphone64', platform: 'android', kind: DeviceKind.emulator, emulatorId: 'Pixel_7_API_34'),
        DeviceTarget(id: 'b33145a', name: 'Redmi Note 13', platform: 'android', kind: DeviceKind.phone),
      ];
      const emulators = [
        DeviceTarget(id: 'Pixel_7_API_34', name: 'Pixel 7 API 34', platform: 'android', kind: DeviceKind.availableEmulator, emulatorId: 'Pixel_7_API_34'),
        DeviceTarget(id: 'halalna', name: 'halalna', platform: 'android', kind: DeviceKind.availableEmulator, emulatorId: 'halalna'),
      ];

      final merged = DevicePicker.merge(connected, emulators);
      expect(merged.map((d) => d.id).toList(), ['b33145a', 'emulator-5554', 'halalna', 'linux', 'chrome']);
      expect(merged[2].needsLaunch, isTrue);
    });
  });

  group('formatting', () {
    test('formatRow and formatTable render cleanly in plain ASCII', () {
      const plain = Term(ansi: false);
      const targets = [
        DeviceTarget(id: 'b33145a', name: 'Redmi Note 13', platform: 'android', kind: DeviceKind.phone),
        DeviceTarget(id: 'halalna', name: 'halalna', platform: 'android', kind: DeviceKind.availableEmulator),
      ];
      expect(DevicePicker.formatRow(targets[0], selected: true, index: 0, term: plain),
          '  > 1. Redmi Note 13 (b33145a)  [android · phone]');
      expect(DevicePicker.formatRow(targets[1], selected: false, index: 1, term: plain),
          '    2. halalna (halalna)  [android · emulator (not running)]');

      final table = DevicePicker.formatTable(targets, term: plain);
      expect(table, hasLength(3));
      expect(table[0], contains('Device'));
      expect(table[1], contains('Redmi Note 13'));
      expect(table[2], contains('emulator (not running)'));
    });
  });
}
