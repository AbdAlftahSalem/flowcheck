class UsageException implements Exception {
  UsageException(this.message);
  final String message;
}

abstract class CliCommand {
  String get name;
  String get summary;
  String get usage;
  Future<int> run(List<String> args);
}

/// Tiny argument reader: --flag, --name value, --name=value, and positionals.
class Args {
  Args(List<String> raw, {Set<String> flags = const {}, Set<String> options = const {}, Map<String, String> short = const {}}) {
    for (var i = 0; i < raw.length; i++) {
      var a = raw[i];
      if (short.containsKey(a)) a = '--${short[a]}';
      if (a.startsWith('--')) {
        final eq = a.indexOf('=');
        final key = eq > 0 ? a.substring(2, eq) : a.substring(2);
        if (flags.contains(key)) {
          this.flags.add(key);
        } else if (options.contains(key)) {
          final v = eq > 0 ? a.substring(eq + 1) : (i + 1 < raw.length ? raw[++i] : throw UsageException('--$key needs a value'));
          (values[key] ??= []).add(v);
        } else {
          throw UsageException('unknown option $a');
        }
      } else {
        positional.add(a);
      }
    }
  }

  final Set<String> flags = {};
  final Map<String, List<String>> values = {};
  final List<String> positional = [];

  bool flag(String k) => flags.contains(k);
  String? option(String k) => values[k]?.last;
  List<String> all(String k) => values[k] ?? const [];
}
