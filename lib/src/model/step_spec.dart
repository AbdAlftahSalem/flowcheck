import 'target.dart';

/// One step of a flow, as written in the file.
///
/// A step is a JSON object with exactly one action key, plus optional common fields:
///   {"tap": "Sign in", "note": "press sign in", "timeout_ms": 30000, "optional": true}
class StepSpec {
  StepSpec({
    required this.action,
    required this.arg,
    required this.raw,
    this.note,
    this.timeoutMs,
    this.optional = false,
    this.children = const [],
    this.elseChildren = const [],
  });

  /// The action name: tap, enter_text, expect, ...
  final String action;

  /// The value under the action key, e.g. "Sign in" or {"key": "x"}.
  final Object? arg;

  /// The whole step object (for action-specific fields like "value", "times").
  final Map<String, dynamic> raw;

  final String? note;
  final int? timeoutMs;

  /// When true, a failure is reported as skipped and the flow goes on.
  final bool optional;

  /// Nested steps (repeat, if).
  final List<StepSpec> children;
  final List<StepSpec> elseChildren;

  Target get target => Target.parse(arg is Map && (arg as Map).containsKey('target') ? (arg as Map)['target'] : arg);

  T? field<T>(String name) {
    final v = raw[name] ?? (arg is Map ? (arg as Map)[name] : null);
    return v is T ? v : null;
  }

  StepSpec copyWith({Map<String, dynamic>? raw, Object? arg}) => StepSpec(
        action: action,
        arg: arg ?? this.arg,
        raw: raw ?? this.raw,
        note: note,
        timeoutMs: timeoutMs,
        optional: optional,
        children: children,
        elseChildren: elseChildren,
      );
}
