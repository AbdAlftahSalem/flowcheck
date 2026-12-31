/// The terminal view of `flowcheck run`.
///
/// `flutter drive` / `flutter test` print a lot while they build, install and
/// connect, then go quiet for minutes. Everything they say is kept in
/// flutter_output.log; this class picks the lines worth showing and draws the
/// run as one clean view, in the style of `transly check`: a header line,
/// short dim phase lines while the app builds, a bold section per flow with
/// one aligned row per step (colored ✓/▲/✗), a summary table, a final
/// counts line and a hint - plus a heartbeat while nothing prints, so a long
/// first build never looks hung.
///
/// Colors and the ✓/▲/✗/─ glyphs are used when the console supports ANSI
/// (Windows Terminal, PowerShell 7, macOS, Linux). On an old Windows console
/// or piped output everything falls back to plain ASCII.
library;

import 'dart:io';
import 'dart:math' as math;

/// Colors and symbols for the current console.
class Term {
  const Term({required this.ansi});

  /// Whether ANSI colors and unicode glyphs are safe to print.
  final bool ansi;

  /// Picks the mode for the console this process writes to.
  ///
  /// Honors the standard `NO_COLOR` (any value, even empty, turns colors
  /// off) and `FORCE_COLOR` (a value other than `0` turns them on, even
  /// when piped). Otherwise colors follow the terminal's own capability.
  factory Term.pick() {
    final env = Platform.environment;
    if (env.containsKey('NO_COLOR')) return const Term(ansi: false);
    final force = env['FORCE_COLOR'];
    if (force != null && force != '0') return const Term(ansi: true);
    return Term(ansi: stdout.hasTerminal && stdout.supportsAnsiEscapes);
  }

  String _c(String code, String s) => ansi ? '\x1B[${code}m$s\x1B[0m' : s;

  String dim(String s) => _c('2', s);
  String bold(String s) => _c('1', s);
  String green(String s) => _c('32', s);
  String red(String s) => _c('31', s);
  String yellow(String s) => _c('33', s);
  String cyan(String s) => _c('36', s);

  /// The brand accent: bold cyan, for headers and titles.
  String accent(String s) => _c('1;36', s);

  /// Bold success/warning/failure, for the summary counts.
  String success(String s) => _c('1;32', s);
  String danger(String s) => _c('1;31', s);
  String warnStrong(String s) => _c('1;33', s);

  String get pass => ansi ? green('✓') : '[ok]';
  String get warn => ansi ? yellow('▲') : '[!]';
  String get fail => ansi ? red('✗') : '[x]';
  String get skip => ansi ? dim('–') : '[-]';

  /// The icon for a step status (`pass`, `warn`, `fail`, `skip`).
  String icon(String status) => switch (status) {
        'pass' => pass,
        'warn' => warn,
        'fail' => fail,
        'skip' => skip,
        _ => status,
      };
}

/// Formats raw flutter output into the tidy run view. Pure apart from the
/// clock: feed lines in, print the non-null results.
class RunPrinter {
  RunPrinter({Term? term, DateTime Function()? clock})
      : term = term ?? Term.pick(),
        _clock = clock ?? DateTime.now {
    _lastPrint = _started = _now;
  }

  final Term term;
  final DateTime Function() _clock;

  /// The phase the run is in, named in heartbeat lines.
  String phase = 'starting';

  DateTime get _now => _clock();
  late DateTime _lastPrint;
  late final DateTime _started;
  int _flowIndex = 0;
  int _flowCount = 0;
  String _flowName = '';
  final Set<String> _seenPhases = {};

  /// How long the run stays silent before a heartbeat prints.
  static const heartbeatAfter = Duration(seconds: 15);

  /// The run's header line, printed once before flutter starts.
  String banner(int flowCount, String device) {
    final what = '$flowCount flow${flowCount == 1 ? '' : 's'} · $device';
    if (!term.ansi) return 'flowcheck · $what';
    return '${term.accent('◆ flowcheck')}  ${term.dim(what)}';
  }

  /// The echo prefix a phone adds to everything the app prints.
  static final _deviceEcho = RegExp('^[A-Z]/flutter \\(\\s*\\d+\\): ');

  /// flutter test's own progress and failure chatter: the run view already
  /// shows a row per step and a section per flow, so these are noise here.
  static final _testProgress = RegExp('^\\d+:\\d+ \\+\\d+');

  /// The dump flutter prints when a test fails. Buffered whole, then dropped
  /// when it is flowcheck's own step-failure expectation (the red step row
  /// already said what failed) and shown when the app itself crashed.
  List<String>? _dump;

  /// What one raw flutter line should show on screen, or null to keep it in
  /// the log only.
  String? line(String raw) {
    final l = raw.replaceFirst(_deviceEcho, '');
    if (_dump != null) return _collectDump(l);
    if (l.contains('EXCEPTION CAUGHT')) {
      _dump = [l];
      return null;
    }
    final t = l.trimLeft();
    if (_testProgress.hasMatch(t)) return null;
    if (t.startsWith('Test failed. See exception logs above.')) return null;
    if (t.startsWith('The test description was: flowcheck:')) return null;
    final flow = _flowHeader(l);
    if (flow != null) return flow;
    final i = l.indexOf('FLOWCHECK ');
    if (i >= 0) return _stepLine(l.substring(i + 10));
    if (l.contains('FLOWCHECK_DONE')) return null;
    final phase = _phaseLine(l);
    if (phase != null) return phase;
    // Build and tool errors stay visible; everything else lives in the log.
    if (l.contains('Error:') || l.contains('error:') || l.contains('FAILURE:')) return l;
    return null;
  }

  String? _collectDump(String l) {
    _dump!.add(l);
    if (!l.startsWith('════')) return null; // the dump's closing rule
    final block = _dump!;
    _dump = null;
    if (block.any((x) => x.contains('open the flowcheck report'))) return null;
    return block.join('\n');
  }

  /// A bold section header for the generated test's `FLOWCHECK_FLOW i/n name`
  /// marker, or null for any other line.
  String? _flowHeader(String raw) {
    const prefix = 'FLOWCHECK_FLOW ';
    if (!raw.startsWith(prefix)) return null;
    final rest = raw.substring(prefix.length);
    final sp = rest.indexOf(' ');
    if (sp < 0) return null;
    final idx = rest.substring(0, sp); // "3/18"
    _flowName = rest.substring(sp + 1);
    final parts = idx.split('/');
    if (parts.length == 2) {
      _flowIndex = int.tryParse(parts[0]) ?? _flowIndex;
      _flowCount = int.tryParse(parts[1]) ?? _flowCount;
    }
    phase = 'running flows';
    if (!term.ansi) return '\nflow $idx · $_flowName';
    return '\n${term.accent('▸ flow $idx · $_flowName')}';
  }

  /// Reformats the engine's step lines. The "step started" marker only says a
  /// step is running - the heartbeat covers that - so it stays in the log.
  /// A finished step gets one aligned row: icon, number, description. The
  /// problems the engine appends after " - " (separated by " | ") each get
  /// their own dim sub-row under the step, so a long list stays readable
  /// instead of one wrapped mega-line.
  String? _stepLine(String content) {
    if (content.startsWith('▶ ')) return null;
    final sp = content.indexOf(' ');
    if (sp < 0) return '  $content';
    final status = _statusOf(content.substring(0, sp));
    final icon = term.icon(status);
    final rest = content.substring(sp + 1);
    final sp2 = rest.indexOf(' ');
    if (sp2 < 0) return '  $icon $rest';
    final num = rest.substring(0, sp2).padLeft(3);
    var desc = rest.substring(sp2 + 1);
    final problems = <String>[];
    final cut = desc.indexOf(' — ');
    if (cut >= 0) {
      problems.addAll(desc.substring(cut + 3).split(' | '));
      desc = desc.substring(0, cut);
    }
    if (status == 'skip') desc = term.dim(desc);
    final paintedNum = term.ansi ? term.dim(num) : num;
    final row = '  $icon $paintedNum  $desc';
    if (problems.isEmpty) return row;
    final indent = ' ' * (term.ansi ? 9 : 12);
    return '$row\n${problems.map((p) => '$indent${term.dim('· $p')}').join('\n')}';
  }

  static String _statusOf(String token) => switch (token) {
        '✅' => 'pass',
        '⚠️' || '⚠' => 'warn',
        '❌' => 'fail',
        '⏭️' || '⏭' => 'skip',
        _ => token,
      };

  /// A dim phase line for a raw flutter output line, or null when the line
  /// says nothing new. Each phase prints once.
  String? _phaseLine(String raw) {
    final l = raw.toLowerCase();
    String? next;
    if (l.contains('running gradle task') || l.contains('running xcode build')) {
      next = 'building the app for the device (a first build can take several minutes)';
    } else if (l.contains('downloading') && (l.contains('gradle') || l.contains('maven') || l.contains('package'))) {
      next = 'downloading the build tools';
    } else if (l.contains('installing') || l.contains('installing and launching')) {
      next = 'installing on the device (watch the phone for an install prompt)';
    } else if (l.contains('syncing files')) {
      next = 'sending the app to the device';
    } else if (l.contains('vm service') || l.contains('connecting to') || l.contains('observatory')) {
      next = 'connecting to the app';
    }
    if (next == null || _seenPhases.contains(next) || _flowIndex > 0) return null;
    _seenPhases.add(next);
    phase = next;
    return term.dim(term.ansi ? '  » $phase' : '  > $phase');
  }

  /// True while the app is still being built/installed (no flow started yet).
  bool get beforeFirstFlow => _flowIndex == 0;

  /// Call whenever anything prints, so the heartbeat stays quiet while there
  /// is real output.
  void markPrinted() => _lastPrint = _now;

  /// A dim heartbeat line when nothing printed for [heartbeatAfter], else null.
  String? heartbeat(String logPath) {
    final t = _now;
    if (t.difference(_lastPrint) < heartbeatAfter) return null;
    _lastPrint = t;
    final where = _flowIndex > 0 ? 'flow $_flowIndex/$_flowCount ($_flowName)' : phase;
    final elapsed = _elapsed(t.difference(_started));
    return term.dim(term.ansi
        ? '  … still $where — $elapsed elapsed (full output: $logPath)'
        : '  ... still $where - $elapsed elapsed (full output: $logPath)');
  }

  static String _elapsed(Duration d) {
    final m = d.inMinutes;
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

/// The summary block after a run: an aligned table (one row per flow), a
/// counts line, and a hint where the full report lives. [reports] are the
/// decoded report.json maps, already sorted by flow name.
List<String> summaryLines(Term term, List<Map<String, dynamic>> reports, String reportPath) {
  int n(Map<String, dynamic> r, String k) => (r[k] as num?)?.toInt() ?? 0;
  final nameW = reports.map((r) => '${r['flow']}'.length).fold(4, math.max);
  String cell(String raw, int width, [String Function(String)? paint]) {
    final padded = raw.padLeft(width);
    return paint == null ? padded : paint(padded);
  }

  String countCell(int v, int width, String Function(String) activePaint) {
    if (v == 0) {
      final dash = term.ansi ? '–' : '-';
      return cell(dash, width, term.ansi ? term.dim : null);
    }
    return cell('$v', width, activePaint);
  }

  final lines = <String>[
    '',
    term.accent('  ${'Flow'.padRight(nameW)}  ${'Steps'.padLeft(5)}  ${'Passed'.padLeft(6)}  ${'Warned'.padLeft(6)}  ${'Failed'.padLeft(6)}  ${'Skipped'.padLeft(7)}'),
  ];
  var failed = 0, warned = 0;
  for (final r in reports) {
    final p = n(r, 'passed'), w = n(r, 'warned'), f = n(r, 'failed'), s = n(r, 'skipped');
    failed += f;
    warned += w;
    final rawName = '${r['flow']}'.padRight(nameW);
    final name = f > 0 ? term.bold(rawName) : rawName;
    final steps = cell('${p + w + f + s}', 5);
    final passedCol = countCell(p, 6, term.green);
    final warnedCol = countCell(w, 6, term.yellow);
    final failedCol = countCell(f, 6, term.red);
    final skippedCol = s == 0 ? cell(term.ansi ? '–' : '-', 7, term.ansi ? term.dim : null) : cell('$s', 7);
    lines.add('  $name  $steps  $passedCol  $warnedCol  $failedCol  $skippedCol');
  }
  final failedTxt = failed > 0 ? term.danger('$failed failed') : term.success('$failed failed');
  final warnedTxt = warned > 0 ? term.warnStrong('$warned warned') : term.dim('$warned warned');
  lines
    ..add('')
    ..add('  ${failed > 0 ? term.fail : term.pass} $failedTxt · ${term.warn} $warnedTxt')
    ..add(term.dim('  ${term.ansi ? '→ ' : ''}open $reportPath for screenshots, videos and timings'));
  return lines;
}
