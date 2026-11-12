import 'package:flowcheck/src/engine/vars.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Vars', () {
    test('replaces placeholders', () {
      final v = Vars({'name': 'Abd'});
      expect(v.resolve(r'Hello ${name}!'), 'Hello Abd!');
    });

    test('set adds a value later steps can use', () {
      final v = Vars({})..set('code', '1234');
      expect(v.resolve(r'code: ${code}'), 'code: 1234');
    });

    test('an unknown placeholder names itself', () {
      expect(() => Vars({}).resolve(r'${missing}'), throwsA(predicate((e) => '$e'.contains('missing'))));
    });

    test('resolves inside lists and maps', () {
      final v = Vars({'x': '7'});
      expect(v.resolveDeep({
        'a': [r'${x}', 1],
        'b': {'c': r'n=${x}'},
      }), {
        'a': ['7', 1],
        'b': {'c': 'n=7'},
      });
    });

    test('env values are secret (hidden in the report)', () {
      expect(Vars.isSecret(r'${env.PASSWORD}'), isTrue);
      expect(Vars.isSecret(r'$env:PASSWORD'), isTrue);
      expect(Vars.isSecret('plain'), isFalse);
    });

    test('a missing env variable is a clear error', () {
      expect(() => Vars({}).resolve(r'${env.FLOWCHECK_SURELY_NOT_SET_42}'),
          throwsA(predicate((e) => '$e'.contains('FLOWCHECK_SURELY_NOT_SET_42'))));
    });
  });
}
