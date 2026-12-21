import '../explore/explorer.dart';
import 'action.dart';
import 'capture_actions.dart';
import 'control_actions.dart';
import 'device_actions.dart';
import 'expect_actions.dart';
import 'navigation_actions.dart';
import 'network_actions.dart';
import 'scroll_actions.dart';
import 'text_actions.dart';
import 'touch_actions.dart';

/// Every action a flow can use, by its JSON name.
class ActionRegistry {
  static final Map<String, FlowAction> _all = {
    for (final a in const <FlowAction>[
      TapAction(), DoubleTapAction(), LongPressAction(), SwipeAction(), DragAction(),
      EnterTextAction(), ClearTextAction(), DismissKeyboardAction(),
      ExpectAction(), ExpectGoneAction(), ExpectCountAction(), ExpectValueAction(),
      ScrollAction(), ScrollUntilAction(), PullToRefreshAction(),
      BackAction(),
      WaitAction(), WaitUntilAction(), SetAction(), RepeatAction(), IfAction(), LogAction(),
      CheckAction(), ScreenshotAction(),
      SetDeviceAction(), NetworkAction(),
      ExploreAction(),
    ])
      a.name: a,
  };

  static FlowAction of(String name) => _all[name] ?? (throw Exception('unknown action "$name"'));

  static Iterable<String> get names => _all.keys;
}
