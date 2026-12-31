import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flowcheck/src/checks/error_collector.dart';

/// The widget an overflow is reported against, as a run really sees it.
void main() {
  testWidgets('a real RenderFlex overflow names the Row that overflowed', (tester) async {
    final details = await _overflowDetails(tester, Axis.horizontal);
    final p = ErrorCollector.classify(details);
    expect(p.kind, 'overflow');
    expect(p.message, startsWith('A RenderFlex overflowed by'));
    expect(p.widget, 'Row');
  });

  testWidgets('a Column that overflows is named Column, not a word from the hints', (tester) async {
    final details = await _overflowDetails(tester, Axis.vertical);
    final p = ErrorCollector.classify(details);
    expect(p.kind, 'overflow');
    expect(p.widget, 'Column');
  });

  test('the rewritten shape Flutter prints on a device still names the widget', () {
    // What dumpErrorToConsole leaves behind: the creator becomes this block.
    final d = FlutterErrorDetails(
      exception: FlutterError('A RenderFlex overflowed by 24 pixels on the right.'),
      library: 'rendering library',
      informationCollector: () => <DiagnosticsNode>[
        ErrorDescription('The overflowing RenderFlex has an orientation of Axis.horizontal.'),
        DiagnosticsBlock(
          name: 'The relevant error-causing widget was',
          children: <DiagnosticsNode>[
            ErrorDescription('Row Row:file:///home/me/store/lib/cart_bar.dart:42:18'),
          ],
        ),
        ErrorDescription('The specific RenderFlex in question is: RenderFlex#c9491 OVERFLOWING:'),
      ],
    );
    expect(ErrorCollector.classify(d).widget, 'Row');
  });

  test('an overflow with no creator info reports no widget instead of a stray word', () {
    final d = FlutterErrorDetails(
      exception: FlutterError('A RenderFlex overflowed by 24 pixels on the right.'),
      library: 'rendering library',
      informationCollector: () => <DiagnosticsNode>[
        ErrorDescription('The overflowing RenderFlex has an orientation of Axis.horizontal.'),
        ErrorHint('Consider applying a flex factor (e.g. using an Expanded widget)'),
      ],
    );
    expect(ErrorCollector.classify(d).widget, isNull);
  });
}

/// Runs a real layout that overflows and hands back the details Flutter built.
Future<FlutterErrorDetails> _overflowDetails(WidgetTester tester, Axis axis) async {
  final seen = <FlutterErrorDetails>[];
  final previous = FlutterError.onError;
  FlutterError.onError = seen.add;
  const tooBig = 1000.0;
  final children = <Widget>[
    const SizedBox(width: tooBig, height: tooBig),
    const SizedBox(width: tooBig, height: tooBig),
  ];
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: axis == Axis.horizontal ? Row(children: children) : Column(children: children),
    ),
  ));
  FlutterError.onError = previous;
  expect(seen, isNotEmpty, reason: 'the layout should have overflowed');
  return seen.first;
}
