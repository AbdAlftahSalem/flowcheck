import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../engine/step_context.dart';
import '../engine/vars.dart';
import '../model/step_spec.dart';
import 'action.dart';

/// {"enter_text": "Email", "value": "a@b.com"}  — the field is found by its label, hint, or Key.
class EnterTextAction extends FlowAction {
  const EnterTextAction();
  @override
  String get name => 'enter_text';
  @override
  String describe(StepSpec s) {
    final v = s.field<String>('value') ?? '';
    return 'type "${Vars.isSecret(v) ? '••••••' : v}" into ${s.target}';
  }

  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    final value = s.field<String>('value') ?? '';
    final field = await ctx.locator.waitForField(s.target,
        timeoutMs: ctx.timeoutFor(s), onTick: ctx.recorder.tick);
    try {
      await ctx.tester.ensureVisible(field);
    } catch (_) {}
    await ctx.tapAt(ctx.tester.getCenter(field));
    await ctx.tester.pump(const Duration(milliseconds: 120));
    await ctx.tester.enterText(field, value);
    await ctx.tester.pump(const Duration(milliseconds: 120));
    if (s.field<bool>('submit') == true)
      await ctx.tester.testTextInput.receiveAction(TextInputAction.done);
  }
}

class ClearTextAction extends FlowAction {
  const ClearTextAction();
  @override
  String get name => 'clear_text';
  @override
  String describe(StepSpec s) => 'clear ${s.target}';
  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    final field =
        await ctx.locator.waitForField(s.target, timeoutMs: ctx.timeoutFor(s));
    await ctx.tester.enterText(field, '');
  }
}

class DismissKeyboardAction extends FlowAction {
  const DismissKeyboardAction();
  @override
  String get name => 'dismiss_keyboard';
  @override
  String describe(StepSpec s) => 'hide the keyboard';
  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    await ctx.tester.testTextInput.receiveAction(TextInputAction.done);
    FocusManager.instance.primaryFocus?.unfocus();
  }
}
