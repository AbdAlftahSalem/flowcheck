import 'package:flowcheck/src/actions/registry.dart';
import 'package:flowcheck/src/model/flow.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FlowParser', () {
    test('reads a flow with steps, vars and settings', () {
      final f = FlowParser.parse({
        'name': 'login',
        'description': 'sign in',
        'vars': {'user': 'qa@example.com'},
        'settle_ms': 900,
        'steps': [
          {'tap': 'Sign in', 'note': 'open the form'},
          {'enter_text': {'into': 'Email', 'text': r'${user}'}},
        ],
      });
      expect(f.name, 'login');
      expect(f.vars['user'], 'qa@example.com');
      expect(f.steps, hasLength(2));
      expect(f.steps.first.action, 'tap');
      expect(f.steps.first.note, 'open the form');
      expect(f.settings.settleMs, 900);
    });

    test('a step with no action names the known ones', () {
      expect(
        () => FlowParser.parse({
          'steps': [
            {'press': 'OK'},
          ],
        }),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('known:'))),
      );
    });

    test('two actions in one step is an error', () {
      expect(
        () => FlowParser.parse({
          'steps': [
            {'tap': 'A', 'expect': 'B'},
          ],
        }),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('one action per step'))),
      );
    });

    test('steps must be a list', () {
      expect(() => FlowParser.parse({'steps': 'tap'}), throwsFormatException);
    });

    test('nested steps: repeat, if/then/else', () {
      final f = FlowParser.parse({
        'steps': [
          {
            'repeat': 3,
            'steps': [
              {'tap': 'Next'},
            ],
          },
          {
            'if': 'Welcome',
            'then': [
              {'tap': 'Skip'},
            ],
            'else': [
              {'log': 'no welcome'},
            ],
          },
        ],
      });
      expect(f.steps[0].children.single.action, 'tap');
      expect(f.steps[1].children.single.arg, 'Skip');
      expect(f.steps[1].elseChildren.single.action, 'log');
    });

    test('optional and timeout are read from the step', () {
      final s = FlowParser.parse({
        'steps': [
          {'expect': 'Saved', 'optional': true, 'timeout_ms': 3000},
        ],
      }).steps.single;
      expect(s.optional, isTrue);
      expect(s.timeoutMs, 3000);
    });

    test('every action the parser knows is registered, and the other way round', () {
      expect(FlowParser.actions.toSet(), ActionRegistry.names.toSet());
    });
  });

  group('FlowSettings', () {
    test('defaults', () {
      final s = FlowParser.parse({'steps': <Object>[]}).settings;
      expect(s.waitForData, isTrue);
      expect(s.showTaps, isTrue);
      expect(s.failOn, containsAll(['overflow', 'exception', 'image_error']));
      expect(s.missingPluginIsWarning, isFalse);
      expect(s.duplicateRequestMin, 2);
      expect(s.baseline, isNull);
      expect(s.visualThreshold, 0.5);
    });

    test('baseline: true uses the default folder; a string is the folder', () {
      expect(FlowParser.parse({'baseline': true, 'steps': <Object>[]}).settings.baseline, 'flowcheck/baseline');
      expect(FlowParser.parse({'baseline': 'golden', 'steps': <Object>[]}).settings.baseline, 'golden');
    });
  });

  group('CheckMatrix', () {
    test('reads sizes, text scales, themes and locales', () {
      final m = CheckMatrix.parse({
        'sizes': [
          [360, 640],
          [430, 932],
        ],
        'text_scales': [1.3],
        'themes': ['dark', 'neon'],
        'locales': ['ar', 'en_US'],
      });
      expect(m.sizes, [(360.0, 640.0), (430.0, 932.0)]);
      expect(m.textScales, [1.3]);
      expect(m.themes, ['dark'], reason: 'an unknown theme is ignored');
      expect(m.locales, ['ar', 'en_US']);
      expect(m.isEmpty, isFalse);
    });

    test('nothing set is empty', () {
      expect(CheckMatrix.parse({'check': 'screen'}).isEmpty, isTrue);
      expect(CheckMatrix.parse(null).isEmpty, isTrue);
    });
  });
}
