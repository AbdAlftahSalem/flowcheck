import 'dart:convert';
import 'dart:io';

import '../model/flow.dart';

/// Reads a flow file, expanding {"include": "other.json"} steps (paths are relative
/// to the file that includes them), and checks it parses.
class FlowFiles {
  static String load(String path) {
    final f = File(path);
    if (!f.existsSync()) throw FormatException('flow file not found: $path');
    final Object? json;
    try {
      json = jsonDecode(f.readAsStringSync());
    } on FormatException catch (e) {
      throw FormatException('$path is not valid JSON: ${e.message}');
    }
    if (json is! Map<String, dynamic>)
      throw FormatException(
          '$path: the top level must be an object with "name" and "steps"');
    json['steps'] =
        _expand(json['steps'], f.parent.path, {f.resolveSymbolicLinksSync()});
    // Fixture images travel inside the flow, so a phone run has them too.
    _inlineImages(json, f.parent.path);
    final out = jsonEncode(json);
    try {
      UiFlow.parse(out);
    } on FormatException catch (e) {
      throw FormatException('$path: ${e.message}');
    }
    return out;
  }

  static void _inlineImages(Object? node, String dir) {
    if (node is List) {
      for (final n in node) {
        _inlineImages(n, dir);
      }
      return;
    }
    if (node is! Map) return;
    for (final key in ['device', 'set_device']) {
      final d = node[key];
      if (d is Map && d['image'] is String && d['image'] != 'cancel') {
        final rel = d['image'] as String;
        final file = [File('$dir/$rel'), File(rel)].firstWhere(
            (x) => x.existsSync(),
            orElse: () => throw FormatException(
                'device image not found: $rel (looked next to the flow and in the project)'));
        d['image'] = {
          'base64': base64Encode(file.readAsBytesSync()),
          'name': rel
        };
      }
      if (d is Map && d['audio'] is String) {
        final rel = d['audio'] as String;
        final file = [File('$dir/$rel'), File(rel)].firstWhere(
            (x) => x.existsSync(),
            orElse: () => throw FormatException(
                'device audio not found: $rel (looked next to the flow and in the project)'));
        d['audio'] = {
          'base64': base64Encode(file.readAsBytesSync()),
          'name': rel
        };
      }
    }
    for (final v in node.values) {
      if (v is List || v is Map) _inlineImages(v, dir);
    }
  }

  static List<Object?> _expand(Object? steps, String dir, Set<String> seen) {
    if (steps is! List) throw const FormatException('"steps" must be a list');
    final out = <Object?>[];
    for (final s in steps) {
      if (s is Map && s.containsKey('include')) {
        final file = File('$dir/${s['include']}');
        if (!file.existsSync())
          throw FormatException('included flow not found: ${file.path}');
        final p = file.resolveSymbolicLinksSync();
        if (seen.contains(p))
          throw FormatException('include loop: ${s['include']}');
        final Object? inc;
        try {
          inc = jsonDecode(file.readAsStringSync());
        } on FormatException catch (e) {
          throw FormatException('$p is not valid JSON: ${e.message}');
        }
        // Fixtures in an included flow are relative to that flow.
        _inlineImages(inc, file.parent.path);
        final incSteps = inc is Map ? inc['steps'] : inc;
        out.addAll(_expand(incSteps, file.parent.path, {...seen, p}));
      } else if (s is Map &&
          (s['steps'] is List || s['then'] is List || s['else'] is List)) {
        final m = Map<String, dynamic>.from(s);
        for (final k in ['steps', 'then', 'else']) {
          if (m[k] is List) m[k] = _expand(m[k], dir, seen);
        }
        out.add(m);
      } else {
        out.add(s);
      }
    }
    return out;
  }
}
