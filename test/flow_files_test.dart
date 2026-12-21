import 'dart:convert';
import 'dart:io';

import 'package:flowcheck/src/cli/flow_files.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('includes resolve fixtures relative to the included file', () {
    final dir = Directory.systemTemp.createTempSync('flowcheck_include_');
    addTearDown(() => dir.deleteSync(recursive: true));
    File('${dir.path}/main.json').writeAsStringSync(
        '{"name":"main","steps":[{"include":"nested/part.json"}]}');
    File('${dir.path}/nested/part.json')
      ..createSync(recursive: true)
      ..writeAsStringSync('{"steps":[{"set_device":{"image":"photo.jpg"}}]}');
    File('${dir.path}/nested/photo.jpg').writeAsBytesSync([1, 2, 3]);
    final json = jsonDecode(FlowFiles.load('${dir.path}/main.json')) as Map;
    expect(json['steps'][0]['set_device']['image']['base64'], 'AQID');
  });

  test('include cycles using relative aliases are rejected', () {
    final dir = Directory.systemTemp.createTempSync('flowcheck_cycle_');
    addTearDown(() => dir.deleteSync(recursive: true));
    Directory('${dir.path}/nested').createSync();
    File('${dir.path}/main.json')
        .writeAsStringSync('{"steps":[{"include":"nested/../main.json"}]}');
    expect(
        () => FlowFiles.load('${dir.path}/main.json'), throwsFormatException);
  });
}
