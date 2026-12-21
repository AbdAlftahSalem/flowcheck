import 'dart:io' show Directory, Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_test/flutter_test.dart';

import '../actions/registry.dart';
import 'loaders.dart';
import '../capture/frame_recorder.dart';
import '../capture/baseline.dart';
import '../capture/tap_overlay.dart';
import '../checks/error_collector.dart';
import '../checks/problem.dart';
import '../checks/screen_scanner.dart';
import '../model/flow.dart';
import '../model/step_spec.dart';
import '../report/flow_report.dart';
import '../report/step_result.dart';
import 'locator.dart';
import 'network_watch.dart';
import '../device/device_sim.dart';
import 'step_context.dart';
import 'vars.dart';

/// Runs one [UiFlow] on the app that is already on screen and returns its report.
class FlowRunner implements StepContext {
  FlowRunner(this.tester, this.flow, {DeviceSim? device})
      : locator = Locator(tester),
        vars = Vars(flow.vars),
        recorder = FrameRecorder(tester,
            enabled: flow.settings.video, drawTap: !flow.settings.showTaps),
        taps = TapOverlay(tester, enabled: flow.settings.showTaps),
        device = device ??
            DeviceSim(tester, flow.settings.device,
                real: flow.settings.realDevice),
        report = FlowReport(flow.name, description: flow.description);

  @override
  final WidgetTester tester;
  final UiFlow flow;
  @override
  final Locator locator;
  @override
  final Vars vars;
  @override
  final FrameRecorder recorder;
  @override
  final FlowReport report;

  /// The live ring on the device screen.
  final TapOverlay taps;

  @override
  final DeviceSim device;
  @override
  final ErrorCollector errors = ErrorCollector();
  @override
  late final ScreenScanner scanner =
      ScreenScanner(disabled: flow.settings.disabledChecks);

  @override
  FlowSettings get settings => flow.settings;

  // Numbering of nested steps: "9" has children "9.1", "9.2"...
  final Map<String, int> _children = {};
  late StepResult _current;

  // Screen warnings already reported once (the same small button on five steps is one finding).
  final Set<String> _seenWarnings = {};
  int _top = 0;

  @override
  StepResult get current => _current;

  @override
  int timeoutFor(StepSpec s) => s.timeoutMs ?? settings.timeoutMs;

  @override
  Future<void> settle([int? ms]) async {
    final end =
        DateTime.now().add(Duration(milliseconds: ms ?? settings.settleMs));
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 50));
      await recorder.tick();
    }
  }

  @override
  Future<void> tapAt(Offset p) async {
    recorder.markTap(p);
    taps.show(p);
    await recorder.tick(force: true);
    await tester.tapAt(p);
    await tester.pump(const Duration(milliseconds: 80));
    await recorder.tick(force: true);
  }

  /// Waits until the app has no request in flight and no loader on screen, so the
  /// next step sees the page with its data. Gives up quietly after [timeoutMs]
  /// (the next step's own wait still applies) and notes it on the step.
  @override
  Future<void> waitForData(
      {int timeoutMs = 15000, bool failOnTimeout = false}) async {
    final net = NetworkWatch.current;
    final end = DateTime.now().add(Duration(milliseconds: timeoutMs));
    final t0 = DateTime.now();
    var waited = false;
    while (true) {
      final busyNet = net != null && !net.isIdle();
      final busyUi =
          hasVisibleLoader(tester, extraTypes: flow.settings.loaderTypes);
      if (!busyNet && !busyUi) break;
      waited = true;
      if (DateTime.now().isAfter(end)) {
        if (failOnTimeout)
          throw Exception('data still loading after ${timeoutMs}ms');
        _current.problems.add(Problem(
            'slow_data',
            'data still loading after ${timeoutMs ~/ 1000}s'
                '${busyNet ? ' (${net.inFlight} request(s) open)' : ''}${busyUi ? ' (a loader is on screen)' : ''}'));
        return;
      }
      await tester.pump(const Duration(milliseconds: 100));
      await recorder.tick();
    }
    // One more frame for the list to build from the answer.
    if (waited) {
      await settle(250);
      _current.waitedForDataMs += DateTime.now().difference(t0).inMilliseconds;
    }
  }

  /// Moves the requests seen since the last call onto [r], and flags API errors
  /// and the same GET sent twice. Explore calls it after each button, so two
  /// screens opened one after the other are not counted as one duplicate.
  @override
  void collectNetwork(StepResult r) {
    for (final c in NetworkWatch.current?.takeLog() ?? const <NetCall>[]) {
      r.network.add(c.toJson());
      if (c.failed && !c.offline) {
        r.problems
            .add(Problem('network_error', '${c.method} ${c.url.path} failed'));
      }
      final st = c.status;
      if (st != null && st >= 400) {
        r.problems.add(
            Problem('api_error', '${c.method} ${c.url.path} answered $st'));
      }
    }
    // The same GET sent 3+ times in one step is usually a widget re-fetching on rebuild.
    final gets = <String, int>{};
    final from = <String, Set<String>>{};
    for (final n in r.network) {
      if (n['method'] != 'GET') continue;
      // Same path AND same query: a paged or filtered list is a different request.
      final key = '${n['path']}${n['query'] ?? ''}';
      gets.update(key, (v) => v + 1, ifAbsent: () => 1);
      if (n['from'] != null) (from[key] ??= {}).add('${n['from']}');
    }
    gets.forEach((key, n) {
      if (n < settings.duplicateRequestMin) return;
      final callers = from[key];
      r.problems.add(Problem('duplicate_request',
          'GET $key sent $n times in one step${callers == null || callers.isEmpty ? '' : ' (from ${callers.join(', ')})'}'));
    });
  }

  @override
  void markTouch(Offset p) {
    recorder.markTap(p);
    taps.show(p);
  }

  @override
  List<Problem> scanNow() => scanner.scan(tester.binding.renderViews.first);

  @override
  StepResult openSub(String description, String action) {
    final parent = _current.path;
    final n = _children[parent] = (_children[parent] ?? 0) + 1;
    final r = StepResult(
        path: '$parent.$n',
        description: description,
        action: action,
        depth: parent.split('.').length);
    report.steps.add(r);
    return r;
  }

  Future<FlowReport> run() async {
    errors.install();
    final view = tester.view;
    report.device['size'] =
        '${(view.physicalSize.width / view.devicePixelRatio).round()}×${(view.physicalSize.height / view.devicePixelRatio).round()}';
    report.device['dpr'] = view.devicePixelRatio.toStringAsFixed(2);
    report.device['platform'] = kIsWeb ? 'web' : Platform.operatingSystem;
    try {
      await device.install();
      errors.onMissingPlugin = device.stubChannel;
      NetworkWatch.current?.condition = const NetCondition();
      errors.countMissingPlugins =
          flow.settings.realDevice || flow.settings.missingPluginIsWarning;
      for (final s in flow.steps) {
        _top++;
        final ok = await _runStep(s, '$_top', 0);
        if (!ok) {
          _skipRest(flow.steps.skip(_top).toList(), _top);
          break;
        }
      }
    } finally {
      NetworkWatch.current?.condition = const NetCondition();
      device.dispose();
      taps.dispose();
      errors.uninstall();
      report.finished = DateTime.now();
    }
    return report;
  }

  void _skipRest(List<StepSpec> rest, int after) {
    var n = after;
    for (final s in rest) {
      n++;
      report.steps.add(
          StepResult(path: '$n', description: _describe(s), action: s.action)
            ..status = 'skip');
    }
  }

  String _describe(StepSpec s) {
    if (s.note != null) return s.note!;
    try {
      return ActionRegistry.of(s.action).describe(s);
    } catch (_) {
      return s.action;
    }
  }

  @override
  Future<bool> runChildren(List<StepSpec> steps) async {
    final parent = _current;
    var allOk = true;
    try {
      for (final st in steps) {
        final n = _children[parent.path] = (_children[parent.path] ?? 0) + 1;
        final ok = await _runStep(
            st, '${parent.path}.$n', parent.path.split('.').length);
        if (!ok) {
          allOk = false;
          break;
        }
      }
    } finally {
      _current = parent;
    }
    return allOk;
  }

  Future<bool> _runStep(StepSpec spec, String path, int depth) async {
    final action = ActionRegistry.of(spec.action);
    final r = StepResult(
        path: path,
        description: _describe(spec),
        action: spec.action,
        depth: depth);
    report.steps.add(r);
    _current = r;
    recorder.step = report.steps.length - 1;
    final sw = Stopwatch()..start();
    if (depth == 0) NetworkWatch.current?.stepStarted = DateTime.now();
    // ignore: avoid_print
    print('FLOWCHECK ▶ $path ${r.description}');
    try {
      // Nested steps are resolved when they run. Resolving them here would
      // evaluate loop variables and values set by earlier child steps too soon.
      final raw = <String, dynamic>{
        for (final e in spec.raw.entries)
          e.key: const {'steps', 'then', 'else'}.contains(e.key)
              ? e.value
              : vars.resolveDeep(e.value),
      };
      final resolved = spec.copyWith(arg: vars.resolveDeep(spec.arg), raw: raw);
      await action.run(this, resolved);
      if (!action.managesScreen) {
        await settle();
        if (settings.waitForData)
          await waitForData(timeoutMs: settings.dataTimeoutMs);
      }
    } catch (e) {
      r.status = spec.optional ? 'skip' : 'fail';
      r.error = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _current = r;
    }
    r.problems.addAll(errors.drain());
    if (!action.managesScreen && settings.checkEveryStep) {
      for (final p in scanNow()) {
        if (r.problems.any((q) => q.kind == p.kind && q.message == p.message))
          continue;
        if (!settings.failOn.contains(p.kind) &&
            !_seenWarnings.add('${p.kind}|${p.message}|${p.where}')) continue;
        r.problems.add(p);
      }
    }
    sw.stop();
    r.ms = sw.elapsedMilliseconds;
    r.device.addAll(device.takeLog());
    for (final n in errors.drainNotes()) {
      if (!r.device.contains(n)) r.device.add(n);
    }
    // Requests made during this step (nested steps take their own first).
    collectNetwork(r);
    if (r.ms > settings.slowStepMs &&
        spec.action != 'wait' &&
        !action.managesScreen) {
      r.problems.add(
          Problem('slow_step', 'took ${(r.ms / 1000).toStringAsFixed(1)}s'));
    }
    r.screenshot ??= await recorder.capture();
    await _compareWithBaseline(r);
    dedupe(r);
    for (final p in r.problems) {
      p.fails = settings.failOn.contains(p.kind);
    }
    r.settle();
    final icon =
        {'pass': '✅', 'warn': '⚠️', 'fail': '❌', 'skip': '⏭️'}[r.status];
    // ignore: avoid_print
    print(
        'FLOWCHECK $icon $path ${r.description}${r.error != null ? ' — ${r.error}' : ''}'
        '${r.problems.isEmpty ? '' : ' — ${r.problems.map((p) => '${p.kind}: ${p.message}${p.variant != null ? ' @${p.variant}' : ''}').join(' | ')}'}');
    return r.status != 'fail';
  }

  Baseline? _baseline;

  /// Compares the step's picture with the approved one (see [Baseline]).
  Future<void> _compareWithBaseline(StepResult r) async {
    final dir = settings.baseline;
    final png = r.screenshot;
    if (dir == null || png == null || r.depth > 0 || kIsWeb) return;
    if (!Directory.current.existsSync() || Platform.isAndroid || Platform.isIOS)
      return;
    _baseline ??= Baseline('$dir/${flow.name}',
        update: settings.updateBaseline ||
            const bool.fromEnvironment('FLOWCHECK_UPDATE_BASELINE'),
        threshold: settings.visualThreshold);
    final b = _baseline!;
    final res = await b.compare(Baseline.keyFor(r.path, r.description), png);
    if (res == null) {
      r.device.add(b.update
          ? 'baseline picture updated'
          : 'baseline picture saved (first run)');
      return;
    }
    r.visualChange = res.percentChanged;
    if (res.diffPng != null) r.variants['changes vs baseline'] = res.diffPng!;
    if (res.sizeChanged != null) {
      r.problems.add(Problem('visual_change',
          'screen size changed from the baseline (${res.sizeChanged})'));
    } else if (res.percentChanged > b.threshold) {
      r.problems.add(Problem('visual_change',
          '${res.percentChanged}% of the screen changed since the baseline'));
    }
  }

  /// The same error thrown several times in one step is reported once, with a count.
  static void dedupe(StepResult r) {
    final byKey = <String, (Problem, int)>{};
    for (final p in r.problems) {
      final k = '${p.kind}|${p.message}|${p.variant}';
      final prev = byKey[k];
      byKey[k] = (prev?.$1 ?? p, (prev?.$2 ?? 0) + 1);
    }
    r.problems
      ..clear()
      ..addAll(byKey.values.map((e) => e.$2 > 1
          ? Problem(e.$1.kind, '${e.$1.message} (×${e.$2})',
              widget: e.$1.widget, where: e.$1.where, variant: e.$1.variant)
          : e.$1));
  }
}
