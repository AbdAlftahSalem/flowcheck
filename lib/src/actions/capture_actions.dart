import 'dart:ui';

import '../checks/problem.dart';
import '../engine/step_context.dart';
import '../model/flow.dart';
import '../model/step_spec.dart';
import 'action.dart';

/// Checks the screen now, optionally at other sizes and text scales:
///   {"check": "screen"}
///   {"check": "screen", "sizes": [[360, 640], [430, 932]], "text_scales": [1.3]}
class CheckAction extends FlowAction {
  const CheckAction();
  @override
  String get name => 'check';
  @override
  bool get managesScreen => true;
  @override
  String describe(StepSpec s) {
    final m = _matrix(s, null);
    final extra = [
      if (m.sizes.isNotEmpty) '${m.sizes.length} sizes',
      if (m.textScales.isNotEmpty) 'text ×${m.textScales.join('/')}',
    ];
    return 'check the screen${extra.isEmpty ? '' : ' (${extra.join(', ')})'}';
  }

  CheckMatrix _matrix(StepSpec s, CheckMatrix? fallback) {
    final own = CheckMatrix.parse(s.raw);
    return own.isEmpty ? (fallback ?? const CheckMatrix()) : own;
  }

  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    final r = ctx.current;
    r.problems.addAll(ctx.scanNow());
    r.screenshot = await ctx.recorder.capture();
    final m = _matrix(s, ctx.settings.matrix);
    if (m.isEmpty) return;
    final view = ctx.tester.view;
    final dpr = view.devicePixelRatio;
    final original = view.physicalSize;
    try {
      for (final size in m.sizes) {
        final label = '${size.$1.round()}×${size.$2.round()}';
        view.physicalSize = Size(size.$1 * dpr, size.$2 * dpr);
        await _look(ctx, label);
      }
      view.physicalSize = original;
      for (final t in m.textScales) {
        ctx.tester.platformDispatcher.textScaleFactorTestValue = t;
        await _look(ctx, 'text ×$t');
      }
    } finally {
      view.physicalSize = original;
      ctx.tester.platformDispatcher.clearTextScaleFactorTestValue();
      await ctx.settle(400);
      ctx.errors.drain();
    }
  }

  Future<void> _look(StepContext ctx, String label) async {
    await ctx.settle(500);
    final found = <Problem>[...ctx.errors.drain(), ...ctx.scanNow()];
    for (final p in found) {
      ctx.current.problems.add(p.withVariant(label));
    }
    final png = await ctx.recorder.capture();
    if (png != null) ctx.current.variants[label] = png;
  }
}

/// {"screenshot": "after login"} — a named picture in the report.
class ScreenshotAction extends FlowAction {
  const ScreenshotAction();
  @override
  String get name => 'screenshot';
  @override
  bool get managesScreen => true;
  @override
  String describe(StepSpec s) => 'screenshot${s.arg is String ? ' "${s.arg}"' : ''}';
  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    ctx.current.screenshot = await ctx.recorder.capture();
  }
}
