import '../engine/loaders.dart';
import '../engine/step_context.dart';
import '../model/step_spec.dart';
import 'action.dart';

/// {"wait": 1500}
class WaitAction extends FlowAction {
  const WaitAction();
  @override
  String get name => 'wait';
  int _ms(StepSpec s) =>
      s.arg is num ? (s.arg as num).toInt() : (s.timeoutMs ?? 1000);
  @override
  String describe(StepSpec s) => 'wait ${_ms(s)} ms';
  @override
  Future<void> run(StepContext ctx, StepSpec s) => ctx.settle(_ms(s));
}

/// Waits until the screen has no loader (CircularProgressIndicator / LinearProgressIndicator).
/// {"wait_until": "idle"}
class WaitUntilAction extends FlowAction {
  const WaitUntilAction();
  @override
  String get name => 'wait_until';
  @override
  String describe(StepSpec s) => s.arg == 'network'
      ? 'wait until API requests finish'
      : 'wait until the screen stops loading';
  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    if (s.arg == 'network' || s.arg == 'data') {
      await ctx.waitForData(timeoutMs: ctx.timeoutFor(s), failOnTimeout: true);
      return;
    }
    final end = DateTime.now().add(Duration(milliseconds: ctx.timeoutFor(s)));
    // A loader that is part of the design (e.g. a progress bar) can be excluded with "ignore_types".
    final ignore = (s.field<List>('ignore_types') ?? const [])
        .map((e) => e.toString())
        .toSet();
    bool loading() => hasVisibleLoader(ctx.tester,
        extraTypes: ctx.settings.loaderTypes, ignore: ignore);
    while (loading()) {
      if (DateTime.now().isAfter(end))
        throw Exception('still loading after ${ctx.timeoutFor(s) ~/ 1000}s');
      await ctx.tester.pump(const Duration(milliseconds: 150));
      await ctx.recorder.tick();
    }
  }
}

/// {"set": {"name": "Ahmad", "farm": "Farm 1"}} — later steps use ${name}.
class SetAction extends FlowAction {
  const SetAction();
  @override
  String get name => 'set';
  @override
  String describe(StepSpec s) => 'set ${(s.arg as Map).keys.join(', ')}';
  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    for (final e in (s.arg as Map).entries) {
      ctx.vars.set(e.key.toString(), e.value.toString());
    }
  }
}

/// {"repeat": 3, "steps": [...]} — ${i} is 0, 1, 2 inside.
class RepeatAction extends FlowAction {
  const RepeatAction();
  @override
  String get name => 'repeat';
  @override
  String describe(StepSpec s) => 'repeat ${s.arg}×';
  @override
  bool get managesScreen => true;
  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    final n = (s.arg as num).toInt();
    if (n < 0) throw Exception('repeat count must be non-negative');
    final previous = ctx.vars.get('i');
    try {
      for (var i = 0; i < n; i++) {
        ctx.vars.set('i', '$i');
        final ok = await ctx.runChildren(s.children);
        if (!ok) throw Exception('round ${i + 1} of $n failed');
      }
    } finally {
      ctx.vars.restore('i', previous);
    }
  }
}

/// {"if": {"text": "Allow"}, "then": [...], "else": [...]} — runs "then" when the target is on screen.
class IfAction extends FlowAction {
  const IfAction();
  @override
  String get name => 'if';
  @override
  String describe(StepSpec s) => 'if ${s.target} is on screen';
  @override
  bool get managesScreen => true;
  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    final wait = s.timeoutMs ?? 1500;
    var seen = false;
    try {
      await ctx.locator.waitFor(s.target, timeoutMs: wait);
      seen = true;
    } catch (_) {}
    final ok = await ctx.runChildren(seen ? s.children : s.elseChildren);
    if (!ok) throw Exception('a step inside failed');
  }
}

/// {"log": "logged in as ${email}"} — a line in the report.
class LogAction extends FlowAction {
  const LogAction();
  @override
  String get name => 'log';
  @override
  String describe(StepSpec s) => s.arg.toString();
  @override
  Future<void> run(StepContext ctx, StepSpec s) async {}
}
