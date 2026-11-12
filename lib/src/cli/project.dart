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
}
