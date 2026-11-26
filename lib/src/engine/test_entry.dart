import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/cupertino.dart' show CupertinoPageScaffold;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../device/device_sim.dart';
import '../model/flow.dart';
import '../report/flow_report.dart';
import '../report/report_bundle.dart';
import 'flow_runner.dart';
import 'network_watch.dart';

const String _outDir = String.fromEnvironment('FLOWCHECK_OUT');

const int _envFlowIndex = int.fromEnvironment('FLOWCHECK_FLOW_INDEX');
const int _envFlowTotal = int.fromEnvironment('FLOWCHECK_FLOW_TOTAL');

/// Registers one test per flow. The generated integration test calls this.
///
/// [appMain] starts the app (your `main`). It runs once per invocation. The
/// CLI runs every flow in its own invocation (unless `--chain` is given), so
/// each flow starts on a fresh app; on Android it also clears the app's data
/// between flows, so no flow sees another flow's login or drafts.
void flowcheckTests({required FutureOr<void> Function() appMain, required List<String> flows, String? appPackage, Duration startup = const Duration(seconds: 60)}) {
  NetworkWatch.appPackage = appPackage;
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  var started = false;
  final sent = <String, Object>{};

  var flowIndex = 0;
  for (final src in flows) {
    flowIndex++;
    final flow = UiFlow.parse(src);
    final thisFlow = flowIndex;
    testWidgets('flowcheck: ${flow.name}', (tester) async {
      // The CLI turns this marker into a "flow i/n: name" line before the steps
      // print. With per-flow invocations the index and total come from the CLI.
      final idx = _envFlowIndex > 0 ? _envFlowIndex : thisFlow;
      final total = _envFlowTotal > 0 ? _envFlowTotal : flows.length;
      // ignore: avoid_print
      print('FLOWCHECK_FLOW $idx/$total ${flow.name}');
      // flowcheck is mobile-first: on hosts with no phone screen (headless,
      // desktop) every flow runs in a phone-sized window unless it sets its
      // own `window`. Real phones keep their real screen.
      final win = flow.settings.window ?? (!kIsWeb && (Platform.isAndroid || Platform.isIOS) ? null : (390.0, 844.0));
      if (win != null) {
        // A phone-sized window for hosts that have none (headless runs, desktop).
        final dpr = flow.settings.windowDpr ?? tester.view.devicePixelRatio;
        tester.view.devicePixelRatio = dpr;
        tester.view.physicalSize = Size(win.$1 * dpr, win.$2 * dpr);
      }
      DeviceSim? startupDevice;
      if (!started) {
        started = true;
        // Before the app runs, so every HttpClient it creates is watched.
        NetworkWatch.install();
        // The fake phone is ready before main() too, so plugins the app uses while starting
        // (secure storage, path_provider, preferences...) answer what the flow's "device" says.
        startupDevice = DeviceSim(tester, flow.settings.device);
        await startupDevice.install();
        try {
          await appMain();
          final begin = DateTime.now();
          final end = begin.add(startup);
          while (DateTime.now().isBefore(end)) {
            await tester.pump(const Duration(milliseconds: 200));
            // The first screen is up: a Material or Cupertino page, or (apps with their own
            // page widgets) any app widget that has been on screen for a few seconds.
            if (find.byType(Scaffold).evaluate().isNotEmpty || find.byType(CupertinoPageScaffold).evaluate().isNotEmpty) break;
            if (find.byType(WidgetsApp).evaluate().isNotEmpty && DateTime.now().difference(begin) > const Duration(seconds: 3)) break;
          }
        } catch (_) {
          startupDevice.dispose();
          rethrow;
        }
      }
      final runner = FlowRunner(tester, flow, device: startupDevice);
      // A Future the app started and nobody awaited (a plugin call failing after
      // its screen closed) throws outside any step. Inside this zone it becomes a
      // problem on the step that is running, not a failed test with no report.
      final done = Completer<FlowReport>();
      runZonedGuarded(
        () => runner.run().then(done.complete, onError: done.completeError),
        (e, st) {
          if (!runner.errors.takeUncaught(e, st) && !done.isCompleted) done.completeError(e, st);
        },
      );
      final report = await done.future;
      // Toasts and snackbars still animating when the test ends make Flutter fail
      // the test while it tears the app down, even though every step passed.
      await _letAnimationsFinish(tester);
      final files = reportFiles(report, runner.recorder.frames);
      final wrote = await _writeHere(tester, report.slug, files);
      if (!wrote) {
        // On a phone the files go to the computer through the test driver.
        sent[report.slug] = {for (final e in files.entries) e.key: e.value is Uint8List ? base64Encode(e.value as Uint8List) : e.value};
        binding.reportData = {'flowcheck': sent};
      }
      // ignore: avoid_print
      print('FLOWCHECK_DONE ${report.slug} ${report.passed} ${report.warned} ${report.failed} ${report.skipped}');
      expect(report.failed, 0, reason: '${report.failed} step(s) failed — open the flowcheck report');
    }, timeout: const Timeout(Duration(minutes: 30)));
  }
}

/// Writes straight to FLOWCHECK_OUT when this process can (desktop, simulator).
Future<bool> _writeHere(WidgetTester tester, String slug, Map<String, Object> files) async {
  if (_outDir.isEmpty) return false;
  final ok = await tester.runAsync<bool>(() async {
    try {
      final root = Directory('$_outDir/$slug');
      await root.create(recursive: true);
      // A previous run's frames would mix into this video.
      final frames = Directory('${root.path}/frames');
      if (frames.existsSync()) frames.deleteSync(recursive: true);
      for (final e in files.entries) {
        final f = File('${root.path}/${e.key}');
        await f.parent.create(recursive: true);
        final v = e.value;
        if (v is Uint8List) {
          await f.writeAsBytes(v);
        } else {
          await f.writeAsString(v as String);
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  });
  return ok ?? false;
}

/// Pumps until nothing has animated for [quiet] (a snackbar shows, waits, then
/// animates out; the quiet window has to outlast its wait), at most [max].
Future<void> _letAnimationsFinish(WidgetTester tester,
    {Duration quiet = const Duration(seconds: 4), Duration max = const Duration(seconds: 12)}) async {
  final end = DateTime.now().add(max);
  var still = Duration.zero;
  const step = Duration(milliseconds: 250);
  while (still < quiet && DateTime.now().isBefore(end)) {
    await tester.pump(step);
    still = tester.binding.transientCallbackCount == 0 ? still + step : Duration.zero;
  }
}
