import 'package:flowcheck/src/checks/problem.dart';
import 'package:flowcheck/src/report/step_result.dart';
import 'package:flutter_test/flutter_test.dart';

StepResult _r() => StepResult(path: '1', description: 'tap "OK"', action: 'tap');

void main() {
  group('StepResult.settle', () {
    test('no problems stays a pass', () {
      expect((_r()..settle()).status, 'pass');
    });

    test('a problem that does not fail the flow is a warning', () {
      final r = _r()..problems.add(Problem('small_tap_target', '30×30'));
      r.settle();
      expect(r.status, 'warn');
    });

    test('a failing problem fails the step', () {
      final r = _r()..problems.add(Problem('overflow', 'by 12px')..fails = true);
      r.settle();
      expect(r.status, 'fail');
    });

    test('a skip is not overridden', () {
      final r = _r()
        ..status = 'skip'
        ..problems.add(Problem('overflow', 'x')..fails = true);
      r.settle();
      expect(r.status, 'skip');
    });
  });

  test('toJson carries the network, device notes and the visual change', () {
    final r = _r()
      ..network.add({'method': 'GET', 'path': '/a', 'status': 200})
      ..device.add('image from camera')
      ..visualChange = 1.5;
    final j = r.toJson();
    expect(j['network'], hasLength(1));
    expect(j['device'], ['image from camera']);
    expect(j['visual_change_pct'], 1.5);
  });

  test('a problem keeps its variant', () {
    final p = Problem('overflow', 'x').withVariant('360×640');
    expect(p.toJson()['variant'], '360×640');
  });
}
