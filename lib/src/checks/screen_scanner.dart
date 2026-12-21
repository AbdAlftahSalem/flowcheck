import 'package:flutter/rendering.dart';

import 'clipped_text_check.dart';
import 'image_check.dart';
import 'problem.dart';
import 'screen_check.dart';
import 'tap_target_check.dart';

/// Runs every [ScreenCheck] over the live render tree in one walk.
class ScreenScanner {
  ScreenScanner({List<ScreenCheck>? checks, this.disabled = const {}})
      : checks = checks ?? all;

  static const List<ScreenCheck> all = [
    ClippedTextCheck(),
    MissingImageCheck(),
    SmallTapTargetCheck()
  ];

  final List<ScreenCheck> checks;

  /// Kinds turned off from the flow file ("checks": {"small_tap_target": false}).
  final Set<String> disabled;

  List<Problem> scan(RenderObject root) {
    final active = [
      for (final c in checks)
        if (!disabled.contains(c.kind)) c
    ];
    final out = <Problem>[];
    void walk(RenderObject o) {
      for (final c in active) {
        c.visit(o, out);
      }
      o.visitChildren((child) {
        if (o.paintsChild(child)) walk(child);
      });
    }

    walk(root);
    // The same problem reported twice in one screen is noise.
    final seen = <String>{};
    return [
      for (final p in out)
        if (seen.add('${p.kind}|${p.message}')) p
    ];
  }
}
