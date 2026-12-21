import 'dart:convert';
import 'dart:io';

/// ${name} placeholders in step values.
///
///   ${name}          a flow var or one set with {"set": {"name": "value"}}
///   ${env.NAME}      an environment variable (keep passwords out of the file)
///   ${i}             the current repeat index (0-based)
class Vars {
  Vars(Map<String, String> initial) : _values = {...initial};

  final Map<String, String> _values;

  void set(String k, String v) => _values[k] = v;
  String? get(String k) => _values[k];

  void restore(String k, String? value) {
    if (value == null) {
      _values.remove(k);
    } else {
      _values[k] = value;
    }
  }

  static final _re = RegExp(r'\$\{([A-Za-z0-9_.]+)\}');

  /// Replaces every placeholder; an unknown one is an error naming it.
  String resolve(String s) {
    // Older flow files wrote "$env:NAME" for a whole value.
    if (s.startsWith(r'$env:')) return _env(s.substring(5));
    return s.replaceAllMapped(_re, (m) {
      final k = m.group(1)!;
      if (k.startsWith('env.')) return _env(k.substring(4));
      final v = _values[k];
      if (v == null) throw Exception('unknown variable \${$k}');
      return v;
    });
  }

  /// Does this value come from the environment (so the report hides it)?
  static bool isSecret(String s) =>
      s.startsWith(r'$env:') || s.contains(r'${env.');

  /// Resolves placeholders in every string inside a JSON value.
  Object? resolveDeep(Object? v) {
    if (v is String) return resolve(v);
    if (v is List) return [for (final x in v) resolveDeep(x)];
    if (v is Map)
      return {for (final e in v.entries) e.key: resolveDeep(e.value)};
    return v;
  }

  String _env(String name) {
    // Devices do not inherit the host process environment. The CLI forwards
    // referenced variables in a single compile-time define.
    const encoded = String.fromEnvironment('FLOWCHECK_ENV_B64');
    final forwarded = encoded.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(utf8.decode(base64Decode(encoded)))
            as Map<String, dynamic>;
    final v = forwarded[name] as String? ?? Platform.environment[name];
    if (v == null || v.isEmpty)
      throw Exception('environment variable $name is not set');
    return v;
  }
}
