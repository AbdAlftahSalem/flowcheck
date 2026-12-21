import 'package:flowcheck/flowcheck.dart';
import 'package:flowcheck/src/device/device_sim.dart';
import 'package:flowcheck/src/engine/network_watch.dart' show NetCondition;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

void main() {
  test('real device mode rejects simulated settings', () {
    expect(
        UiFlow.parse('{"device_mode":"real","steps":[]}').settings.realDevice,
        isTrue);
    expect(() => UiFlow.parse('{"device_mode":"real","device":{},"steps":[]}'),
        throwsFormatException);
    expect(() => UiFlow.parse('{"device_mode":"unknown","steps":[]}'),
        throwsFormatException);
  });

  test('real device mode rejects nested device changes', () {
    expect(
        () => UiFlow.parse(
            '{"device_mode":"real","steps":[{"repeat":1,"steps":[{"set_device":{}}]}]}'),
        throwsFormatException);
  });

  testWidgets('real device mode leaves the platform picker installed',
      (tester) async {
    final picker = ImagePickerPlatform.instance;
    final device = DeviceSim(tester, null, real: true);
    await device.install();
    expect(ImagePickerPlatform.instance, same(picker));
    await expectLater(
        device.change(
            (UiFlow.parse('{"device":{},"steps":[]}').settings.device)!),
        throwsStateError);
    device.dispose();
  });

  testWidgets('flow checks the entered field value', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: TextField(
                decoration: const InputDecoration(labelText: 'Email')))));
    final flow = UiFlow.parse('''
      {"name":"field", "settle_ms":0, "wait_for_data":false, "video":false,
       "show_taps":false, "check_every_step":false,
       "steps":[{"enter_text":"Email","value":"qa@example.com"},
                {"expect_value":"Email","value":"qa@example.com"}]}
    ''');
    final report = await FlowRunner(tester, flow).run();
    expect(report.failed, 0,
        reason: report.steps.map((s) => s.error).join(', '));
  });

  test('external transport records status and redacts credentials', () async {
    final watch = NetworkWatch.install()..condition = const NetCondition();
    watch.takeLog();
    final result = await NetworkWatch.trackExternal<int>(
      method: 'GET',
      url: Uri.parse('https://example.com/items?token=secret&page=2'),
      send: () async => 201,
      status: (v) => v,
    );
    expect(result, 201);
    final call = watch.takeLog().single;
    expect(call.status, 201);
    expect(call.toJson()['transport'], 'external');
    expect(call.toJson()['query'], isNot(contains('secret')));
    expect(call.toJson()['query'], contains('page=2'));
    watch.condition = const NetCondition(offline: true);
    var sent = false;
    try {
      await expectLater(
          NetworkWatch.trackExternal<int>(
            method: 'GET',
            url: Uri.parse('https://example.com'),
            send: () async {
              sent = true;
              return 200;
            },
          ),
          throwsA(isA<Exception>()));
      expect(sent, isFalse);
      expect(watch.takeLog().single.offline, isTrue);
    } finally {
      watch.condition = const NetCondition();
    }
  });
}
