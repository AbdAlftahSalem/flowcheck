import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart' show ProgressIndicator;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Is [w] a loading indicator? Indeterminate Material indicators and Cupertino
/// spinners count by default. Determinate bars often visualize data (capacity,
/// stock levels), so opt those in with [extraTypes] when they mean loading.
/// [extraTypes] adds the app's own loaders by widget type name (a skeleton, a
/// shimmer, a custom spinner): the flow setting `loader_types`.
/// [ignore] removes types that are part of the design (a step's `ignore_types`).
bool isLoaderWidget(Widget w,
    {Set<String> extraTypes = const {}, Set<String> ignore = const {}}) {
  final name = w.runtimeType.toString();
  if (ignore.contains(name)) return false;
  return extraTypes.contains(name) ||
      (w is ProgressIndicator && w.value == null) ||
      w is CupertinoActivityIndicator;
}

/// Whether a matching widget is painted within the current view. Loading
/// indicators often do not participate in hit testing.
bool hasVisibleLoader(WidgetTester tester,
    {Set<String> extraTypes = const {}, Set<String> ignore = const {}}) {
  final size = tester.view.physicalSize / tester.view.devicePixelRatio;
  final viewport = Offset.zero & size;
  final loaders = find.byWidgetPredicate(
    (w) => isLoaderWidget(w, extraTypes: extraTypes, ignore: ignore),
  );
  for (final e in loaders.evaluate()) {
    final object = e.findRenderObject();
    if (object is! RenderBox ||
        !object.attached ||
        !object.hasSize ||
        object.size.isEmpty) continue;
    RenderObject child = object;
    var painted = true;
    while (child.parent != null) {
      final parent = child.parent!;
      if (!parent.paintsChild(child)) {
        painted = false;
        break;
      }
      child = parent;
    }
    if (!painted) continue;
    final rect = MatrixUtils.transformRect(
        object.getTransformTo(null), Offset.zero & object.size);
    if (rect.isFinite && rect.overlaps(viewport)) return true;
  }
  return false;
}
