import 'package:flutter/cupertino.dart' show CupertinoTextField;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../model/icon_names.dart';
import '../model/target.dart';
import 'icon_lookup.dart';

/// Finds widgets for a [Target], waiting for them to appear.
class Locator {
  Locator(this.tester);

  final WidgetTester tester;

  /// The raw finder (all matches, on screen or not).
  Finder finder(Target t) {
    if (t.key != null) return find.byKey(ValueKey<String>(t.key!));
    if (t.text != null) {
      final exact = find.text(t.text!, findRichText: true);
      return exact;
    }
    if (t.textContains != null) return find.textContaining(t.textContains!, findRichText: true);
    if (t.label != null) {
      final sem = find.bySemanticsLabel(RegExp(RegExp.escape(t.label!)));
      return sem.evaluate().isNotEmpty ? sem : find.byTooltip(t.label!);
    }
    if (t.type != null) return find.byWidgetPredicate((w) => w.runtimeType.toString() == t.type);
    if (t.icon != null) {
      return find.byWidgetPredicate((w) => w is Icon && w.icon != null && iconNameOf(w.icon!) == t.icon);
    }
    throw Exception('the step does not say which widget (key, text, text_contains, label, type or icon)');
  }

  /// Material icons a flow can name with {"icon": "..."} (see model/icons.dart).
  static Set<String> get iconNames => flowcheckIconNames;

  static bool _onButton(Element e) {
    var hit = false;
    e.visitAncestorElements((a) {
      final w = a.widget;
      if (w is ButtonStyleButton || w is InkWell || w is GestureDetector || w is IconButton || w is ListTile || w is InkResponse) {
        hit = true;
        return false;
      }
      return true;
    });
    return hit;
  }

  /// Waits for the target to be on screen and touchable, scrolling it into view once.
  /// With [preferButtons], the same text in a title and on a button resolves to the button.
  Future<Finder> waitFor(Target t, {required int timeoutMs, bool preferButtons = false, Future<void> Function()? onTick}) async {
    final f = finder(t);
    final end = DateTime.now().add(Duration(milliseconds: timeoutMs));
    var scrolled = false;
    while (true) {
      var els = f.evaluate().toList();
      if (preferButtons && els.length > 1) {
        final b = els.where(_onButton).toList();
        if (b.isNotEmpty) els = b;
      }
      if (els.length > t.index) {
        final el = els[t.index];
        final one = find.byElementPredicate((e) => e == el, description: t.toString());
        if (one.hitTestable().evaluate().isNotEmpty) return one;
        // The match at this index is hidden or covered. Without an explicit
        // index, another match for the same text may be on screen (a title and
        // a list row), so use that one instead of waiting for a timeout.
        if (t.index == 0) {
          for (final other in els) {
            final o = find.byElementPredicate((e) => e == other, description: t.toString());
            if (o.hitTestable().evaluate().isNotEmpty) return o;
          }
        }
        if (!scrolled) {
          scrolled = true;
          try {
            await tester.ensureVisible(one);
            await tester.pump(const Duration(milliseconds: 300));
          } catch (_) {}
          if (one.hitTestable().evaluate().isNotEmpty) return one;
        }
      }
      if (DateTime.now().isAfter(end)) {
        throw Exception('not found on screen after ${(timeoutMs / 1000).toStringAsFixed(0)}s: $t'
            '${els.isNotEmpty ? ' (it exists but is hidden or covered)' : ''}');
      }
      await tester.pump(const Duration(milliseconds: 100));
      if (onTick != null) await onTick();
    }
  }

  /// A text field, by Key, by its hint/label, or by the text written just above it.
  Future<Finder> waitForField(Target t, {required int timeoutMs, Future<void> Function()? onTick}) async {
    final want = t.words;
    bool matches(String? v) => v != null && want != null && (t.textContains != null ? v.contains(want) : v == want);

    Finder resolve() {
      if (t.key != null) {
        final k = find.byKey(ValueKey<String>(t.key!));
        final inner = find.descendant(of: k, matching: find.byType(EditableText));
        return inner.evaluate().isNotEmpty ? inner : k;
      }
      if (t.type != null) return finder(t);
      final byDecoration = find.byWidgetPredicate((w) {
        if (w is CupertinoTextField) return matches(w.placeholder);
        if (w is! TextField) return false;
        final d = w.decoration;
        return matches(d?.hintText) || matches(d?.labelText) || (d?.label is Text && matches((d!.label as Text).data));
      });
      if (byDecoration.evaluate().isNotEmpty) return byDecoration;
      var label = finder(t);
      if (label.evaluate().isEmpty && want != null) label = find.textContaining(want, findRichText: true);
      final fields = find.byWidgetPredicate((w) => w is TextField || w is CupertinoTextField);
      if (label.evaluate().isEmpty || fields.evaluate().isEmpty) return find.byWidgetPredicate((_) => false);
      final lp = tester.getTopLeft(label.first);
      Element? best;
      var bestD = double.infinity;
      for (final e in fields.evaluate()) {
        final d = tester.getTopLeft(find.byElementPredicate((x) => x == e)).dy - lp.dy;
        if (d >= -4 && d < bestD) {
          bestD = d;
          best = e;
        }
      }
      return best == null ? find.byWidgetPredicate((_) => false) : find.byElementPredicate((x) => x == best);
    }

    final end = DateTime.now().add(Duration(milliseconds: timeoutMs));
    while (true) {
      final f = resolve();
      if (f.evaluate().length > t.index) return f.at(t.index);
      if (DateTime.now().isAfter(end)) throw Exception('no text field for $t');
      await tester.pump(const Duration(milliseconds: 100));
      if (onTick != null) await onTick();
    }
  }
}
