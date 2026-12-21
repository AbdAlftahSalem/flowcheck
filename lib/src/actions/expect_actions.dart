import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';

import '../engine/step_context.dart';
import '../model/step_spec.dart';
import 'action.dart';

/// Waits until the target is on screen. {"expect": {"type": "SnackBar"}}
class ExpectAction extends FlowAction {
  const ExpectAction();
  @override
  String get name => 'expect';
  @override
  String describe(StepSpec s) => 'see ${s.target}';
  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    await ctx.locator.waitFor(s.target,
        timeoutMs: ctx.timeoutFor(s), onTick: ctx.recorder.tick);
  }
}

/// Waits until the target is gone. {"expect_gone": {"type": "CircularProgressIndicator"}}
class ExpectGoneAction extends FlowAction {
  const ExpectGoneAction();
  @override
  String get name => 'expect_gone';
  @override
  String describe(StepSpec s) => 'wait until ${s.target} is gone';
  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    final f = ctx.locator.finder(s.target);
    final end = DateTime.now().add(Duration(milliseconds: ctx.timeoutFor(s)));
    while (f.evaluate().isNotEmpty) {
      if (DateTime.now().isAfter(end))
        throw Exception('still on screen: ${s.target}');
      await ctx.tester.pump(const Duration(milliseconds: 100));
      await ctx.recorder.tick();
    }
  }
}

/// {"expect_count": {"type": "Card"}, "count": 4}  or  "min": 1 / "max": 10
class ExpectCountAction extends FlowAction {
  const ExpectCountAction();
  @override
  String get name => 'expect_count';
  @override
  String describe(StepSpec s) {
    final c = s.field<num>('count'),
        lo = s.field<num>('min'),
        hi = s.field<num>('max');
    return 'count ${s.target} ${c != null ? '= $c' : '${lo != null ? '≥ $lo ' : ''}${hi != null ? '≤ $hi' : ''}'}';
  }

  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    final c = s.field<num>('count')?.toInt(),
        lo = s.field<num>('min')?.toInt(),
        hi = s.field<num>('max')?.toInt();
    bool ok(int n) =>
        (c == null || n == c) &&
        (lo == null || n >= lo) &&
        (hi == null || n <= hi);
    final f = ctx.locator.finder(s.target);
    final end = DateTime.now().add(Duration(milliseconds: ctx.timeoutFor(s)));
    while (true) {
      final n = f.evaluate().length;
      if (ok(n)) return;
      if (DateTime.now().isAfter(end))
        throw Exception('found $n of ${s.target}');
      await ctx.tester.pump(const Duration(milliseconds: 150));
    }
  }
}

/// Waits for a text field's controller to contain the expected value.
class ExpectValueAction extends FlowAction {
  const ExpectValueAction();
  @override
  String get name => 'expect_value';
  @override
  String describe(StepSpec s) => 'check value of ${s.target}';

  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    final value = s.field<String>('value');
    if (value == null) throw Exception('expect_value requires a string value');
    final end = DateTime.now().add(Duration(milliseconds: ctx.timeoutFor(s)));
    final field =
        await ctx.locator.waitForField(s.target, timeoutMs: ctx.timeoutFor(s));
    final editable = find.descendant(
        of: field, matching: find.byType(EditableText), matchRoot: true);
    while (true) {
      if (editable.evaluate().isNotEmpty &&
          ctx.tester.widget<EditableText>(editable.first).controller.text ==
              value) return;
      if (!DateTime.now().isBefore(end))
        throw Exception('field value did not match for ${s.target}');
      await ctx.tester.pump(const Duration(milliseconds: 100));
      await ctx.recorder.tick();
    }
  }
}
