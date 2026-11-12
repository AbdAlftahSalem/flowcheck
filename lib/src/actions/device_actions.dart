import '../device/device_settings.dart';
import '../engine/step_context.dart';
import '../model/step_spec.dart';
import 'action.dart';

/// {"set_device": {"permissions": {"camera": "deny"}, "image": "cancel"}}
/// Changes what the fake phone answers from this step on.
class SetDeviceAction extends FlowAction {
  const SetDeviceAction();

  @override
  String get name => 'set_device';

  @override
  String describe(StepSpec s) => 'device: ${_summary(s.raw['set_device'])}';

  @override
  Future<void> run(StepContext ctx, StepSpec s) async {
    final d = DeviceSettings.parse(s.raw['set_device']);
    if (d == null) throw ArgumentError('set_device needs an object');
    await ctx.device.change(d);
  }

  static String _summary(Object? v) {
    if (v is! Map) return '$v';
    return [
      for (final e in v.entries)
        if (e.key == 'image') 'image ${e.value is Map ? 'set' : e.value}' else '${e.key} ${e.value}',
    ].join(', ');
  }
}
