import 'dart:convert';
import 'dart:async';
import 'dart:io';

import '../../report/junit_writer.dart';
import '../flow_files.dart';
import '../generator.dart';
import '../index_page.dart';
import '../progress.dart';
import '../project.dart';
import '../video.dart';
import 'command.dart';

class RunCommand implements CliCommand {
  @override
  String get name => 'run';
  @override
  String get summary => 'run flows on a device and write the report';
  @override
  String get usage => '''usage: dart run flowcheck run <flow.json | folder>... [options]

  -d, --device <id>     emulator-5554, a phone id, linux, windows, macos (default: flutter picks)
  --out <dir>           report folder (default: flowcheck_report)
  --dart-define K=V     passed to the app (repeatable)
  --entry <file>        the file whose main() starts your app (default: lib/main.dart), e.g. lib/main_dev.dart
  --flavor <name>       build flavor, passed to flutter
  --no-video            do not record the run video
  --keep-frames         keep the video's frames next to run.mp4
  --update-baseline     save this run's screenshots as the approved ones
  --open                open the report when done''';

  static const _desktop = {'linux', 'windows', 'macos'};

  @override
  Future<int> run(List<String> raw) async {
    final a = Args(raw,
        flags: {'no-video', 'keep-frames', 'open', 'help', 'update-baseline'},
        options: {'device', 'out', 'dart-define', 'entry', 'flavor'},
        short: {'-d': 'device', '-h': 'help'});
    if (a.flag('help')) {
      stdout.writeln(usage);
      return 0;
    }
    final project = Project.load();
    final paths = _expandPaths(a.positional.isEmpty ? ['flowcheck'] : a.positional);
    if (paths.isEmpty) throw UsageException('no flow files found (looked for *.json in ${a.positional.isEmpty ? 'flowcheck/' : a.positional.join(', ')})');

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
        stderr.writeln('✗ ${e.message}');
        return 65;
      }
    }

    final device = a.option('device');
    final onDesktop = device != null && _desktop.contains(device);
    final missing = project.missingDeps(driver: !onDesktop);
    if (missing.isNotEmpty) {
      stderr.writeln('add these under dev_dependencies in pubspec.yaml, then flutter pub get:\n  ${missing.join('\n  ')}');
      return 66;
    }

    final out = Directory(a.option('out') ?? 'flowcheck_report')..createSync(recursive: true);
    final outAbs = out.absolute.path;
    Generator.writeTest(project.name, sources, entry: a.option('entry') ?? 'lib/main.dart');
    final flavor = a.option('flavor');
    final defines = [
      'FLOWCHECK_OUT=$outAbs',
      if (a.flag('update-baseline')) 'FLOWCHECK_UPDATE_BASELINE=true',
      ...a.all('dart-define'),
    ];
    final List<String> cmd;
    if (onDesktop) {
      cmd = ['test', Generator.testPath, '-d', device, if (flavor != null) ...['--flavor', flavor], for (final d in defines) '--dart-define=$d'];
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
    stdout.writeln('flowcheck · ${paths.length} flow(s) · ${device ?? 'default device'}');
    _raw = File('$outAbs/flutter_output.log').openWrite();
    final code = await _flutter(cmd, '$outAbs/flutter_output.log');
    await _raw!.flush();
    await _raw!.close();

    final reports = <Map<String, dynamic>>[];
    final canVideo = !a.flag('no-video') && await Video.available();
    for (final d in out.listSync().whereType<Directory>()) {
      final rj = File('${d.path}/report.json');
      if (!rj.existsSync() || rj.lastModifiedSync().isBefore(_started)) continue;
      reports.add(jsonDecode(rj.readAsStringSync()) as Map<String, dynamic>);
      if (canVideo) await Video.encode(d, keepFrames: a.flag('keep-frames'));
    }
    if (reports.isEmpty) {
      stderr.writeln('no report came back; the app may have crashed before the first step (see the lines above)');
      return code == 0 ? 1 : code;
    }
    File('${out.path}/index.html').writeAsStringSync(indexPage(reports));
    File('${out.path}/junit.xml').writeAsStringSync(junitFromJson(reports));
    var failed = 0;
    for (final r in reports) {
      failed += r['failed'] as int;
      stdout.writeln('${r['failed'] == 0 ? '✅' : '❌'} ${r['flow']}: ${r['passed']} passed · ${r['warned']} warnings · ${r['failed']} failed · ${r['skipped']} skipped');
    }
    stdout.writeln('report: ${out.path}/index.html');
    if (a.flag('open')) _open('${out.path}/index.html');
    if (failed == 0 && code != 0) {
      stderr.writeln('every step passed, but flutter exited with $code (full output: $outAbs/flutter_output.log). Its last lines:');
      for (final l in _tail.where((l) => l.trim().isNotEmpty).toList().reversed.take(15).toList().reversed) {
        stderr.writeln('  $l');
      }
    }
    if (!canVideo && !a.flag('no-video')) stdout.writeln('(install ffmpeg to get run.mp4 videos)');
    return failed == 0 && code == 0 ? 0 : 1;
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
        final files = Directory(p).listSync().whereType<File>().where((f) => f.path.endsWith('.json') && !f.path.split(Platform.pathSeparator).last.startsWith('_')).map((f) => f.path).toList()..sort();
        out.addAll(files);
      } else {
        out.add(p);
      }
    }
    return out;
  }

  Future<int> _flutter(List<String> cmd, String logPath) async {
    final proc = await Process.start(Project.flutter, cmd, runInShell: Platform.isWindows);
    var inError = false;
    final progress = RunProgress();
    void say(String l) {
      stdout.writeln(l);
      progress.markPrinted();
    }
    void line(String l) {
      _raw?.writeln(l);
      _tail.add(l);
      if (_tail.length > 40) _tail.removeAt(0);
      final flowStart = progress.flowLine(l);
      if (flowStart != null) {
        say(flowStart);
        return;
      }
      final i = l.indexOf('FLOWCHECK ');
      if (i >= 0) {
        say(l.substring(i + 10));
        return;
      }
      if (l.contains('FLOWCHECK_DONE')) return;
      final phase = progress.phaseLine(l);
      if (phase != null) say(phase);
      if (l.contains('EXCEPTION CAUGHT')) inError = true;
      if (inError || l.contains('Error:') || l.contains('error:')) say(l);
      if (inError && l.startsWith('════') && !l.contains('EXCEPTION')) inError = false;
    }

    final o = proc.stdout.transform(utf8.decoder).transform(const LineSplitter()).listen(line).asFuture<void>();
    final e = proc.stderr.transform(utf8.decoder).transform(const LineSplitter()).listen(line).asFuture<void>();
    // A heartbeat while flutter prints nothing (a long first Gradle/Xcode build,
    // a slow install), so a silent screen never reads as a hang.
    final tick = Timer.periodic(const Duration(seconds: 5), (_) {
      final beat = progress.heartbeat(logPath);
      if (beat != null) say(beat);
    });
    final code = await proc.exitCode;
    tick.cancel();
    await Future.wait([o, e]);
    return code;
  }

  void _open(String path) {
    final c = Platform.isWindows ? 'start' : (Platform.isMacOS ? 'open' : 'xdg-open');
    Process.run(c, [path], runInShell: true);
  }
}
