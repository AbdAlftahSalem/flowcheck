import 'package:flutter_test/flutter_test.dart';

import '../engine/step_context.dart';
import '../model/step_spec.dart';
import 'action.dart';
import 'scroll_actions.dart';

class TapAction extends FlowAction {
  const TapAction();
  @override
  String get name => 'tap';
  @override
  String describe(StepSpec s) => s.field<num>('x') != null
      ? 'tap at (${s.field<num>('x')}, ${s.field<num>('y')})'
      : 'tap ${s.target}';
  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    final x = s.field<num>('x'), y = s.field<num>('y');
    if (x != null && y != null)
      return ctx.tapAt(Offset(x.toDouble(), y.toDouble()));
    Finder f;
    try {
      f = await ctx.locator.waitFor(s.target,
          timeoutMs: ctx.timeoutFor(s),
          preferButtons: true,
          onTick: ctx.recorder.tick);
    } catch (notOnScreen) {
      // A user scrolls to reach what they tap: look deeper in the page
      // before giving up. Screens with nothing scrollable keep the
      // original "not found" error.
      try {
        await const ScrollUntilAction().run(ctx, s);
      } catch (_) {
        throw notOnScreen;
      }
      f = await ctx.locator.waitFor(s.target,
          timeoutMs: 2000, preferButtons: true, onTick: ctx.recorder.tick);
    }
    await ctx.tapAt(ctx.tester.getCenter(f));
  }
}

class DoubleTapAction extends FlowAction {
  const DoubleTapAction();
  @override
  String get name => 'double_tap';
  @override
  String describe(StepSpec s) => 'double tap ${s.target}';
  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    final f = await ctx.locator
        .waitFor(s.target, timeoutMs: ctx.timeoutFor(s), preferButtons: true);
    final p = ctx.tester.getCenter(f);
    // Keep both gestures within the framework's double-tap interval.
    ctx.markTouch(p);
    await ctx.tester.tapAt(p);
    await ctx.tester.pump(const Duration(milliseconds: 60));
    await ctx.tester.tapAt(p);
  }
}

class LongPressAction extends FlowAction {
  const LongPressAction();
  @override
  String get name => 'long_press';
  @override
  String describe(StepSpec s) => 'long press ${s.target}';
  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    final f = await ctx.locator
        .waitFor(s.target, timeoutMs: ctx.timeoutFor(s), preferButtons: true);
    ctx.markTouch(ctx.tester.getCenter(f));
    await ctx.tester.longPress(f, warnIfMissed: false);
  }
}

/// {"swipe": "left"} on the screen, or {"swipe": {"text": "card"}, "direction": "left"} on a widget.
class SwipeAction extends FlowAction {
  const SwipeAction();
  @override
  String get name => 'swipe';
  static const _dirs = {
    'left': Offset(-1, 0),
    'right': Offset(1, 0),
    'up': Offset(0, -1),
    'down': Offset(0, 1)
  };
  String _dir(StepSpec s) => s.arg is String && _dirs.containsKey(s.arg)
      ? s.arg as String
      : (s.field<String>('direction') ?? 'left');
  @override
  String describe(StepSpec s) =>
      'swipe ${_dir(s)}${s.arg is Map ? ' on ${s.target}' : ''}';
  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    final d = _dirs[_dir(s)];
    if (d == null)
      throw Exception('swipe direction is left, right, up or down');
    final distance = (s.field<num>('distance') ?? 300).toDouble();
    final Offset from;
    if (s.arg is Map) {
      from = ctx.tester.getCenter(
          await ctx.locator.waitFor(s.target, timeoutMs: ctx.timeoutFor(s)));
    } else {
      final size =
          ctx.tester.view.physicalSize / ctx.tester.view.devicePixelRatio;
      from = size.center(Offset.zero);
    }
    ctx.markTouch(from);
    await ctx.tester.flingFrom(from, d * distance, 1200);
  }
}

/// {"drag": {"text": "item"}, "by": [0, -200]}
class DragAction extends FlowAction {
  const DragAction();
  @override
  String get name => 'drag';
  @override
  String describe(StepSpec s) => 'drag ${s.target} by ${s.field<List>('by')}';
  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    final by = s.field<List>('by');
    if (by == null || by.length != 2)
      throw Exception('drag needs "by": [dx, dy]');
    final f = await ctx.locator.waitFor(s.target, timeoutMs: ctx.timeoutFor(s));
    ctx.markTouch(ctx.tester.getCenter(f));
    await ctx.tester.drag(
        f, Offset((by[0] as num).toDouble(), (by[1] as num).toDouble()),
        warnIfMissed: false);
  }
}
