import 'dart:typed_data';

import '../checks/problem.dart';

/// What happened in one step.
class StepResult {
  StepResult({required this.path, required this.description, required this.action, this.depth = 0});

  /// "4" for a top step, "9.2" for the 2nd step inside step 9 (repeat, if, explore).
  final String path;
  final String description;
  final String action;
  final int depth;

  /// pass | warn | fail | skip
  String status = 'pass';
  int ms = 0;
  String? error;
  final List<Problem> problems = [];
  Uint8List? screenshot;

  /// Extra screenshots, e.g. the same screen at other sizes: label → png.
  final Map<String, Uint8List> variants = {};

  /// API requests the app sent during this step: method, path, status, ms.
  final List<Map<String, dynamic>> network = [];

  /// What the app asked the fake phone for: "image from camera", "permission asked: camera → granted".
  final List<String> device = [];

  /// Percent of the screen that changed since the baseline picture (null: not compared).
  double? visualChange;

  /// How long the step waited for data after its action.
  int waitedForDataMs = 0;

  bool get failed => status == 'fail';

  /// Sets the status from the problems found (does not override a failure or a skip).
  void settle() {
    if (status != 'pass') return;
    if (problems.any((p) => p.fails)) {
      status = 'fail';
    } else if (problems.isNotEmpty) {
      status = 'warn';
    }
  }

  Map<String, dynamic> toJson() => {
        'path': path,
        'description': description,
        'action': action,
        'depth': depth,
        'status': status,
        'ms': ms,
        if (error != null) 'error': error,
        'problems': [for (final p in problems) p.toJson()],
        'screenshot': screenshot != null,
        'variants': variants.keys.toList(),
        if (network.isNotEmpty) 'network': network,
        if (visualChange != null) 'visual_change_pct': visualChange,
        if (device.isNotEmpty) 'device': device,
        if (waitedForDataMs > 0) 'waited_for_data_ms': waitedForDataMs,
      };
}
