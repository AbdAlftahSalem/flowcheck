import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../engine/step_context.dart';
import '../model/step_spec.dart';
import '../model/target.dart';
import 'action.dart';

Finder _scrollable(StepContext ctx, StepSpec s) {
  final within = s.raw['within'];
  if (within != null) {
    final host = ctx.locator.finder(Target.parse(within));
    final inner = find.descendant(of: host, matching: find.byType(Scrollable));
    if (inner.evaluate().isNotEmpty) return inner.first;
  }
  final all = find.byType(Scrollable).hitTestable();
  if (all.evaluate().isEmpty) throw Exception('nothing scrollable on this screen');
  // The biggest scrollable is the page; small ones are carousels and chips.
  Element? best;
  var area = -1.0;
  for (final e in all.evaluate()) {
    final r = e.renderObject;
    if (r is RenderBox && r.hasSize && r.size.width * r.size.height > area) {
      area = r.size.width * r.size.height;
      best = e;
    }
  }
  return find.byElementPredicate((e) => e == best);
}

/// {"scroll": "down"} (default 400 px), {"scroll": "up", "by": 800}
class ScrollAction extends FlowAction {
  const ScrollAction();
  @override
  String get name => 'scroll';
  String _dir(StepSpec s) => s.arg is String ? s.arg as String : 'down';
  @override
  String describe(StepSpec s) => 'scroll ${_dir(s)}';
  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    final by = (s.field<num>('by') ?? 400).toDouble();
    final o = switch (_dir(s)) {
      'up' => Offset(0, by),
      'left' => Offset(by, 0),
      'right' => Offset(-by, 0),
      _ => Offset(0, -by),
    };
    final f = _scrollable(ctx, s);
    ctx.markTouch(ctx.tester.getCenter(f));
    await ctx.tester.drag(f, o, warnIfMissed: false);
  }
}

/// Scrolls until the target shows. {"scroll_until": {"text": "Settings"}}
class ScrollUntilAction extends FlowAction {
  const ScrollUntilAction();
  @override
  String get name => 'scroll_until';
  @override
  String describe(StepSpec s) => 'scroll until ${s.target} shows';
  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    final target = ctx.locator.finder(s.target);
    final sc = _scrollable(ctx, s);
    for (var i = 0; i < (s.field<num>('max_scrolls') ?? 30).toInt(); i++) {
      if (target.hitTestable().evaluate().length > s.target.index) return;
      await ctx.tester.drag(sc, const Offset(0, -250), warnIfMissed: false);
      await ctx.tester.pump(const Duration(milliseconds: 250));
      await ctx.recorder.tick();
    }
    if (target.hitTestable().evaluate().length <= s.target.index) throw Exception('scrolled to the end, never saw ${s.target}');
  }
}

/// Pulls the page down to refresh (RefreshIndicator).
class PullToRefreshAction extends FlowAction {
  const PullToRefreshAction();
  @override
  String get name => 'pull_to_refresh';
  @override
  String describe(StepSpec s) => 'pull to refresh';
  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    final f = _scrollable(ctx, s);
    final c = ctx.tester.getTopLeft(f) + const Offset(40, 60);
    ctx.markTouch(c);
    await ctx.tester.flingFrom(c, const Offset(0, 400), 1000);
  }
}
