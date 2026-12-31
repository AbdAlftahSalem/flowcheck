import 'dart:convert';

import 'package:flutter/material.dart' show Icons;
import 'package:flutter_test/flutter_test.dart';

import 'package:flowcheck/src/capture/baseline.dart';
import 'package:flowcheck/src/model/flow.dart';
import 'package:flowcheck/src/engine/icon_lookup.dart';
import 'package:flowcheck/src/model/icon_names.dart';

String flowJson(List<Object?> steps, [Map<String, Object?> extra = const {}]) =>
    jsonEncode({'name': 't', 'steps': steps, ...extra});

Matcher failsWith(List<String> parts) => throwsA(isA<FormatException>().having(
      (e) => e.message,
      'message',
      allOf([for (final p in parts) contains(p)]),
    ));

void main() {
  group('unknown keys are rejected, not ignored', () {
    test('a misspelled step key names the key and suggests the real one', () {
      expect(
        () => UiFlow.parse(flowJson([
          {'tap': 'Save', 'timout_ms': 3000},
        ])),
        failsWith(['steps[0]', 'timout_ms', 'did you mean "timeout_ms"?']),
      );
    });

    test('a misspelled flow setting is an error', () {
      expect(
        () => UiFlow.parse(flowJson([
          {'tap': 'Save'},
        ], {'failon': ['overflow']})),
        failsWith(['the flow', 'failon', 'did you mean "fail_on"?']),
      );
    });

    test('a misspelled target key is an error', () {
      expect(
        () => UiFlow.parse(flowJson([
          {'tap': {'texts': 'Save'}},
        ])),
        failsWith(['steps[0]: tap', 'texts']),
      );
    });

    test('keys are case-sensitive and say so', () {
      expect(
        () => UiFlow.parse(flowJson([
          {'tap': 'Save', 'Optional': true},
        ])),
        failsWith(['Optional', 'case-sensitive', '"optional"']),
      );
    });
  });

  group('a wrong type is a readable error, not a crash', () {
    test('quoted number in a step', () {
      expect(
        () => UiFlow.parse(flowJson([
          {'tap': 'Save', 'timeout_ms': '3000'},
        ])),
        failsWith(['"timeout_ms" must be a number', 'text', 'without quotes']),
      );
    });

    test('quoted number in a flow setting', () {
      expect(
        () => UiFlow.parse(flowJson([
          {'tap': 'Save'},
        ], {'settle_ms': '600'})),
        failsWith(['"settle_ms" must be a number']),
      );
    });

    test('a description that is not text', () {
      expect(
        () => UiFlow.parse(flowJson([
          {'tap': 'Save'},
        ], {'description': 5})),
        failsWith(['"description" must be text']),
      );
    });

    test('check_matrix sizes that are not numbers', () {
      expect(
        () => UiFlow.parse(flowJson([
          {'check': 'screen'},
        ], {'check_matrix': {'sizes': [['360', '640']]}})),
        failsWith(['check_matrix.sizes', 'must be a number']),
      );
    });

    test('a window that is not a size', () {
      expect(
        () => UiFlow.parse(flowJson([
          {'tap': 'Save'},
        ], {'window': 'big'})),
        failsWith(['"window" must be']),
      );
    });
  });

  group('icons', () {
    test('an unknown icon fails in validate, with the supported names', () {
      expect(
        () => UiFlow.parse(flowJson([
          {'tap': {'icon': 'sav'}},
        ])),
        failsWith(['unknown icon "sav"', 'did you mean "save"?', 'supported icons:']),
      );
    });

    test('every listed icon name resolves to a real icon', () {
      for (final name in flowcheckIconNames) {
        expect(iconByName(name), isNotNull, reason: name);
      }
    });

    test('the parser names and the icon map never drift apart', () {
      expect(iconLookupNames, flowcheckIconNames);
    });

    test('the old name "camera" still works', () {
      expect(UiFlow.parse(flowJson([
        {'tap': {'icon': 'camera'}},
      ])).steps, hasLength(1));
      expect(iconByName('camera'), Icons.camera_alt);
    });
  });

  group('valid flows still parse', () {
    test('every documented extra key is accepted', () {
      final flow = UiFlow.parse(flowJson([
        {'tap': 'Save', 'note': 'press save', 'timeout_ms': 5000, 'optional': true},
        {'double_tap': {'key': 'photo', 'index': 1}},
        {'long_press': 'Item 1'},
        {'enter_text': 'Name', 'value': 'Ali', 'submit': true},
        {'clear_text': 'Name'},
        {'dismiss_keyboard': true},
        {'expect': 'Saved'},
        {'expect_value': 'Email', 'value': 'qa@example.com'},
        {'expect_gone': {'type': 'CircularProgressIndicator'}},
        {'expect_count': {'type': 'Card'}, 'min': 1, 'max': 3},
        {'wait': 1500},
        {'wait_until': 'idle', 'ignore_types': ['Skeleton']},
        {'scroll': 'down', 'by': 600, 'within': 'list'},
        {'scroll_until': 'Settings', 'max_scrolls': 5},
        {'swipe': {'text': 'Card'}, 'direction': 'right', 'distance': 200},
        {'drag': 'Slider', 'by': [120, 0]},
        {'pull_to_refresh': true, 'within': 'list'},
        {'back': true},
        {'check': 'screen', 'sizes': [[360, 640]], 'text_scales': [1.3], 'themes': ['dark'], 'locales': ['ar'], 'accessibility': true},
        {'screenshot': 'cart'},
        {'explore': 'screen', 'max': 20, 'deny': ['Pay'], 'include_tabs': true},
        {'set': {'farm': 'Farm 1'}},
        {'repeat': 2, 'steps': [{'tap': 'Next'}]},
        {'if': 'Allow', 'then': [{'tap': 'Allow'}], 'else': [{'back': true}]},
        {'log': 'done'},
        {'network': 'slow', 'delay_ms': 3000, 'only': '/orders'},
        {'set_device': {'permissions': {'camera': 'deny'}, 'location': {'lat': 1, 'lng': 2}}},
      ]));
      expect(flow.steps, hasLength(27));
    });

    test('flow settings and device settings parse', () {
      final flow = UiFlow.parse(flowJson([
        {'tap': 'Save'},
      ], {
        'description': 'sign in',
        'vars': {'email': 'a@b.c'},
        'settle_ms': 500,
        'timeout_ms': 25000,
        'device_mode': 'simulated',
        'checks': {'small_tap_target': false},
        'check_every_step': false,
        'video': false,
        'window': {'width': 390, 'height': 844, 'dpr': 3},
        'loader_types': ['Skeleton'],
        'tappable_types': ['MyButton'],
        'page_types': ['MyPage'],
        'wait_for_data': false,
        'data_timeout_ms': 9000,
        'missing_plugin_is_warning': true,
        'duplicate_request_min': 3,
        'baseline': true,
        'update_baseline': false,
        'visual_threshold': 1.5,
        'accessibility': true,
        'device': {'image': 'cancel'},
        'show_taps': false,
        'slow_step_ms': 4000,
        'fail_on': ['overflow'],
        'check_matrix': {'sizes': [[360, 640]], 'themes': ['dark']},
        'explore_deny': ['Pay'],
      }));
      expect(flow.description, 'sign in');
      expect(flow.settings.settleMs, 500);
      expect(flow.settings.baseline, 'flowcheck/baseline');
    });
  });

  group('baseline file names', () {
    test('a long description is cut to 40 characters', () {
      final description = 'خطوة طويلة جدا للاختبار ' * 4;
      final cleaned =
          description.replaceAll(RegExp(r'[^A-Za-z0-9\u0600-\u06FF]+'), '_');
      final short = String.fromCharCodes(cleaned.runes.take(40));
      expect(Baseline.keyFor('1.2', description), '1-2_$short');
    });
  });
}
