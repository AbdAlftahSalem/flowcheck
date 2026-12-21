import 'package:flowcheck/flowcheck.dart';
import 'package:flowcheck/src/engine/loaders.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
      'a real tap updates the page and nested variables resolve at execution',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: _Counter(),
    ));
    final flow = UiFlow.parse(r'''{
      "name": "interaction",
      "settle_ms": 0,
      "wait_for_data": false,
      "check_every_step": false,
      "video": false,
      "show_taps": false,
      "steps": [
        {"tap": "Increment"},
        {"expect": "Count 1"},
        {"repeat": 2, "steps": [
          {"set": {"outer": "${i}"}},
          {"repeat": 2, "steps": [{"set": {"inner": "${i}"}}]},
          {"set": {"after": "${i}"}}
        ]}
      ]
    }''');
    final runner = FlowRunner(tester, flow);
    final report = await runner.run();
    expect(report.failed, 0,
        reason: report.steps
            .where((s) => s.error != null)
            .map((s) => s.error)
            .join('\n'));
    expect(runner.vars.get('outer'), '1');
    expect(runner.vars.get('inner'), '1');
    expect(runner.vars.get('after'), '1');
    expect(runner.vars.get('i'), isNull);
    expect(find.text('Count 1'), findsOneWidget);
  });

  testWidgets(
      'loading detection includes non-interactive indicators and ignores offstage ones',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
          body:
              Center(child: IgnorePointer(child: CircularProgressIndicator()))),
    ));
    expect(hasVisibleLoader(tester), isTrue);
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: Offstage(child: CircularProgressIndicator())),
    ));
    expect(hasVisibleLoader(tester), isFalse);
  });

  testWidgets('explicit data wait fails when a loader never completes',
      (tester) async {
    await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: CircularProgressIndicator())));
    final runner =
        FlowRunner(tester, UiFlow.parse('{"steps": [], "video": false}'));
    await expectLater(
        runner.waitForData(timeoutMs: 0, failOnTimeout: true), throwsException);
  });
}

class _Counter extends StatefulWidget {
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int count = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(children: [
          Text('Count $count'),
          ElevatedButton(
              onPressed: () => setState(() => count++),
              child: const Text('Increment')),
        ]),
      );
}
