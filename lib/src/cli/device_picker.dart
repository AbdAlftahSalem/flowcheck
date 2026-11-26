import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'project.dart';
import 'run_printer.dart';

/// What kind of target a [DeviceTarget] represents.
enum DeviceKind {
  phone,
  emulator,
  availableEmulator,
  desktop,
  web,
}

/// A connected Flutter device or an unlaunched emulator/simulator.
class DeviceTarget {
  const DeviceTarget({
    required this.id,
    required this.name,
    required this.platform,
    required this.kind,
    this.emulatorId,
    this.sdk,
  });

  final String id;
  final String name;
  final String platform;
  final DeviceKind kind;
  final String? emulatorId;
  final String? sdk;

  /// True when this target is an unlaunched emulator that must be started first.
  bool get needsLaunch => kind == DeviceKind.availableEmulator;

  /// True when this target runs via `flutter test -d <id>` instead of `flutter drive`.
  bool get isDesktop => kind == DeviceKind.desktop;

  /// Short human label for the device type.
  String get kindLabel => switch (kind) {
        DeviceKind.phone => 'phone',
        DeviceKind.emulator => 'emulator (running)',
        DeviceKind.availableEmulator => 'emulator (not running)',
        DeviceKind.desktop => 'desktop',
        DeviceKind.web => 'web',
      };

  /// Sort priority: physical phones -> running emulators -> launchable emulators -> desktop -> web.
  int get sortOrder => switch (kind) {
        DeviceKind.phone => 0,
        DeviceKind.emulator => 1,
        DeviceKind.availableEmulator => 2,
        DeviceKind.desktop => 3,
        DeviceKind.web => 4,
      };

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'platform': platform,
        'kind': kind.name,
        'running': !needsLaunch,
        if (emulatorId != null) 'emulator_id': emulatorId,
        if (sdk != null) 'sdk': sdk,
      };
}

/// Discovers connected devices and unlaunched emulators via Flutter, and lets
/// the user pick one interactively in a terminal with arrow keys.
class DevicePicker {
  /// Parses the JSON output of `flutter devices --machine`.
  static List<DeviceTarget> parseDevicesJson(String raw) {
    final start = raw.indexOf('[');
    final end = raw.lastIndexOf(']');
    if (start < 0 || end <= start) return const [];
    final decoded = jsonDecode(raw.substring(start, end + 1));
    if (decoded is! List) return const [];
    final out = <DeviceTarget>[];
    for (final item in decoded) {
      if (item is! Map) continue;
      if (item['isSupported'] == false) continue;
      final id = '${item['id'] ?? ''}'.trim();
      final name = '${item['name'] ?? id}'.trim();
      if (id.isEmpty) continue;
      final targetPlatform = '${item['targetPlatform'] ?? ''}'.toLowerCase();
      final isEmu = item['emulator'] == true;
      final emuId = item['emulatorId'] as String?;
      final sdk = item['sdk'] as String?;
      final (platform, kind) = _classify(id, targetPlatform, isEmu);
      out.add(DeviceTarget(
        id: id,
        name: name,
        platform: platform,
        kind: kind,
        emulatorId: emuId,
        sdk: sdk,
      ));
    }
    return out;
  }

  static (String, DeviceKind) _classify(String id, String targetPlatform, bool isEmulator) {
    final lowerId = id.toLowerCase();
    if (targetPlatform.contains('web') || lowerId == 'chrome' || lowerId == 'edge' || lowerId == 'web-server') {
      return ('web', DeviceKind.web);
    }
    if (targetPlatform.startsWith('linux') || lowerId == 'linux') {
      return ('linux', DeviceKind.desktop);
    }
    if (targetPlatform.startsWith('windows') || lowerId == 'windows') {
      return ('windows', DeviceKind.desktop);
    }
    if (targetPlatform.startsWith('darwin') || targetPlatform.startsWith('macos') || lowerId == 'macos') {
      return ('macos', DeviceKind.desktop);
    }
    if (targetPlatform.startsWith('ios')) {
      return ('ios', isEmulator ? DeviceKind.emulator : DeviceKind.phone);
    }
    if (targetPlatform.startsWith('android')) {
      return ('android', isEmulator ? DeviceKind.emulator : DeviceKind.phone);
    }
    return (targetPlatform.isEmpty ? 'unknown' : targetPlatform, isEmulator ? DeviceKind.emulator : DeviceKind.phone);
  }

  /// Parses the text output of `flutter emulators`.
  static List<DeviceTarget> parseEmulatorsText(String raw) {
    final out = <DeviceTarget>[];
    for (final line in const LineSplitter().convert(raw)) {
      if (!line.contains('•')) continue;
      final parts = line.split('•').map((p) => p.trim()).toList();
      if (parts.length < 4) continue;
      final id = parts[0];
      final name = parts[1];
      final platform = parts[3].toLowerCase();
      // Skip table header line: "Id • Name • Manufacturer • Platform"
      if (id.toLowerCase() == 'id' && name.toLowerCase() == 'name') continue;
      if (id.isEmpty) continue;
      out.add(DeviceTarget(
        id: id,
        name: name.isEmpty ? id : name,
        platform: platform.isEmpty ? 'android' : platform,
        kind: DeviceKind.availableEmulator,
        emulatorId: id,
      ));
    }
    return out;
  }

  /// Combines connected devices and available emulators, removing any
  /// unlaunched emulator that is already running, and sorts by priority.
  static List<DeviceTarget> merge(List<DeviceTarget> connected, List<DeviceTarget> emulators) {
    final runningEmuIds = <String>{};
    final runningNames = <String>{};
    for (final d in connected) {
      if (d.kind == DeviceKind.emulator) {
        if (d.emulatorId != null && d.emulatorId!.isNotEmpty) {
          runningEmuIds.add(d.emulatorId!.toLowerCase());
        }
        runningEmuIds.add(d.id.toLowerCase());
        runningNames.add(d.name.toLowerCase());
      }
    }
    final merged = <DeviceTarget>[...connected];
    for (final e in emulators) {
      final idLower = e.id.toLowerCase();
      final nameLower = e.name.toLowerCase();
      final alreadyRunning = runningEmuIds.contains(idLower) ||
          runningNames.any((n) => n == nameLower || n.contains(nameLower) || n.contains(idLower));
      if (!alreadyRunning) merged.add(e);
    }
    merged.sort((a, b) {
      final c = a.sortOrder.compareTo(b.sortOrder);
      return c != 0 ? c : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return merged;
  }

  /// Discovers both connected devices and available emulators from Flutter.
  static Future<List<DeviceTarget>> discover({Duration timeout = const Duration(seconds: 20)}) async {
    final results = await Future.wait([
      _runFlutter(['devices', '--machine'], timeout),
      _runFlutter(['emulators'], timeout),
    ]);
    final connected = results[0] == null ? const <DeviceTarget>[] : parseDevicesJson(results[0]!);
    final emulators = results[1] == null ? const <DeviceTarget>[] : parseEmulatorsText(results[1]!);
    return merge(connected, emulators);
  }

  static Future<String?> _runFlutter(List<String> args, Duration timeout) async {
    try {
      final r = await Process.run(Project.flutter, args, runInShell: Platform.isWindows).timeout(timeout);
      if (r.exitCode != 0) return null;
      return '${r.stdout}';
    } catch (_) {
      return null;
    }
  }

  /// Formats a single device line for printing in lists or the picker.
  static String formatRow(DeviceTarget d, {bool selected = false, int? index, Term? term}) {
    final t = term ?? const Term(ansi: false);
    final pointer = selected ? (t.ansi ? t.green('❯') : '>') : ' ';
    final numPrefix = index != null ? '${index + 1}. ' : '';
    final label = '${d.name} (${d.id})';
    final meta = '[${d.platform} · ${d.kindLabel}]';
    if (selected && t.ansi) {
      return '  $pointer ${t.bold('$numPrefix$label')}  ${t.dim(meta)}';
    }
    return '  $pointer $numPrefix$label  ${t.dim(meta)}';
  }

  /// Formats a non-interactive aligned table of all discovered devices.
  static List<String> formatTable(List<DeviceTarget> targets, {Term? term}) {
    final t = term ?? Term.pick();
    if (targets.isEmpty) {
      return [t.dim('No devices or emulators found. Connect a phone, start an emulator, or run "flutter emulators".')];
    }
    var nameW = 6, idW = 2, platW = 8;
    for (final d in targets) {
      if (d.name.length > nameW) nameW = d.name.length;
      if (d.id.length > idW) idW = d.id.length;
      if (d.platform.length > platW) platW = d.platform.length;
    }
    final lines = <String>[
      t.bold('  ${'Device'.padRight(nameW)}  ${'ID'.padRight(idW)}  ${'Platform'.padRight(platW)}  Type'),
    ];
    for (final d in targets) {
      final typeStr = d.needsLaunch ? t.yellow(d.kindLabel) : t.green(d.kindLabel);
      lines.add('  ${d.name.padRight(nameW)}  ${t.dim(d.id.padRight(idW))}  ${d.platform.padRight(platW)}  $typeStr');
    }
    return lines;
  }

  /// Prompts the user to pick a device interactively.
  ///
  /// Uses arrow keys (↑/↓, j/k, Enter, q/Esc) when raw mode is available,
  /// falls back to numbered input if raw mode throws (e.g. legacy Windows
  /// consoles), and returns null immediately on non-interactive terminals.
  static Future<DeviceTarget?> pick(List<DeviceTarget> targets, {Term? term}) async {
    if (targets.isEmpty) return null;
    if (!stdin.hasTerminal || !stdout.hasTerminal) return null;
    final t = term ?? Term.pick();
    try {
      return await _pickWithArrows(targets, t);
    } on StdinException {
      return _pickByNumber(targets, t);
    } catch (_) {
      return _pickByNumber(targets, t);
    }
  }

  static Future<DeviceTarget?> _pickWithArrows(List<DeviceTarget> targets, Term t) async {
    final prevLine = stdin.lineMode;
    final prevEcho = stdin.echoMode;
    stdin.echoMode = false;
    stdin.lineMode = false;

    var selected = 0;
    final totalLines = targets.length + 1;

    void render({required bool first}) {
      if (!first) {
        stdout.write('\x1B[${totalLines}A');
      }
      stdout.write('\x1B[2K${t.bold('Select a device')} ${t.dim('(↑/↓ or j/k, Enter to run, q to cancel)')}\n');
      for (var i = 0; i < targets.length; i++) {
        stdout.write('\x1B[2K${formatRow(targets[i], selected: i == selected, index: i, term: t)}\n');
      }
    }

    try {
      render(first: true);
      while (true) {
        final b = stdin.readByteSync();
        if (b < 0 || b == 3 || b == 113 || b == 81) {
          // EOF, Ctrl-C, 'q', 'Q'
          return null;
        }
        if (b == 10 || b == 13) {
          // Enter
          return targets[selected];
        }
        if (b == 106 || b == 74) {
          // 'j' / 'J' down
          selected = (selected + 1) % targets.length;
          render(first: false);
        } else if (b == 107 || b == 75) {
          // 'k' / 'K' up
          selected = (selected - 1 + targets.length) % targets.length;
          render(first: false);
        } else if (b == 27) {
          // ESC sequence: arrow keys send ESC [ A (up) / ESC [ B (down)
          final next = stdin.readByteSync();
          if (next == 91 || next == 79) {
            final code = stdin.readByteSync();
            if (code == 65) {
              selected = (selected - 1 + targets.length) % targets.length;
              render(first: false);
            } else if (code == 66) {
              selected = (selected + 1) % targets.length;
              render(first: false);
            }
          } else {
            return null;
          }
        }
      }
    } finally {
      try {
        stdin.lineMode = prevLine;
        stdin.echoMode = prevEcho;
      } catch (_) {}
    }
  }

  static DeviceTarget? _pickByNumber(List<DeviceTarget> targets, Term t) {
    stdout.writeln(t.bold('Select a device:'));
    for (var i = 0; i < targets.length; i++) {
      stdout.writeln(formatRow(targets[i], index: i, term: t));
    }
    stdout.write('Enter number [1-${targets.length}] (or q to cancel): ');
    final line = stdin.readLineSync()?.trim();
    if (line == null || line.isEmpty || line.toLowerCase() == 'q') return null;
    final n = int.tryParse(line);
    if (n == null || n < 1 || n > targets.length) return null;
    return targets[n - 1];
  }

  /// Launches an unlaunched emulator and waits until it appears in `flutter devices --machine`.
  static Future<String> launchAndWait(
    DeviceTarget emulator, {
    Duration timeout = const Duration(seconds: 120),
    Term? term,
  }) async {
    final t = term ?? Term.pick();
    final beforeRaw = await _runFlutter(['devices', '--machine'], const Duration(seconds: 15));
    final beforeIds = {
      for (final d in (beforeRaw == null ? const <DeviceTarget>[] : parseDevicesJson(beforeRaw))) d.id,
    };

    stdout.writeln(t.dim(t.ansi ? '  » launching emulator ${emulator.name} (${emulator.id})…' : '  > launching emulator ${emulator.name} (${emulator.id})...'));
    final launch = await Process.run(
      Project.flutter,
      ['emulators', '--launch', emulator.id],
      runInShell: Platform.isWindows,
    ).timeout(const Duration(seconds: 30));
    if (launch.exitCode != 0) {
      throw Exception('could not launch emulator ${emulator.id}: ${launch.stderr}'.trim());
    }

    final deadline = DateTime.now().add(timeout);
    var lastBeat = DateTime.now();
    while (DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(seconds: 2));
      final raw = await _runFlutter(['devices', '--machine'], const Duration(seconds: 15));
      if (raw != null) {
        final now = parseDevicesJson(raw);
        for (final d in now) {
          if (!beforeIds.contains(d.id)) {
            stdout.writeln(t.dim(t.ansi ? '  » ${d.name} (${d.id}) is ready' : '  > ${d.name} (${d.id}) is ready'));
            return d.id;
          }
          if (d.emulatorId?.toLowerCase() == emulator.id.toLowerCase()) {
            stdout.writeln(t.dim(t.ansi ? '  » ${d.name} (${d.id}) is ready' : '  > ${d.name} (${d.id}) is ready'));
            return d.id;
          }
        }
      }
      if (DateTime.now().difference(lastBeat) >= const Duration(seconds: 10)) {
        lastBeat = DateTime.now();
        stdout.writeln(t.dim('  … waiting for ${emulator.name} to boot…'));
      }
    }
    throw Exception('timed out waiting for emulator ${emulator.id} to appear in "flutter devices"');
  }
}
