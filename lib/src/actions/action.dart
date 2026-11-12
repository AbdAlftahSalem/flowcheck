import '../engine/step_context.dart';
import '../model/step_spec.dart';

/// One action a flow step can do.
///
/// To add an action: implement this in a file under actions/ and register it in
/// [ActionRegistry]. The parser learns its name from [FlowParser.actions].
abstract class FlowAction {
  const FlowAction();

  /// The key used in JSON, e.g. "tap".
  String get name;

  /// A human sentence for the report, e.g. 'tap "Sign in"'.
  String describe(StepSpec s);

  Future<void> run(StepContext ctx, StepSpec s);

  /// Actions that take their own screenshots / checks (check, explore) say so.
  bool get managesScreen => false;
}
