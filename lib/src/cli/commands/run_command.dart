import 'dart:convert';
import 'dart:async';
import 'dart:io';

import '../../report/junit_writer.dart';
import '../device_picker.dart';
import '../flow_files.dart';
import '../generator.dart';
import '../index_page.dart';
import '../run_printer.dart';
import '../project.dart';
import '../video.dart';
import 'command.dart';

class RunCommand implements CliCommand {
  @override
  String get name => 'run';
  @override
  String get summary => 'run flows on a device and write the report';
  @override
  String get usage =>
      '''usage: dart run flowcheck run <flow.json | folder>... [options]

  -d, --device <id>     emulator-5554, a phone id, linux, windows, macos, vm (headless, CI) (default: interactive picker or flutter)
  --pick                pick a device or emulator interactively with arrow keys
  --out <dir>           report folder (default: flowcheck_report)
  --dart-define K=V     passed to the app (repeatable)
  --entry <file>        the file whose main() starts your app (default: lib/main.dart), e.g. lib/main_dev.dart
  --flavor <name>       build flavor, passed to flutter
  --clear-data          clear Android app data before each flow (destructive)
  --app-id <id>         Android application ID for --clear-data, including flavor suffixes
  --chain               let each flow continue from the screen the previous one ended on
                        (default: every flow starts a new test process; use --clear-data to reset Android data)
  --no-video            do not record the run video
  --keep-frames         keep the video's frames next to run.mp4
  --update-baseline     save this run's screenshots as the approved ones
  --open                open the report when done''';

  static const _desktop = {'linux', 'windows', 'macos', 'vm'};

  @override
  Future<int> run(List<String> raw) async {
    final a = Args(raw, flags: {
      'clear-data',
      'no-video',
      'keep-frames',
      'open',
      'help',
      'update-baseline',
      'chain',
      'pick'
    }, options: {
      'device',
      'out',
      'dart-define',
      'entry',
      'flavor',
      'app-id'
    }, short: {
      '-d': 'device',
      '-h': 'help'
    });
    if (a.flag('help')) {
      stdout.writeln(usage);
      return 0;
    }
    if (a.flag('chain') && a.flag('clear-data')) {
      throw UsageException('--clear-data cannot be combined with --chain');
    }
    final project = Project.load();
    final paths =
        _expandPaths(a.positional.isEmpty ? ['flowcheck'] : a.positional);
    if (paths.isEmpty)
      throw UsageException(
          'no flow files found (looked for *.json in ${a.positional.isEmpty ? 'flowcheck/' : a.positional.join(', ')})');

    final sources = <String>[];
    for (final p in paths) {
      try {
        var src = FlowFiles.load(p);
        if (a.flag('no-video')) {
          final j = jsonDecode(src) as Map<String, dynamic>;
          j['video'] = false;
          src = jsonEncode(j);
        }
        sources.add(src);
      } on FormatException catch (e) {
        stderr.writeln(Term.pick().red('✗ ${e.message}'));
        return 65;
      }
    }

    var device = a.option('device');
    final interactive = stdin.hasTerminal && stdout.hasTerminal;
    if (device == null && (a.flag('pick') || interactive)) {
      final targets = await DevicePicker.discover();
      if (a.flag('pick') && !interactive) {
        stderr.writeln(
            '--pick requires an interactive terminal. Available targets:');
        for (final l in DevicePicker.formatTable(targets,
            term: const Term(ansi: false))) {
          stderr.writeln(l);
        }
        return 64;
      }
      DeviceTarget? chosen;
      if (a.flag('pick')) {
        if (targets.isEmpty) {
          stderr.writeln(
              'no devices or emulators found (pass -d vm to run headless)');
          return 1;
        }
        chosen = await DevicePicker.pick(targets);
        if (chosen == null) {
          stdout.writeln('cancelled.');
          return 1;
        }
      } else if (targets.length > 1) {
        chosen = await DevicePicker.pick(targets);
        if (chosen == null) {
          stdout.writeln('cancelled.');
          return 1;
        }
      } else if (targets.length == 1) {
        chosen = targets.first;
      }
      if (chosen != null) {
        device = chosen.needsLaunch
            ? await DevicePicker.launchAndWait(chosen)
            : chosen.id;
      }
    }
    // Flow names become report directory names. Reject collisions before
    // launching so one flow cannot silently overwrite another's report.
    final slugs = <String>{};
    for (final src in sources) {
      final name =
          (jsonDecode(src) as Map<String, dynamic>)['name']?.toString() ??
              'flow';
      final slug = name.replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');
      if (slug.isEmpty || !slugs.add(slug.toLowerCase())) {
        throw UsageException(
            'flow names must produce unique, non-empty report folder names: $name');
      }
    }
    if (a.flag('chain')) {
      final modes = {
        for (final src in sources) (jsonDecode(src) as Map)['device_mode'] ?? 'simulated',
      };
      if (modes.length > 1) {
        throw UsageException('chained flows must use the same device_mode');
      }
    }
    final envNames = <String>{};
    final envPattern = RegExp(
        r'\$\{env\.([A-Za-z_][A-Za-z0-9_]*)\}|\$env:([A-Za-z_][A-Za-z0-9_]*)');
    for (final src in sources) {
      for (final m in envPattern.allMatches(src)) {
        envNames.add(m.group(1) ?? m.group(2)!);
      }
    }
    final env = <String, String>{};
    for (final name in envNames) {
      final value = Platform.environment[name];
      if (value == null || value.isEmpty)
        throw UsageException('environment variable $name is not set');
      env[name] = value;
    }
    if (a.flag('clear-data')) {
      if (device == null || _nonAndroid.contains(device)) {
        throw UsageException(
            '--clear-data requires an explicit Android device');
      }
      if (a.option('flavor') != null && a.option('app-id') == null) {
        throw UsageException('--clear-data with --flavor requires --app-id');
      }
      final id = a.option('app-id') ?? project.androidApplicationId();
      if (id == null ||
          !RegExp(r'^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$')
              .hasMatch(id)) {
        throw UsageException('--clear-data requires a valid Android --app-id');
      }
    }
    final onDesktop = device != null && _desktop.contains(device);
    final missing = project.missingDeps(driver: !onDesktop);
    if (missing.isNotEmpty) {
      stderr.writeln(
          'add these under dev_dependencies in pubspec.yaml, then flutter pub get:\n  ${missing.join('\n  ')}');
      return 66;
    }

    final out = Directory(a.option('out') ?? 'flowcheck_report')
      ..createSync(recursive: true);
    final outAbs = out.absolute.path;
    final flavor = a.option('flavor');
    final chain = a.flag('chain');
    final runId = DateTime.now().microsecondsSinceEpoch.toString();
    final printer = RunPrinter();
    stdout.writeln(printer.banner(paths.length, device ?? 'default device'));
    _raw = File('$outAbs/flutter_output.log').openWrite();
    var code = 0;
    // Each flow gets a separate test process unless --chain is set.
    // Persistent app data is cleared only when explicitly requested.
    final rounds = chain ? 1 : sources.length;
    for (var i = 0; i < rounds; i++) {
      final batch = chain ? sources : [sources[i]];
      if (!chain && a.flag('clear-data'))
        await _freshDevice(project, device, appId: a.option('app-id'));
      Generator.writeTest(project.name, batch,
          entry: a.option('entry') ?? 'lib/main.dart');
      final defines = [
        'FLOWCHECK_OUT=$outAbs',
        'FLOWCHECK_RUN_ID=$runId',
        if (env.isNotEmpty)
          'FLOWCHECK_ENV_B64=${base64Encode(utf8.encode(jsonEncode(env)))}',
        if (!chain) 'FLOWCHECK_FLOW_INDEX=${i + 1}',
        if (!chain) 'FLOWCHECK_FLOW_TOTAL=${sources.length}',
        if (a.flag('update-baseline')) 'FLOWCHECK_UPDATE_BASELINE=true',
        ...a.all('dart-define'),
      ];
      final List<String> cmd;
      if (onDesktop) {
        cmd = [
          'test',
          Generator.testPath,
          '-d',
          device == 'vm' ? 'flutter-tester' : device,
          if (flavor != null) ...['--flavor', flavor],
          for (final d in defines) '--dart-define=$d'
        ];
      } else {
        Generator.writeDriver(outAbs);
        cmd = [
          'drive',
          '--driver=${Generator.driverPath}',
          '--target=${Generator.testPath}',
          if (device != null) ...['-d', device],
          if (flavor != null) ...['--flavor', flavor],
          for (final d in defines) '--dart-define=$d',
        ];
      }
      final c = await _flutter(cmd, '$outAbs/flutter_output.log', printer);
      if (c != 0 && code == 0) code = c;
    }
    await _raw!.flush();
    await _raw!.close();

    final reports = <Map<String, dynamic>>[];
    final canVideo = !a.flag('no-video') && await Video.available();
    for (final d in out.listSync().whereType<Directory>()) {
      final rj = File('${d.path}/report.json');
      if (!rj.existsSync() || rj.lastModifiedSync().isBefore(_started))
        continue;
      final data = jsonDecode(rj.readAsStringSync()) as Map<String, dynamic>;
      if (data['run_id'] != runId) continue;
      reports.add(data);
      if (canVideo) await Video.encode(d, keepFrames: a.flag('keep-frames'));
    }
    if (reports.isEmpty) {
      stderr.writeln(
          'no report came back; the app may have crashed before the first step (see the lines above)');
      return code == 0 ? 1 : code;
    }
    if (reports.length != sources.length) {
      stderr.writeln(
          'only ${reports.length} of ${sources.length} flow reports were received');
      code = code == 0 ? 1 : code;
    }
    reports.sort((a, b) => '${a['flow']}'.compareTo('${b['flow']}'));
    File('${out.path}/index.html').writeAsStringSync(indexPage(reports));
    File('${out.path}/junit.xml').writeAsStringSync(junitFromJson(reports));
    var failed = 0;
    for (final r in reports) {
      failed += (r['failed'] as num).toInt();
    }
    for (final l
        in summaryLines(printer.term, reports, '${out.path}/index.html')) {
      stdout.writeln(l);
    }
    if (a.flag('open')) _open('${out.path}/index.html');
    if (failed == 0 && code != 0) {
      stderr.writeln(
          'every step passed, but flutter exited with $code (full output: $outAbs/flutter_output.log). Its last lines:');
      for (final l in _tail
          .where((l) => l.trim().isNotEmpty)
          .toList()
          .reversed
          .take(15)
          .toList()
          .reversed) {
        stderr.writeln('  $l');
      }
    }
    if (!canVideo && !a.flag('no-video'))
      stdout.writeln('(install ffmpeg to get run.mp4 videos)');
    return failed == 0 && code == 0 ? 0 : 1;
  }

  static const _nonAndroid = {
    'linux',
    'windows',
    'macos',
    'vm',
    'chrome',
    'edge',
    'web-server'
  };

  /// Wipes the app's data on an Android phone/emulator so the next flow starts
  /// logged out and empty. A not-yet-installed app has no data to clear.
  Future<void> _freshDevice(Project project, String? device,
      {String? appId}) async {
    if (device == null || _nonAndroid.contains(device)) return;
    final id = appId ?? project.androidApplicationId();
    if (id == null) throw UsageException('Android application ID not found');
    try {
      final state = await Process.run(Project.adb, ['-s', device, 'get-state'])
          .timeout(const Duration(seconds: 10));
      if (state.exitCode != 0)
        throw StateError('device is not available through adb');
      final pkg = await Process.run(
              Project.adb, ['-s', device, 'shell', 'pm', 'path', id])
          .timeout(const Duration(seconds: 15));
      if (pkg.exitCode != 0 || '${pkg.stdout}'.trim().isEmpty)
        return; // first run before app is installed
      final r = await Process.run(
              Project.adb, ['-s', device, 'shell', 'pm', 'clear', id])
          .timeout(const Duration(seconds: 30));
      if (r.exitCode != 0 || '${r.stdout}'.trim() != 'Success')
        throw StateError('adb clear failed: ${r.stdout} ${r.stderr}');
    } catch (e) {
      throw UsageException('could not clear Android app data on $device: $e');
    }
  }

  /// The last lines flutter printed, shown when it fails with no step failed.
  final List<String> _tail = [];

  /// Everything flutter printed, kept as flutter_output.log next to the report.
  IOSink? _raw;

  final DateTime _started = DateTime.now().subtract(const Duration(seconds: 2));

  List<String> _expandPaths(List<String> inputs) {
    final out = <String>[];
    for (final p in inputs) {
      if (FileSystemEntity.isDirectorySync(p)) {
        final files = Directory(p)
            .listSync()
            .whereType<File>()
            .where((f) =>
                f.path.endsWith('.json') &&
                !f.path.split(Platform.pathSeparator).last.startsWith('_'))
            .map((f) => f.path)
            .toList()
          ..sort();
        out.addAll(files);
      } else {
        out.add(p);
      }
    }
    return out;
  }

  Future<int> _flutter(
      List<String> cmd, String logPath, RunPrinter printer) async {
    final proc = await Process.start(Project.flutter, cmd,
        runInShell: Platform.isWindows);
    void say(String l) {
      stdout.writeln(l);
      printer.markPrinted();
    }

    void line(String l) {
      _raw?.writeln(l);
      _tail.add(l);
      if (_tail.length > 40) _tail.removeAt(0);
      final shown = printer.line(l);
      if (shown != null) say(shown);
    }

    final o = proc.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(line)
        .asFuture<void>();
    final e = proc.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(line)
        .asFuture<void>();
    // A heartbeat while flutter prints nothing (a long first Gradle/Xcode build,
    // a slow install), so a silent screen never reads as a hang.
    final tick = Timer.periodic(const Duration(seconds: 5), (_) {
      final beat = printer.heartbeat(logPath);
      if (beat != null) say(beat);
    });
    final code = await proc.exitCode;
    tick.cancel();
    await Future.wait([o, e]);
    return code;
  }

  void _open(String path) {
    final c =
        Platform.isWindows ? 'start' : (Platform.isMacOS ? 'open' : 'xdg-open');
    Process.run(c, [path], runInShell: true);
  }
}
