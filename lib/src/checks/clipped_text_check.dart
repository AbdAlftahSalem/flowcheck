import 'package:flutter/rendering.dart';

import 'problem.dart';
import 'screen_check.dart';

/// Text that did not fit its box: cut at maxLines, or shortened with "…".
class ClippedTextCheck extends ScreenCheck {
  const ClippedTextCheck();

  @override
  String get kind => 'clipped_text';

  @override
  void visit(RenderObject o, List<Problem> out) {
    if (o is! RenderParagraph || !o.hasSize || o.size.width <= 0) return;
    if (!o.didExceedMaxLines) return;
    final t = o.text.toPlainText().trim();
    if (t.isEmpty) return;
    final short = t.length > 40 ? '${t.substring(0, 40)}…' : t;
    final how = o.overflow == TextOverflow.ellipsis ? 'shortened with …' : 'cut off';
    out.add(Problem(kind, 'text $how: "$short"', where: whereOf(o)));
  }
}
