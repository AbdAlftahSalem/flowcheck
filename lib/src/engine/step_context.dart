import '../device/device_sim.dart';
import 'package:flutter_test/flutter_test.dart';

import '../capture/frame_recorder.dart';
import '../checks/error_collector.dart';
import '../checks/problem.dart';
import '../checks/screen_scanner.dart';
import '../model/flow.dart';
import '../model/step_spec.dart';
import '../report/flow_report.dart';
import '../report/step_result.dart';
import 'locator.dart';
import 'vars.dart';

/// Everything an action can use while it runs.
abstract class StepContext {
  WidgetTester get tester;
  Locator get locator;
  FrameRecorder get recorder;
  ErrorCollector get errors;
  ScreenScanner get scanner;
  Vars get vars;
  FlowSettings get settings;
  FlowReport get report;

  /// The result of the step running now (actions add problems / variants to it).
  StepResult get current;

  /// Timeout for this step: its own `timeout_ms`, else the flow default.
  int timeoutFor(StepSpec s);

  /// Pumps frames for [ms] without waiting for animations to end (loaders never end).
  Future<void> settle([int? ms]);

  /// Taps at a point and shows the ring there in the video.
  Future<void> tapAt(Offset p);

  /// The fake phone (camera, gallery, permissions, location).
  DeviceSim get device;

  /// Waits until no API request is open and no loader is on screen.
  Future<void> waitForData({int timeoutMs, bool failOnTimeout = false});

  /// Moves the requests seen so far onto [r] and checks them.
  void collectNetwork(StepResult r);

  /// Shows the ring at a point (live and in the video) without tapping.
  void markTouch(Offset p);

  /// Runs nested steps, numbered under the current one.
  Future<bool> runChildren(List<StepSpec> steps);

  /// Opens a numbered sub-result under the current step (used by explore).
  StepResult openSub(String description, String action);

  /// Runs the screen checks now and returns what they found.
  List<Problem> scanNow();
}
