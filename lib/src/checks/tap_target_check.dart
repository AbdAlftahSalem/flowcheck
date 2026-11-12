import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart' show DebugCreator, WidgetsBinding;

import 'problem.dart';
import 'screen_check.dart';

/// Buttons smaller than a finger (Material guideline: 48×48, Apple: 44×44).
class SmallTapTargetCheck extends ScreenCheck {
  const SmallTapTargetCheck({this.min = 40});

  final double min;

  @override
  String get kind => 'small_tap_target';

  @override
  void visit(RenderObject o, List<Problem> out) {
    if (o is! RenderSemanticsGestureHandler || !o.hasSize) return;
    if (o.onTap == null) return;
    final s = o.size;
    if (s.width <= 0 || s.height <= 0) return;
    if (s.width >= min && s.height >= min) return;
    // A small checkbox inside a big tappable row is fine: the finger hits the row.
    if (_insideBigTarget(o)) return;
    // Something on top of it, or IgnorePointer around it: a finger never reaches it.
    if (!_reachable(o)) return;
    out.add(Problem(kind, 'tap area ${s.width.round()}×${s.height.round()} is smaller than ${min.round()}×${min.round()}',
        where: whereOf(o), widget: _owner(o)));
  }

  bool _reachable(RenderSemanticsGestureHandler o) {
    final binding = WidgetsBinding.instance;
    final view = binding.platformDispatcher.implicitView;
    if (view == null) return true;
    final center = o.localToGlobal(o.size.center(Offset.zero));
    final result = HitTestResult();
    binding.hitTestInView(result, center, view.viewId);
    return result.path.any((e) => identical(e.target, o));
  }

  bool _insideBigTarget(RenderObject o) {
    RenderObject? p = o.parent;
    var hops = 0;
    while (p != null && hops < 40) {
      if (p is RenderSemanticsGestureHandler && p.onTap != null && p.hasSize && p.size.width >= min && p.size.height >= min) {
        return true;
      }
      p = p.parent;
      hops++;
    }
    return false;
  }

  /// The widget that built it (Checkbox, IconButton, …) when the debug info says.
  String? _owner(RenderObject o) {
    final c = o.debugCreator;
    if (c is! DebugCreator) return null;
    String? found;
    c.element.visitAncestorElements((e) {
      final n = e.widget.runtimeType.toString();
      if (n.startsWith('_') || n == 'Semantics' || n == 'RawGestureDetector' || n == 'GestureDetector' || n == 'MouseRegion' || n == 'Listener') {
        return true;
      }
      found = n;
      return false;
    });
    return found;
  }
}
