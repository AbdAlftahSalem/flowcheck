import 'package:flowcheck/flowcheck.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('loader_types is empty by default', () {
    final flow = UiFlow.parse('{"name": "a", "steps": [{"wait": 10}]}');
    expect(flow.settings.loaderTypes, isEmpty);
  });

  test('loader_types lists the app\'s own loader widget types', () {
    final flow = UiFlow.parse('{"name": "a", "loader_types": ["SkeletonList", "Shimmer"], "steps": [{"wait": 10}]}');
    expect(flow.settings.loaderTypes, {'SkeletonList', 'Shimmer'});
  });
}
