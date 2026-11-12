import 'package:flutter/foundation.dart';

import 'problem.dart';

/// Turns framework errors (layout overflow, image decode/load failures, exceptions)
/// into [Problem]s while the flow runs, instead of crashing the run.
class ErrorCollector {
  final List<Problem> _pending = [];

  /// Called with the channel name of a plugin that has no implementation here,
  /// so the fake device can answer its next calls (a `stop` after a failed
  /// `start` would otherwise throw where no test can catch it).
  void Function(String channel)? onMissingPlugin;
  FlutterExceptionHandler? _previous;
  bool Function(Object, StackTrace)? _previousAsync;
  bool _installed = false;

  void install() {
    if (_installed) return;
    _installed = true;
    _previous = FlutterError.onError;
    FlutterError.onError = _take;
    // Errors thrown later, outside a frame (a plugin call that fails after the
    // screen built): recorded on the step instead of failing the whole test.
    final dispatcher = PlatformDispatcher.instance;
    _previousAsync = dispatcher.onError;
    dispatcher.onError = (e, st) {
      _take(FlutterErrorDetails(exception: e, stack: st, library: 'async'));
      return true;
    };
  }

  void uninstall() {
    if (!_installed) return;
    _installed = false;
    FlutterError.onError = _previous;
    PlatformDispatcher.instance.onError = _previousAsync;
  }

  /// For the test zone: true when the error was taken (recorded), so the test goes on.
  bool takeUncaught(Object e, StackTrace st) {
    if (!_installed) return false;
    _take(FlutterErrorDetails(exception: e, stack: st, library: 'async'));
    return true;
  }

  /// Facts about the test device, not about the app (a plugin with no
  /// implementation here): listed on the step, not counted as warnings.
  final List<String> _notes = [];

  List<String> drainNotes() {
    final out = List<String>.of(_notes);
    _notes.clear();
    return out;
  }

  void _take(FlutterErrorDetails d) {
    final p = classify(d);
    final ch = p.channel;
    if (p.kind == 'missing_plugin' && !countMissingPlugins) {
      final note = p.message;
      if (!_notes.contains(note)) _notes.add(note);
    } else {
      _pending.add(p);
    }
    if (ch != null) onMissingPlugin?.call(ch);
  }

  /// Set from the flow (`"missing_plugin_is_warning": true`) to count them again.
  bool countMissingPlugins = false;

  /// Everything seen since the last call.
  List<Problem> drain() {
    final out = List<Problem>.of(_pending);
    _pending.clear();
    return out;
  }

  static Problem classify(FlutterErrorDetails d) {
    final text = d.exceptionAsString();
    final first = text.split('\n').first.trim();
    final lib = d.library ?? '';
    if (text.contains('overflowed by')) {
      return Problem('overflow', first, widget: _creator(d));
    }
    if (text.contains('MissingPluginException')) {
      // A plugin with no implementation on this device (camera on desktop, etc.):
      // a fact about where the test runs, not a bug in the app.
      final ch = RegExp(r'on channel ([\w./-]+)').firstMatch(text)?.group(1);
      return Problem('missing_plugin', 'plugin not available on this device${ch != null ? ': $ch' : ''}')..channel = ch;
    }
    if (lib.contains('image') ||
        text.contains('NetworkImageLoadException') ||
        text.contains('Invalid image data') ||
        text.contains('Unable to load asset') ||
        text.contains('HTTP request failed, statusCode')) {
      return Problem('image_error', first);
    }
    return Problem('exception', '${lib.isEmpty ? '' : '[$lib] '}$first');
  }

  static String? _creator(FlutterErrorDetails d) {
    try {
      for (final n in d.informationCollector?.call() ?? const <DiagnosticsNode>[]) {
        final s = n.toStringDeep();
        final m = RegExp(r'The relevant error-causing widget was:\s*\n?\s*(\w+)').firstMatch(s) ?? RegExp(r'^\s*(\w+)\s', multiLine: true).firstMatch(s);
        if (m != null) return m.group(1);
      }
    } catch (_) {}
    return null;
  }
}
