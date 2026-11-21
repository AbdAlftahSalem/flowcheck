import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../checks/problem.dart';
import '../engine/step_context.dart';
import '../model/flow.dart';
import '../model/step_spec.dart';
import 'action.dart';

/// Checks the screen now, optionally at other sizes and text scales:
///   {"check": "screen"}
///   {"check": "screen", "sizes": [[360, 640], [430, 932]], "text_scales": [1.3]}
///   {"check": "screen", "themes": ["dark"], "locales": ["en", "ar"]}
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
      if (m.themes.isNotEmpty) m.themes.join('/'),
      if (m.locales.isNotEmpty) m.locales.join('/'),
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
    // The app's own language, captured then pinned before any variant runs.
    // Every platformDispatcher test value (size, text scale, brightness,
    // locale) rebuilds the app, and an app that re-resolves its language on
    // rebuild would jump to the host's language (a headless host is English)
    // and stay there for the rest of the flow. The locale variants still
    // override the pin per pass.
    Locale? appLocale;
    final pd = ctx.tester.platformDispatcher;
    final anyText = find.byType(Text);
    if (anyText.evaluate().isNotEmpty) {
      appLocale = Localizations.localeOf(ctx.tester.element(anyText.first));
      pd.localesTestValue = [appLocale];
    }
    try {
      for (final size in m.sizes) {
        final label = '${size.$1.round()}×${size.$2.round()}';
        view.physicalSize = Size(size.$1 * dpr, size.$2 * dpr);
        await _look(ctx, label);
      }
      view.physicalSize = original;
      for (final t in m.textScales) {
        pd.textScaleFactorTestValue = t;
        await _look(ctx, 'text ×$t');
      }
      if (m.textScales.isNotEmpty) pd.clearTextScaleFactorTestValue();
      for (final th in m.themes) {
        final before = await ctx.recorder.capture();
        pd.platformBrightnessTestValue = th == 'dark' ? Brightness.dark : Brightness.light;
        final png = await _look(ctx, th);
        if (before != null && png != null && th == 'dark' && _same(before, png)) {
          ctx.current.device.add('dark: the screen did not change (the app does not follow the system theme)');
        }
      }
      if (m.themes.isNotEmpty) pd.clearPlatformBrightnessTestValue();
      for (final l in m.locales) {
        final parts = l.split(RegExp('[-_]'));
        pd.localesTestValue = [Locale(parts.first, parts.length > 1 ? parts[1] : null)];
        await _look(ctx, l);
      }
    } finally {
      view.physicalSize = original;
      if (m.textScales.isNotEmpty) pd.clearTextScaleFactorTestValue();
      if (m.themes.isNotEmpty) pd.clearPlatformBrightnessTestValue();
      // Not clearLocalesTestValue: the pinned app language stays for the rest
      // of the flow, so later rebuilds keep it too.
      if (appLocale != null) {
        pd.localesTestValue = [appLocale];
      } else if (m.locales.isNotEmpty) {
        pd.clearLocalesTestValue();
      }
      await ctx.settle(400);
      ctx.errors.drain();
    }
  }

  static bool _same(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<List<int>?> _look(StepContext ctx, String label) async {
    await ctx.settle(500);
    final found = <Problem>[...ctx.errors.drain(), ...ctx.scanNow()];
    for (final p in found) {
      ctx.current.problems.add(p.withVariant(label));
    }
    final png = await ctx.recorder.capture();
    if (png != null) ctx.current.variants[label] = png;
    return png;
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
