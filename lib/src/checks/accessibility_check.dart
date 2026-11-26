import 'package:flutter_test/flutter_test.dart';

import 'problem.dart';

/// Flutter's own accessibility guidelines, run on the screen as it is now:
///
///  * text_contrast      text that is too light for its background (WCAG 4.5:1, 3:1 for large text)
///  * unlabeled_button   something tappable a screen reader cannot name (an icon with no tooltip)
///  * small_tap_target   handled by the tap target check, so not repeated here
///
/// Turned on per step with {"check": "screen", "accessibility": true} or for the
/// whole flow with "accessibility": true.
class AccessibilityCheck {
  static Future<List<Problem>> run(WidgetTester tester) async {
    final handle = tester.ensureSemantics();
    final out = <Problem>[];
    try {
      await tester.pump();
      final checks = <(String, AccessibilityGuideline)>[
        ('text_contrast', textContrastGuideline),
        ('unlabeled_button', labeledTapTargetGuideline),
      ];
      for (final (kind, g) in checks) {
        final Evaluation e = await g.evaluate(tester);
        if (e.passed) continue;
        final before = out.length;
        // One problem per widget: a line naming the node, then its details.
        String? current;
        void flush() {
          if (current != null) out.add(Problem(kind, current!));
          current = null;
        }

        for (final line in (e.reason ?? '').split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty)) {
          if (line.contains('Rect.fromLTRB')) {
            flush();
            current = _short(line);
          } else if (line.startsWith('Expected contrast ratio') && current != null) {
            final m = RegExp(r'at least ([\d.]+) but found ([\d.]+)').firstMatch(line);
            current = '$current: contrast ${m?.group(2) ?? '?'}:1, needs ${m?.group(1) ?? '4.5'}:1';
          }
        }
        flush();
        if (out.length == before && !e.passed) out.add(Problem(kind, (e.reason ?? kind).split('\n').first));
      }
    } finally {
      handle.dispose();
    }
    return out;
  }

  /// The guideline's lines name a SemanticsNode with every flag; keep what a
  /// person needs: the label and where it is.
  static String _short(String line) {
    final label = RegExp(r'label: "([^"]*)"').firstMatch(line)?.group(1);
    final rect = RegExp(r'Rect\.fromLTRB\(([^)]*)\)').firstMatch(line)?.group(1);
    final parts = [
      if (label != null && label.isNotEmpty) '"$label"' else 'no label',
      if (rect != null) 'at (${rect.split(',').map((n) => double.tryParse(n.trim())?.round() ?? n.trim()).join(', ')})',
    ];
    return parts.isEmpty || (label == null && rect == null) ? (line.length > 160 ? '${line.substring(0, 160)}…' : line) : parts.join(' ');
  }
}
