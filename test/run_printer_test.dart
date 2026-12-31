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
      expect(RunPrinter(term: ansi).line('FLOWCHECK_FLOW 3/18 livestock'), '\n\x1B[1;36m▸ flow 3/18 · livestock\x1B[0m');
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
      expect(p.line('FLOWCHECK ❌ 12 tap "Save" — element not found'), '  [x]  12  tap "Save"\n            · element not found');
    });

    test('gives each problem its own dim sub-row', () {
      final p = RunPrinter(term: ansi);
      expect(p.line('FLOWCHECK ⚠️ 2 tap "Login" — slow_step: took 5.2s | duplicate_request: GET /x sent 2 times in one step'),
          '  \x1B[33m▲\x1B[0m \x1B[2m  2\x1B[0m  tap "Login"\n         \x1B[2m· slow_step: took 5.2s\x1B[0m\n         \x1B[2m· duplicate_request: GET /x sent 2 times in one step\x1B[0m');
    });

    test('dims a skipped step', () {
      final p = RunPrinter(term: ansi);
      expect(p.line('FLOWCHECK ⏭️ 4 see "Premium"'), '  \x1B[2m–\x1B[0m \x1B[2m  4\x1B[0m  \x1B[2msee "Premium"\x1B[0m');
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

  group('device echo and flutter noise', () {
    test('parses lines behind the phone\'s I/flutter echo', () {
      final p = RunPrinter(term: plain);
      expect(p.line('I/flutter (25569): FLOWCHECK_FLOW 3/18 livestock'), '\nflow 3/18 · livestock');
      expect(p.line('I/flutter (25569): FLOWCHECK ✅ 1 see "Sign in"'), '  [ok]   1  see "Sign in"');
      expect(p.line('I/flutter (25569): FLOWCHECK_DONE login 5 0 0 0'), isNull);
    });

    test('drops flowcheck\'s own test-failure dump (the red row already said it)', () {
      final p = RunPrinter(term: plain);
      expect(p.line('I/flutter (25569): ══╡ EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK ╞═══'), isNull);
      expect(p.line('I/flutter (25569): The following TestFailure was thrown running a test:'), isNull);
      expect(p.line('I/flutter (25569): 1 step(s) failed — open the flowcheck report'), isNull);
      expect(p.line('I/flutter (25569): ════════════════════════'), isNull);
      expect(p.line('I/flutter (25569): 01:38 +1: flowcheck: feed [E]'), isNull);
      expect(p.line('I/flutter (25569):   Test failed. See exception logs above.'), isNull);
      expect(p.line('I/flutter (25569):   The test description was: flowcheck: feed'), isNull);
    });

    test('shows a real app crash dump', () {
      final p = RunPrinter(term: plain);
      p.line('══╡ EXCEPTION CAUGHT BY RENDERING LIBRARY ╞═══');
      p.line('The following StateError was thrown:');
      final out = p.line('════════════════════════════');
      expect(out, contains('StateError'));
    });

    test('keeps build errors visible', () {
      final p = RunPrinter(term: plain);
      expect(p.line('e: file:///x.kt:1:5 Error: unresolved reference'), isNotNull);
    });

    test('a phase prints once ever, and never after the flows started', () {
      final p = RunPrinter(term: plain);
      expect(p.line('Installing build/app/outputs/flutter-apk/app-debug.apk...'), isNotNull);
      expect(p.line('Connecting to VM Service at ws://x'), isNotNull);
      expect(p.line('Installing build/app/outputs/flutter-apk/app-debug.apk...'), isNull);
      p.line('FLOWCHECK_FLOW 1/3 login');
      expect(p.line('Installing build/app/outputs/flutter-apk/app-debug.apk...'), isNull);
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

    test('keeps table columns aligned when ANSI colors are enabled', () {
      final stripAnsi = RegExp(r'\x1B\[[0-9;]*m');
      final lines = summaryLines(ansi, reports, 'flowcheck_report/index.html');
      expect(lines[1].replaceAll(stripAnsi, ''), '  Flow       Steps  Passed  Warned  Failed  Skipped');
      expect(lines[2].replaceAll(stripAnsi, ''), '  livestock      5       5       –       –        –');
      expect(lines[3].replaceAll(stripAnsi, ''), '  dairy          5       2       1       1        1');
    });
  });
}
