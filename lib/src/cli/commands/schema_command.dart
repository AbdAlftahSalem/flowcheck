import 'dart:convert';
import 'dart:io';

import 'command.dart';

/// A JSON Schema for flow files, so editors autocomplete actions and fields.
class SchemaCommand implements CliCommand {
  @override
  String get name => 'schema';
  @override
  String get summary => 'print the JSON schema for flow files';
  @override
  String get usage => 'usage: dart run flowcheck schema > flowcheck/flowcheck.schema.json';

  @override
  Future<int> run(List<String> args) async {
    stdout.writeln(schema());
    return 0;
  }

  static String schema() {
    final target = {
      'description': 'A widget: its visible text, or an object',
      'oneOf': [
        {'type': 'string'},
        {
          'type': 'object',
          'properties': {
            'key': {'type': 'string', 'description': "ValueKey<String>('...')"},
            'text': {'type': 'string'},
            'text_contains': {'type': 'string'},
            'label': {'type': 'string', 'description': 'semantics label or tooltip'},
            'type': {'type': 'string', 'description': 'widget type, e.g. SnackBar'},
            'icon': {'type': 'string', 'description': 'Material icon name, e.g. add'},
            'index': {'type': 'integer', 'minimum': 0},
          },
          'additionalProperties': false,
        },
      ],
    };
    Map<String, dynamic> act(String name, Object value, String doc, [Map<String, dynamic> extra = const {}]) => {
          'type': 'object',
          'description': doc,
          'required': [name],
          'properties': {name: value, 'note': {'type': 'string'}, 'optional': {'type': 'boolean'}, 'timeout_ms': {'type': 'integer'}, ...extra},
        };
    final step = <String, dynamic>{
      'anyOf': [
        act('tap', target, 'Tap a widget (or "x"/"y" for a point)', {'x': {'type': 'number'}, 'y': {'type': 'number'}}),
        act('double_tap', target, 'Double tap'),
        act('long_press', target, 'Long press'),
        act('enter_text', target, 'Type into the field found by its label, hint or key', {'value': {'type': 'string'}, 'submit': {'type': 'boolean'}}),
        act('clear_text', target, 'Empty a field'),
        act('dismiss_keyboard', true, 'Hide the keyboard'),
        act('expect', target, 'Wait until it is on screen'),
        act('expect_gone', target, 'Wait until it is gone'),
        act('expect_count', target, 'Count matches', {'count': {'type': 'integer'}, 'min': {'type': 'integer'}, 'max': {'type': 'integer'}}),
        act('wait', {'type': 'integer'}, 'Wait ms'),
        act('wait_until', {'enum': ['idle', 'network', 'data']}, 'Wait until no loader is on screen (idle) or no API request is open (network/data)'),
        act('scroll', {'enum': ['down', 'up', 'left', 'right']}, 'Scroll the page', {'by': {'type': 'number'}}),
        act('scroll_until', target, 'Scroll until it shows', {'max_scrolls': {'type': 'integer'}}),
        act('swipe', {}, 'Swipe left/right/up/down', {'direction': {'enum': ['left', 'right', 'up', 'down']}, 'distance': {'type': 'number'}}),
        act('drag', target, 'Drag a widget', {'by': {'type': 'array', 'items': {'type': 'number'}, 'minItems': 2, 'maxItems': 2}}),
        act('pull_to_refresh', true, 'Pull down to refresh'),
        act('back', true, 'System back'),
        act('check', {'enum': ['screen']}, 'Check the screen (optionally at more sizes / text scales)', {
          'sizes': {'type': 'array', 'items': {'type': 'array', 'items': {'type': 'number'}, 'minItems': 2, 'maxItems': 2}},
          'text_scales': {'type': 'array', 'items': {'type': 'number'}},
        }),
        act('screenshot', {'type': 'string'}, 'A named screenshot'),
        act('set_device', {'type': 'object'}, 'Change what the fake phone answers from here on (e.g. deny the camera)'),
        act('explore', {'enum': ['screen']}, 'Tap every button on this screen and check what opens', {'max': {'type': 'integer'}, 'deny': {'type': 'array', 'items': {'type': 'string'}}}),
        act('set', {'type': 'object'}, 'Set variables'),
        act('repeat', {'type': 'integer'}, 'Repeat steps', {'steps': {r'$ref': '#/definitions/steps'}}),
        act('if', target, 'Run steps if it is on screen', {'then': {r'$ref': '#/definitions/steps'}, 'else': {r'$ref': '#/definitions/steps'}}),
        act('log', {'type': 'string'}, 'A line in the report'),
        act('include', {'type': 'string'}, 'Insert the steps of another flow file'),
      ],
    };
    return const JsonEncoder.withIndent('  ').convert({
      r'$schema': 'http://json-schema.org/draft-07/schema#',
      'title': 'flowcheck flow',
      'type': 'object',
      'required': ['name', 'steps'],
      'definitions': {
        'step': step,
        'steps': {'type': 'array', 'items': {r'$ref': '#/definitions/step'}},
      },
      'properties': {
        r'$schema': {'type': 'string'},
        'name': {'type': 'string'},
        'description': {'type': 'string'},
        'vars': {'type': 'object', 'additionalProperties': {'type': 'string'}},
        'settle_ms': {'type': 'integer'},
        'timeout_ms': {'type': 'integer'},
        'check_every_step': {'type': 'boolean'},
        'video': {'type': 'boolean'},
        'window': {'description': 'logical window size for headless/desktop runs: [390, 844] or {"width": 390, "height": 844, "dpr": 3}'},
        'loader_types': {'type': 'array', 'items': {'type': 'string'}, 'description': 'widget types of your own loaders (e.g. ["SkeletonList"]) that wait_for_data and wait_until idle should wait for'},
        'tappable_types': {'type': 'array', 'items': {'type': 'string'}, 'description': 'widget types explore should treat as buttons (your own tappable widgets)'},
        'page_types': {'type': 'array', 'items': {'type': 'string'}, 'description': 'widget types that mark a page for explore, besides Scaffold and CupertinoPageScaffold'},
        'wait_for_data': {'type': 'boolean', 'description': 'after every action wait for API requests and loaders (default true)'},
        'data_timeout_ms': {'type': 'integer'},
        'device': {
          'type': 'object',
          'description': 'What the fake phone answers: camera/gallery image, permissions, location, any plugin channel',
          'properties': {
            'permissions': {'oneOf': [
              {'enum': ['grant', 'deny', 'deny_forever']},
              {'type': 'object', 'additionalProperties': {'enum': ['grant', 'deny', 'deny_forever', 'limited', 'restricted']}},
            ]},
            'image': {'type': 'string', 'description': 'image file the camera and gallery return, or "cancel"'},
            'location': {'type': 'object', 'properties': {'lat': {'type': 'number'}, 'lng': {'type': 'number'}}, 'required': ['lat', 'lng']},
            'channels': {'type': 'object', 'additionalProperties': {'type': 'object'}},
          },
        },
        'show_taps': {'type': 'boolean', 'description': 'blue ring on the device where each tap lands'},
        'slow_step_ms': {'type': 'integer'},
        'fail_on': {'type': 'array', 'items': {'enum': ['overflow', 'exception', 'image_error', 'image_missing', 'clipped_text', 'small_tap_target', 'slow_step', 'slow_data', 'missing_plugin', 'api_error', 'duplicate_request']}},
        'check_matrix': {'type': 'object'},
        'explore_deny': {'type': 'array', 'items': {'type': 'string'}},
        'steps': {r'$ref': '#/definitions/steps'},
      },
    });
  }
}
