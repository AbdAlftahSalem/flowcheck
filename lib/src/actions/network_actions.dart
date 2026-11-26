import '../engine/network_watch.dart';
import '../engine/step_context.dart';
import '../model/step_spec.dart';
import 'action.dart';

/// Changes the phone's connection for the steps that follow:
///
///   {"network": "offline"}
///   {"network": "slow", "delay_ms": 3000}
///   {"network": "offline", "only": "/orders"}
///   {"network": "normal"}
///
/// Offline requests fail the way they do with no signal (a SocketException),
/// so the app's own "no internet" screen and retry buttons can be checked.
class NetworkAction extends FlowAction {
  const NetworkAction();
  @override
  String get name => 'network';
  @override
  String describe(StepSpec s) {
    final c = _parse(s);
    return 'network: ${c.label}${c.only != null ? ' for ${c.only}' : ''}';
  }

  static NetCondition _parse(StepSpec s) {
    final mode = '${s.arg}';
    final only = s.raw['only'] as String?;
    switch (mode) {
      case 'offline':
        return NetCondition(offline: true, only: only);
      case 'slow':
        return NetCondition(delayMs: (s.raw['delay_ms'] as num?)?.toInt() ?? 3000, only: only);
      case 'normal':
        return const NetCondition();
    }
    throw Exception('network is "offline", "slow" or "normal", got "$mode"');
  }

  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    final w = NetworkWatch.current;
    if (w == null) throw Exception('the network watch is not installed (run through flowcheck)');
    w.condition = _parse(s);
    ctx.current.device.add('network is now ${w.condition.label}');
  }
}
