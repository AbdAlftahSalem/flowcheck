import '../engine/navigation.dart';
import '../engine/step_context.dart';
import '../model/step_spec.dart';
import 'action.dart';

/// Back: closes a dialog / sheet, or goes back a page. On the app's first
/// screen it fails instead of closing the app.
class BackAction extends FlowAction {
  const BackAction();
  @override
  String get name => 'back';
  @override
  String describe(StepSpec s) => 'go back';
  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    if (!await SafeBack.back(ctx.tester)) throw Exception('nothing to go back to (this is the first screen)');
  }
}
