import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart' show ProgressIndicator;
import 'package:flutter/widgets.dart';

/// Is [w] a loading indicator? Material and Cupertino spinners always count.
/// [extraTypes] adds the app's own loaders by widget type name (a skeleton, a
/// shimmer, a custom spinner): the flow setting `loader_types`.
/// [ignore] removes types that are part of the design (a step's `ignore_types`).
bool isLoaderWidget(Widget w, {Set<String> extraTypes = const {}, Set<String> ignore = const {}}) {
  final name = w.runtimeType.toString();
  if (ignore.contains(name)) return false;
  return w is ProgressIndicator || w is CupertinoActivityIndicator || extraTypes.contains(name);
}
