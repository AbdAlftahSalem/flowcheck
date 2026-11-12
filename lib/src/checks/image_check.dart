import 'package:flutter/rendering.dart';

import 'problem.dart';
import 'screen_check.dart';

/// An image area on screen that has no picture (still loading, or failed silently).
class MissingImageCheck extends ScreenCheck {
  const MissingImageCheck();

  @override
  String get kind => 'image_missing';

  @override
  void visit(RenderObject o, List<Problem> out) {
    if (o is! RenderImage || !o.hasSize) return;
    if (o.image != null || o.size.width < 8 || o.size.height < 8) return;
    out.add(Problem(kind, 'empty image area ${o.size.width.round()}×${o.size.height.round()}', where: whereOf(o)));
  }
}
