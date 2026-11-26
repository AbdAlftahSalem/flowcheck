import 'dart:io';

/// Facts about the Flutter app in the current folder.
class Project {
  Project(this.dir, this.name, this.pubspec);

  final Directory dir;
  final String name;
  final String pubspec;

  static Project load() {
    final p = File('pubspec.yaml');
    if (!p.existsSync()) throw const FormatException('run this from your app folder (where pubspec.yaml is)');
    final text = p.readAsStringSync();
    final name = RegExp(r'^name:\s*(\S+)', multiLine: true).firstMatch(text)?.group(1);
    if (name == null) throw const FormatException('could not read the app name from pubspec.yaml');
    return Project(Directory.current, name, text);
  }

  bool has(String package) => RegExp('^\\s+$package:', multiLine: true).hasMatch(pubspec);

  /// Missing dev dependencies flowcheck needs, as pubspec lines.
  List<String> missingDeps({required bool driver}) => [
        if (!has('integration_test')) 'integration_test:\n    sdk: flutter',
        if (driver && !has('flutter_driver')) 'flutter_driver:\n    sdk: flutter',
        if (!has('flowcheck')) 'flowcheck: (path or git)',
      ];

  static String get flutter => Platform.isWindows ? 'flutter.bat' : 'flutter';

  /// The Android applicationId, for clearing the app's data between flows.
  String? androidApplicationId() {
    for (final f in [File('${dir.path}/android/app/build.gradle.kts'), File('${dir.path}/android/app/build.gradle')]) {
      if (!f.existsSync()) continue;
      final m = RegExp(r'''applicationId\s*=?\s*["']([^"']+)["']''').firstMatch(f.readAsStringSync());
      if (m != null) return m.group(1);
    }
    final manifest = File('${dir.path}/android/app/src/main/AndroidManifest.xml');
    if (manifest.existsSync()) {
      final m = RegExp('package="([^"]+)"').firstMatch(manifest.readAsStringSync());
      if (m != null) return m.group(1);
    }
    return null;
  }

  /// The adb that flutter itself uses, or plain `adb` when only PATH has it.
  static String get adb {
    for (final v in ['ANDROID_SDK_ROOT', 'ANDROID_HOME']) {
      final root = Platform.environment[v];
      if (root == null || root.isEmpty) continue;
      final exe = Platform.isWindows ? 'adb.exe' : 'adb';
      final p = '$root${Platform.pathSeparator}platform-tools${Platform.pathSeparator}$exe';
      if (File(p).existsSync()) return p;
    }
    return 'adb';
  }
}
