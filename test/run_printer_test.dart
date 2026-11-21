import 'package:flutter_test/flutter_test.dart';
import 'package:flowcheck/src/cli/run_printer.dart';

void main() {
  const ansi = Term(ansi: true);
  const plain = Term(ansi: false);

  group('banner', () {
    test('names the flow count and the device', () {
      final p = RunPrinter(term: plain);
      expect(p.banner(18, 'b33145a'), 'flowcheck · 18 flows · b33145a');
      expect(p.banner(1, 'emulator-5554'), 'flowcheck · 1 flow · emulator-5554');
    });
  });

  group('phases', () {
    test('maps the Gradle build line to a dim building line', () {
      final p = RunPrinter(term: plain);
      expect(p.line("Running Gradle task 'assembleDebug'..."), '  > building the app for the device (a first build can take several minutes)');
    });

    test('each phase prints once', () {
      final p = RunPrinter(term: plain);
      expect(p.line("Running Gradle task 'assembleDebug'..."), isNotNull);
      expect(p.line("Running Gradle task 'assembleDebug'..."), isNull);
    });

    test('unrelated lines stay in the log', () {
      final p = RunPrinter(term: plain);
      expect(p.line('I/flutter (1234): some app log'), isNull);
      expect(p.line(''), isNull);
    });
  });

  group('flow headers', () {
    test('parses the marker into a bold section header', () {
      expect(RunPrinter(term: plain).line('FLOWCHECK_FLOW 3/18 livestock'), '\nflow 3/18 · livestock');
      expect(RunPrinter(term: ansi).line('FLOWCHECK_FLOW 3/18 livestock'), '\n\x1B[1mflow 3/18 · livestock\x1B[0m');
    });

    test('remembers the current flow for the heartbeat', () {
      var now = DateTime(2026, 1, 1, 12);
      final p = RunPrinter(term: plain, clock: () => now);
      p.line('FLOWCHECK_FLOW 2/5 login');
      now = now.add(const Duration(seconds: 20));
      expect(p.heartbeat('x.log'), contains('flow 2/5 (login)'));
    });
  });

  group('step rows', () {
    test('aligns icon, number and description', () {
      final p = RunPrinter(term: plain);
      expect(p.line('FLOWCHECK ✅ 3 see "Sign in"'), '  [ok]   3  see "Sign in"');
      expect(p.line('FLOWCHECK ❌ 12 tap "Save" — element not found'), '  [x]  12  tap "Save" — element not found');
    });

    test('dims problems after the description', () {
      final p = RunPrinter(term: ansi);
      expect(p.line('FLOWCHECK ⚠️ 2 tap "Login" — slow_step: took 5.2s'), '  \x1B[33m▲\x1B[0m   2  tap "Login"\x1B[2m — slow_step: took 5.2s\x1B[0m');
    });

    test('dims a skipped step', () {
      final p = RunPrinter(term: ansi);
      expect(p.line('FLOWCHECK ⏭️ 4 see "Premium"'), '  \x1B[2m–\x1B[0m   4  \x1B[2msee "Premium"\x1B[0m');
    });

    test('drops the step-started marker (the heartbeat covers running steps)', () {
      final p = RunPrinter(term: plain);
      expect(p.line('FLOWCHECK ▶ 3 see "Sign in"'), isNull);
    });

    test('keeps FLOWCHECK_DONE out of the terminal', () {
      final p = RunPrinter(term: plain);
      expect(p.line('FLOWCHECK_DONE login 5 0 0 0'), isNull);
    });
  });

  group('heartbeat', () {
    test('stays quiet while output is fresh', () {
      final p = RunPrinter(term: plain);
      expect(p.heartbeat('x.log'), isNull);
    });

    test('names the phase and elapsed time after a silent gap', () {
      var now = DateTime(2026, 1, 1, 12);
      final p = RunPrinter(term: plain, clock: () => now);
      p.line("Running Gradle task 'assembleDebug'...");
      now = now.add(const Duration(seconds: 95));
      expect(p.heartbeat('flowcheck_report/flutter_output.log'),
          '  ... still building the app for the device (a first build can take several minutes) - 1:35 elapsed (full output: flowcheck_report/flutter_output.log)');
    });

    test('a fresh print resets the silent gap', () {
      var now = DateTime(2026, 1, 1, 12);
      final p = RunPrinter(term: plain, clock: () => now);
      p.markPrinted();
      now = now.add(const Duration(seconds: 10));
      expect(p.heartbeat('x.log'), isNull);
    });
  });

  group('summary', () {
    final reports = [
      {'flow': 'livestock', 'passed': 5, 'warned': 0, 'failed': 0, 'skipped': 0},
      {'flow': 'dairy', 'passed': 2, 'warned': 1, 'failed': 1, 'skipped': 1},
    ];

    test('aligns the table columns', () {
      final lines = summaryLines(plain, reports, 'flowcheck_report/index.html');
      expect(lines[1], '  Flow       Steps  Passed  Warned  Failed  Skipped');
      expect(lines[2], '  livestock      5       5       -       -        -');
      expect(lines[3], '  dairy          5       2       1       1        1');
    });

    test('ends with counts and a hint', () {
      final lines = summaryLines(plain, reports, 'flowcheck_report/index.html');
      expect(lines[5], '  [x] 1 failed · [!] 1 warned');
      expect(lines[6], '  open flowcheck_report/index.html for screenshots, videos and timings');
    });

    test('all green when nothing failed', () {
      final lines = summaryLines(plain, [reports[0]], 'x/index.html');
      expect(lines[4], '  [ok] 0 failed · [!] 0 warned');
    });
  });
}
