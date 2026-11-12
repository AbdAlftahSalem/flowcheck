import 'package:flutter/rendering.dart';

import 'problem.dart';

/// One kind of inspection of the live render tree.
///
/// Add a check by implementing this and listing it in [ScreenChecks.all].
abstract class ScreenCheck {
  const ScreenCheck();

  String get kind;

  /// Called for every render object on screen, top to bottom.
  void visit(RenderObject o, List<Problem> out);
}

Rect? _globalRect(RenderObject o) {
  if (o is! RenderBox || !o.hasSize || !o.attached) return null;
  try {
    final p = o.localToGlobal(Offset.zero);
    return p & o.size;
  } catch (_) {
    return null;
  }
}

(double, double, double, double)? whereOf(RenderObject o) {
  final r = _globalRect(o);
  return r == null ? null : (r.left, r.top, r.width, r.height);
}
