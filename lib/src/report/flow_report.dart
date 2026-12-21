import 'step_result.dart';

/// Everything about one run of one flow.
class FlowReport {
  FlowReport(this.flowName, {this.description});

  final String flowName;
  final String? description;
  final List<StepResult> steps = [];
  final DateTime started = DateTime.now();
  DateTime? finished;

  /// Device facts, e.g. {"size": "390×844", "platform": "android"}.
  final Map<String, String> device = {};

  int count(String status) => steps.where((s) => s.status == status).length;
  int get passed => count('pass');
  int get warned => count('warn');
  int get failed => count('fail');
  int get skipped => count('skip');
  int get problems => steps.fold(0, (n, s) => n + s.problems.length);

  Duration get duration => (finished ?? DateTime.now()).difference(started);

  String get slug => flowName.replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');

  Map<String, dynamic> toJson() => {
        'flow': flowName,
        if (const String.fromEnvironment('FLOWCHECK_RUN_ID') != '')
          'run_id': const String.fromEnvironment('FLOWCHECK_RUN_ID'),
        if (description != null) 'description': description,
        'started': started.toIso8601String(),
        'finished': finished?.toIso8601String(),
        'duration_ms': duration.inMilliseconds,
        'device': device,
        'passed': passed,
        'warned': warned,
        'failed': failed,
        'skipped': skipped,
        'steps': [for (final s in steps) s.toJson()],
      };
}
