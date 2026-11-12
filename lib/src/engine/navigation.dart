import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Back that never closes the app: it only pops when there is something to pop
/// (a page, a dialog, a bottom sheet). Pressing back on the first screen of an
/// app exits it, which would end the whole run.
class SafeBack {
  /// The navigator showing the top-most route right now.
  static NavigatorState? top(WidgetTester t) {
    NavigatorState? best;
    var bestDepth = -1;
    for (final e in find.byType(Navigator, skipOffstage: false).evaluate()) {
      if (e is! StatefulElement || e.state is! NavigatorState) continue;
      var depth = 0;
      e.visitAncestorElements((_) {
        depth++;
        return true;
      });
      final nav = e.state as NavigatorState;
      if (nav.canPop() && depth > bestDepth) {
        best = nav;
        bestDepth = depth;
      }
    }
    return best;
  }

  static bool canGoBack(WidgetTester t) => top(t) != null;

  /// Pops one route. Returns false when there was nothing to go back to.
  static Future<bool> back(WidgetTester t) async {
    final nav = top(t);
    if (nav == null) return false;
    await nav.maybePop();
    return true;
  }
}
