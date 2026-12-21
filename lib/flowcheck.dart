/// flowcheck: describe a user flow in JSON, run it on the real app, and get a
/// report of every step with screenshots, a video, and the problems found on
/// each screen (overflow, cut text, broken images, small tap targets...).
library;

export 'src/model/flow.dart';
export 'src/model/step_spec.dart';
export 'src/model/target.dart';
export 'src/engine/flow_runner.dart' show FlowRunner;
export 'src/engine/test_entry.dart' show flowcheckTests;
export 'src/checks/problem.dart';
export 'src/report/flow_report.dart';

export 'src/engine/network_watch.dart' show NetworkWatch;
