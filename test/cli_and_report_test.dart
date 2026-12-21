import 'dart:convert';
import 'dart:io';

import 'package:flowcheck/src/checks/problem.dart';
import 'package:flowcheck/src/cli/commands/command.dart';
import 'package:flowcheck/src/cli/commands/schema_command.dart';
import 'package:flowcheck/src/cli/flow_files.dart';
import 'package:flowcheck/src/model/flow.dart';
import 'package:flowcheck/src/report/flow_report.dart';
import 'package:flowcheck/src/report/html_writer.dart';
import 'package:flowcheck/src/report/junit_writer.dart';
import 'package:flowcheck/src/report/step_result.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SchemaCommand', () {
    test('produces valid JSON covering every FlowParser action and v0.4 setting', () {
      final decoded = jsonDecode(SchemaCommand.schema()) as Map<String, dynamic>;
      expect(decoded[r'$schema'], contains('json-schema.org'));
      expect(decoded['required'], containsAll(['name', 'steps']));

      final defs = decoded['definitions'] as Map<String, dynamic>;
      final anyOf = ((defs['step'] as Map)['anyOf'] as List).cast<Map<String, dynamic>>();
      final schemaActions = {
        for (final item in anyOf) (item['required'] as List).first as String,
      };
      for (final action in FlowParser.actions) {
        expect(schemaActions, contains(action), reason: 'schema missing action "$action"');
      }
      expect(schemaActions, contains('include'));

      final props = decoded['properties'] as Map<String, dynamic>;
      for (final setting in [
        'window',
        'loader_types',
        'tappable_types',
        'page_types',
        'baseline',
        'update_baseline',
        'visual_threshold',
        'accessibility',
        'missing_plugin_is_warning',
        'duplicate_request_min',
        'wait_for_data',
        'data_timeout_ms',
        'show_taps',
        'device',
        'fail_on',
        'check_matrix',
        'explore_deny',
      ]) {
        expect(props, contains(setting), reason: 'schema missing setting "$setting"');
      }

      final devProps = ((props['device'] as Map)['properties'] as Map<String, dynamic>);
      expect(devProps.keys, containsAll(['permissions', 'image', 'audio', 'location', 'channels']));

      final failEnum = (((props['fail_on'] as Map)['items'] as Map)['enum'] as List);
      expect(failEnum, containsAll(['overflow', 'visual_change', 'text_contrast', 'unlabeled_button']));
    });
  });

  group('Args', () {
    test('parses flags, repeatable options, short flags, equals syntax and positionals', () {
      final a = Args(
        ['flowcheck/a.json', '-d', 'emulator-5554', '--dart-define=A=1', '--dart-define', 'B=2', '--pick', '--chain'],
        flags: {'pick', 'chain'},
        options: {'device', 'dart-define'},
        short: {'-d': 'device'},
      );
      expect(a.positional, ['flowcheck/a.json']);
      expect(a.option('device'), 'emulator-5554');
      expect(a.all('dart-define'), ['A=1', 'B=2']);
      expect(a.flag('pick'), isTrue);
      expect(a.flag('chain'), isTrue);
      expect(() => Args(['--nope']), throwsA(isA<UsageException>()));
    });
  });

  group('FlowFiles', () {
    test('expands includes and catches include cycles', () {
      final tmp = Directory.systemTemp.createTempSync('flowcheck_inc_');
      addTearDown(() => tmp.deleteSync(recursive: true));

      File('${tmp.path}/_login.json').writeAsStringSync(jsonEncode({
        'steps': [
          {'tap': 'Sign in'},
        ],
      }));
      final mainFile = File('${tmp.path}/main.json')
        ..writeAsStringSync(jsonEncode({
          'name': 'with include',
          'steps': [
            {'include': '_login.json'},
            {'expect': 'Home'},
          ],
        }));

      final flow = UiFlow.parse(FlowFiles.load(mainFile.path));
      expect(flow.steps.map((s) => s.action).toList(), ['tap', 'expect']);

      File('${tmp.path}/a.json').writeAsStringSync(jsonEncode({'name': 'a', 'steps': [{'include': 'b.json'}]}));
      File('${tmp.path}/b.json').writeAsStringSync(jsonEncode({'name': 'b', 'steps': [{'include': 'a.json'}]}));
      expect(() => FlowFiles.load('${tmp.path}/a.json'), throwsA(isA<FormatException>()));
    });
  });

  group('HtmlWriter & JunitWriter', () {
    FlowReport sampleReport() {
      final r = FlowReport('checkout <beta>', description: 'offline & a11y');
      final s1 = StepResult(path: '1', description: 'go offline', action: 'network')
        ..ms = 120
        ..network.add({'method': 'GET', 'path': '/api/orders', 'at': 12, 'ms': 50, 'offline': true})
        ..visualChange = 0.25
        ..settle();
      final s2 = StepResult(path: '2', description: 'check screen', action: 'check')
        ..ms = 340
        ..problems.add(Problem('text_contrast', 'contrast 2.1:1, needs 4.5:1'))
        ..settle();
      final s3 = StepResult(path: '3', description: 'tap pay', action: 'tap')
        ..ms = 500
        ..status = 'fail'
        ..error = 'not found <Pay>';
      r.steps.addAll([s1, s2, s3]);
      r.finished = r.started.add(const Duration(seconds: 1));
      return r;
    }

    test('HtmlWriter renders offline status, visual diff, problems and escaped text', () {
      final html = toHtml(sampleReport());
      expect(html, contains('checkout &lt;beta&gt;'));
      expect(html, contains('FAILED'));
      expect(html, contains('<tr class="bad">'));
      expect(html, contains('<td>offline</td>'));
      expect(html, contains('0.25% vs baseline'));
      expect(html, contains('text_contrast'));
      expect(html, contains('not found &lt;Pay&gt;'));
    });

    test('JunitWriter emits valid XML from both FlowReport and JSON map', () {
      final r = sampleReport();
      final xml1 = toJUnit([r]);
      final xml2 = junitFromJson([r.toJson()]);
      for (final xml in [xml1, xml2]) {
        expect(xml, startsWith('<?xml version="1.0" encoding="UTF-8"?>'));
        expect(xml, contains('name="checkout &lt;beta&gt;"'));
        expect(xml, contains('tests="3" failures="1" skipped="0"'));
        expect(xml, contains('<failure message="not found &lt;Pay&gt;"/>'));
        expect(xml, contains('text_contrast: contrast 2.1:1, needs 4.5:1'));
      }
    });
  });
}
