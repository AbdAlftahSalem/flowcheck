import 'package:flowcheck/src/checks/accessibility_check.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('finds light text and an icon button with no label', (t) async {
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        backgroundColor: Colors.white,
        body: Column(children: [
          const Text('Barely visible', style: TextStyle(color: Color(0xFFDDDDDD), fontSize: 14)),
          IconButton(onPressed: () {}, icon: const Icon(Icons.share)),
        ]),
      ),
    ));
    final found = await AccessibilityCheck.run(t);
    final kinds = found.map((p) => p.kind).toSet();
    expect(kinds, contains('text_contrast'));
    expect(kinds, contains('unlabeled_button'));
  });

  testWidgets('a clean screen has nothing to report', (t) async {
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        backgroundColor: Colors.white,
        body: Column(children: [
          const Text('Easy to read', style: TextStyle(color: Colors.black)),
          IconButton(onPressed: () {}, tooltip: 'Share', icon: const Icon(Icons.share)),
        ]),
      ),
    ));
    expect(await AccessibilityCheck.run(t), isEmpty);
  });
}
