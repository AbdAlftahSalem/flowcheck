import 'package:flutter/cupertino.dart' show CupertinoPageScaffold;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../actions/action.dart';
import '../engine/flow_runner.dart';
import '../engine/navigation.dart';
import '../engine/step_context.dart';
import '../model/step_spec.dart';
import '../model/target.dart';

/// A tappable thing found on screen.
class _Candidate {
  _Candidate(this.label, this.center);
  final String label;
  final Offset center;
}

/// Taps every button on the current screen by itself, checks each screen it
/// opens, and comes back. Words in `explore_deny` (logout, delete...) are never tapped.
///
///   {"explore": "screen", "max": 25}
///   {"explore": "screen", "deny": ["Pay now"]}
///   {"explore": "screen", "return_to": "Home"}   tap Home when a button switched tabs
class ExploreAction extends FlowAction {
  const ExploreAction();
  @override
  String get name => 'explore';
  @override
  bool get managesScreen => true;
  @override
  String describe(StepSpec s) => 'explore every button on this screen';

  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    final max = (s.field<num>('max') ?? 25).toInt();
    final deny = [...ctx.settings.exploreDeny, ...?(s.field<List>('deny'))?.map((e) => e.toString())].map((e) => e.toLowerCase()).toList();
    var base = _signature(ctx.tester);
    final startRoute = _topRoute(ctx.tester, ctx.settings.pageTypes);
    final candidates = _candidates(ctx.tester, deny, includeTabs: s.field<bool>('include_tabs') == true, tappableTypes: ctx.settings.tappableTypes).take(max).toList();
    ctx.current.screenshot = await ctx.recorder.capture();
    if (candidates.isEmpty) throw Exception('no buttons found on this screen');
    var lost = false;
    for (final c in candidates) {
      if (lost) break;
      final r = ctx.openSub('tap «${c.label}»', 'explore');
      final sw = Stopwatch()..start();
      try {
        await ctx.tapAt(c.center);
        await ctx.settle(ctx.settings.settleMs + 600);
        r.problems.addAll(ctx.errors.drain());
        r.problems.addAll(ctx.scanNow());
        r.screenshot = await ctx.recorder.capture();
        ctx.collectNetwork(r);
        // Return to where we started: back up to 3 times (a dialog, a sheet, a page),
        // and only while there is something to pop, so the app is never closed.
        for (var i = 0; i < 3 && SafeBack.canGoBack(ctx.tester) && _signature(ctx.tester) != base; i++) {
          await SafeBack.back(ctx.tester);
          await ctx.settle(ctx.settings.settleMs);
        }
        // No route to pop (a tab switch): tap the way home when the step names one.
        final home = s.raw['return_to'];
        if (_signature(ctx.tester) != base && home != null) {
          try {
            final f = await ctx.locator.waitFor(Target.parse(home), timeoutMs: 3000, preferButtons: true);
            await ctx.tapAt(ctx.tester.getCenter(f));
            await ctx.settle(ctx.settings.settleMs + 300);
          } catch (_) {}
        }
        // Same page, only its content changed (a filter chip, a toggle, an
        // expanded card): nothing to come back from. Explore goes on from here.
        if (_signature(ctx.tester) != base &&
            identical(_topRoute(ctx.tester, ctx.settings.pageTypes), startRoute) &&
            !_dialogOpen(ctx.tester, ctx.settings.pageTypes) &&
            _overlap(base, _signature(ctx.tester)) >= 0.6) {
          r.device.add('changed this page in place (a filter or toggle); explore carried on');
          base = _signature(ctx.tester);
        }
        if (_signature(ctx.tester) != base) {
          lost = true;
          r.error = SafeBack.canGoBack(ctx.tester)
              ? 'could not come back to the starting screen; exploring stopped here'
              : 'this button changed the screen with no way back (a tab or a replace); exploring stopped here';
          r.status = 'warn';
        }
      } catch (e) {
        r.status = 'fail';
        r.error = e.toString().replaceFirst('Exception: ', '');
      }
      r.problems.addAll(ctx.errors.drain());
      FlowRunner.dedupe(r);
      sw.stop();
      r.ms = sw.elapsedMilliseconds;
      for (final p in r.problems) {
        p.fails = ctx.settings.failOn.contains(p.kind);
      }
      r.settle();
    }
  }

  /// What is on screen, as one string: the visible texts in order.
  /// The page on top (the route of the front-most Scaffold), compared by identity.
  /// A page is a Material or Cupertino scaffold, or a widget type named in the flow setting `page_types`.
  static bool _isPage(Widget w, Set<String> pageTypes) => w is Scaffold || w is CupertinoPageScaffold || pageTypes.contains(w.runtimeType.toString());

  static Route<dynamic>? _topRoute(WidgetTester t, Set<String> pageTypes) {
    final pages = find.byWidgetPredicate((w) => _isPage(w, pageTypes)).hitTestable().evaluate();
    if (pages.isEmpty) return null;
    return ModalRoute.of(pages.last);
  }

  static bool _dialogOpen(WidgetTester t, Set<String> pageTypes) {
    for (final e in find.byWidgetPredicate((w) => _isPage(w, pageTypes), skipOffstage: false).evaluate()) {
      if (ModalRoute.of(e) is PopupRoute) return true;
    }
    return find.byWidgetPredicate((w) => w is Dialog || w is AlertDialog || w is BottomSheet).hitTestable().evaluate().isNotEmpty;
  }

  /// Share of the starting screen's texts still on screen (1 = all of them).
  /// A filter keeps the header, the chips and the tabs; a tab switch keeps almost nothing.
  static double _overlap(String a, String b) {
    final x = a.split('|').toSet();
    if (x.isEmpty) return 0;
    final y = b.split('|').toSet();
    return x.intersection(y).length / x.length;
  }

  static String _signature(WidgetTester t) {
    final texts = <String>[];
    for (final e in find.byType(Text).hitTestable().evaluate()) {
      final w = e.widget as Text;
      final d = w.data ?? w.textSpan?.toPlainText();
      if (d != null && d.trim().isNotEmpty) texts.add(d.trim());
    }
    return texts.join('|');
  }

  static List<_Candidate> _candidates(WidgetTester t, List<String> deny, {bool includeTabs = false, Set<String> tappableTypes = const {}}) {
    bool tappable(Widget w) =>
        tappableTypes.contains(w.runtimeType.toString()) ||
        (w is InkWell && w.onTap != null) ||
        (w is GestureDetector && w.onTap != null) ||
        (w is ButtonStyleButton && w.onPressed != null) ||
        (w is IconButton && w.onPressed != null) ||
        (w is ListTile && w.onTap != null) ||
        (w is FloatingActionButton && w.onPressed != null);
    final out = <_Candidate>[];
    final seen = <String>{};
    for (final e in find.byWidgetPredicate(tappable).hitTestable().evaluate()) {
      final w = e.widget;
      // Bottom tabs switch the page without a route to come back from; they are skipped
      // unless the step says "include_tabs": true.
      if (!includeTabs && _insideTabs(e)) continue;
      if (find.descendant(of: find.byElementPredicate((x) => x == e), matching: find.byType(EditableText)).evaluate().isNotEmpty) continue;
      String? label;
      if (w is IconButton && w.tooltip != null) label = w.tooltip;
      if (w is FloatingActionButton && w.tooltip != null) label = w.tooltip;
      label ??= _firstText(e);
      label ??= _tooltipOrSemanticsLabel(e);
      // An icon-only button has no text to tap by name, but explore taps by
      // position, so a generic label is enough to include it.
      label ??= w is IconButton
          ? 'icon button'
          : w is FloatingActionButton
              ? 'floating action button'
              : w is ButtonStyleButton || tappableTypes.contains(w.runtimeType.toString())
                  ? 'button'
                  : null;
      if (label == null) continue;
      final low = label.toLowerCase();
      if (deny.any(low.contains)) continue;
      final box = e.renderObject;
      if (box is! RenderBox || !box.hasSize) continue;
      final center = box.localToGlobal(box.size.center(Offset.zero));
      final key = '$label@${center.dx.round()},${center.dy.round()}';
      // Nested tappables (an InkWell inside a GestureDetector) are one button.
      if (!seen.add(label) && !seen.add(key)) continue;
      if (out.any((c) => (c.center - center).distance < 8)) continue;
      out.add(_Candidate(label, center));
    }
    return out;
  }

  static bool _insideTabs(Element e) {
    var inside = false;
    e.visitAncestorElements((a) {
      final w = a.widget;
      final n = w.runtimeType.toString();
      if (w is BottomNavigationBar || w is NavigationBar || w is TabBar || w is NavigationRail || n.contains('BottomNav') || n.contains('NavBar')) {
        inside = true;
        return false;
      }
      return true;
    });
    return inside;
  }

  /// A tooltip message or semantics label inside the button, for icon-only
  /// buttons whose text (if any) is not a visible [Text] widget.
  static String? _tooltipOrSemanticsLabel(Element e) {
    String? found;
    void walk(Element x) {
      if (found != null) return;
      final w = x.widget;
      if (w is Tooltip && w.message?.isNotEmpty == true) {
        found = w.message;
      } else if (w is Semantics && w.properties.label?.isNotEmpty == true) {
        found = w.properties.label;
      }
      x.visitChildren(walk);
    }

    e.visitChildren(walk);
    return found;
  }

  static String? _firstText(Element e) {
    String? found;
    void walk(Element x) {
      if (found != null) return;
      final w = x.widget;
      if (w is Text) {
        final d = (w.data ?? w.textSpan?.toPlainText())?.trim();
        if (d != null && d.isNotEmpty) found = d;
      }
      x.visitChildren(walk);
    }

    e.visitChildren(walk);
    return found;
  }
}
