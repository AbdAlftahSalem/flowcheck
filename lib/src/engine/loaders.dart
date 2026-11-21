import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart' show ProgressIndicator;
import 'package:flutter/widgets.dart';

/// Is [w] a loading indicator? Indeterminate Material indicators and Cupertino
/// spinners count by default. Determinate bars often visualize data (capacity,
/// stock levels), so opt those in with [extraTypes] when they mean loading.
/// [extraTypes] adds the app's own loaders by widget type name (a skeleton, a
/// shimmer, a custom spinner): the flow setting `loader_types`.
/// [ignore] removes types that are part of the design (a step's `ignore_types`).
bool isLoaderWidget(Widget w, {Set<String> extraTypes = const {}, Set<String> ignore = const {}}) {
  final name = w.runtimeType.toString();
  if (ignore.contains(name)) return false;
  return extraTypes.contains(name) ||
      (w is ProgressIndicator && w.value == null) ||
      w is CupertinoActivityIndicator;
}
