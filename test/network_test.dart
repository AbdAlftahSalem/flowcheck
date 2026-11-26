import 'dart:io';

import 'package:flowcheck/src/actions/network_actions.dart';
import 'package:flowcheck/src/engine/network_watch.dart';
import 'package:flowcheck/src/model/flow.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final watch = NetworkWatch.install();
  tearDown(() => watch.condition = const NetCondition());

  test('offline: a request fails like no signal and never leaves the phone', () async {
    watch.condition = const NetCondition(offline: true);
    await expectLater(HttpClient().getUrl(Uri.parse('http://example.invalid/a')), throwsA(isA<SocketException>()));
  });

  test('"only" limits the condition to matching URLs', () {
    watch.condition = const NetCondition(offline: true, only: '/payments');
    expect(watch.conditionFor(Uri.parse('https://api.x/payments/1')).offline, isTrue);
    expect(watch.conditionFor(Uri.parse('https://api.x/orders')).offline, isFalse);
  });

  test('labels', () {
    expect(const NetCondition().label, 'normal');
    expect(const NetCondition(offline: true).label, 'offline');
    expect(const NetCondition(delayMs: 2000).label, 'slow (+2000ms)');
  });

  test('the network step reads offline, slow and normal', () {
    StepSpecOf(Map<String, dynamic> j) => FlowParser.parse({
          'steps': [j],
        }).steps.single;
    const a = NetworkAction();
    expect(a.describe(StepSpecOf({'network': 'offline'})), 'network: offline');
    expect(a.describe(StepSpecOf({'network': 'slow', 'delay_ms': 1500})), 'network: slow (+1500ms)');
    expect(a.describe(StepSpecOf({'network': 'offline', 'only': '/orders'})), 'network: offline for /orders');
    expect(() => a.describe(StepSpecOf({'network': 'airplane'})), throwsException);
  });
}
