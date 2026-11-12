import 'package:flowcheck/src/model/target.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Target', () {
    test('a string is the visible text', () {
      final t = Target.parse('Sign in');
      expect(t.text, 'Sign in');
      expect(t.words, 'Sign in');
    });

    test('an object reads every way to find a widget', () {
      final t = Target.parse({'key': 'login_btn', 'label': 'Back', 'type': 'FloatingActionButton', 'icon': 'add', 'index': 2});
      expect(t.key, 'login_btn');
      expect(t.label, 'Back');
      expect(t.type, 'FloatingActionButton');
      expect(t.icon, 'add');
      expect(t.index, 2);
    });

    test('null is none, and none is empty', () {
      expect(Target.parse(null).isEmpty, isTrue);
    });

    test('anything else is an error', () {
      expect(() => Target.parse(42), throwsFormatException);
    });

    test('toString is readable', () {
      expect(Target.parse({'text_contains': 'Sign', 'index': 1}).toString(), '~"Sign" #1');
    });
  });
}
