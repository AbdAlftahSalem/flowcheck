import 'package:flutter_test/flutter_test.dart';
import 'package:flowcheck/src/cli/progress.dart';

void main() {
  group('phaseLine', () {
    test('maps the Gradle build line to a building phase', () {
      final p = RunProgress();
      expect(p.phaseLine("Running Gradle task 'assembleDebug'..."), contains('building the app'));
    });

    test('maps install and connect lines', () {
      final p = RunProgress();
      expect(p.phaseLine('Installing build/app/outputs/flutter-apk/app-debug.apk...'), contains('installing'));
      expect(p.phaseLine('Connecting to VM Service at ws://127.0.0.1:1234'), contains('connecting'));
    });

    test('each phase prints once', () {
      final p = RunProgress();
      expect(p.phaseLine("Running Gradle task 'assembleDebug'..."), isNotNull);
      expect(p.phaseLine("Running Gradle task 'assembleDebug'..."), isNull);
    });

    test('unrelated lines say nothing', () {
      final p = RunProgress();
      expect(p.phaseLine('I/flutter (1234): some app log'), isNull);
      expect(p.phaseLine(''), isNull);
    });

    test('xcode build line counts as building (iPhone simulator)', () {
      final p = RunProgress();
      expect(p.phaseLine('Running Xcode build...'), contains('building the app'));
    });
  });

  group('flowLine', () {
    test('parses the flow marker into flow i/n: name', () {
      final p = RunProgress();
      expect(p.flowLine('FLOWCHECK_FLOW 3/18 livestock'), '━━ flow 3/18: livestock');
    });

    test('ignores other lines', () {
      final p = RunProgress();
      expect(p.flowLine('FLOWCHECK ▶ 1 tap "Sign in"'), isNull);
      expect(p.flowLine('plain flutter line'), isNull);
    });

    test('remembers the current flow for the heartbeat', () {
      final p = RunProgress();
      p.flowLine('FLOWCHECK_FLOW 2/5 login');
      final beat = p.heartbeat('x.log', now: DateTime.now().add(const Duration(seconds: 20)));
      expect(beat, contains('flow 2/5 (login)'));
    });
  });

  group('heartbeat', () {
    test('stays quiet while output is fresh', () {
      final p = RunProgress();
      expect(p.heartbeat('x.log'), isNull);
    });

    test('prints the phase and elapsed time after a silent gap', () {
      final p = RunProgress();
      p.phaseLine("Running Gradle task 'assembleDebug'...");
      final beat = p.heartbeat('flowcheck_report/flutter_output.log', now: DateTime.now().add(const Duration(seconds: 95)));
      expect(beat, contains('building the app'));
      expect(beat, contains('1:35'));
      expect(beat, contains('flutter_output.log'));
    });

    test('a fresh print resets the silent gap', () {
      final p = RunProgress();
      p.markPrinted();
      expect(p.heartbeat('x.log', now: DateTime.now().add(const Duration(seconds: 10))), isNull);
    });
  });
}
