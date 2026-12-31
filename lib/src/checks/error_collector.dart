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

  /// The widget that owns the overflowing render object, when Flutter names it.
  ///
  /// Two shapes reach here. While the run is collecting errors, the details
  /// carry a `debugCreator` node that starts with the widget type
  /// (`debugCreator: Row ← KeyedSubtree ← …`). Once Flutter's own error
  /// handler has rewritten them, it is a block instead:
  /// `The relevant error-causing widget was:` and then `Row Row:file:///…:12:34`.
  /// Everything else in the collector is prose (hints, the RenderFlex dump) and
  /// is never read as a widget name — that is where "The" used to come from.
  static String? _creator(FlutterErrorDetails d) {
    const type = r'[A-Za-z_$][\w$]*';
    try {
      final nodes = d.informationCollector?.call() ?? const <DiagnosticsNode>[];
      for (final n in nodes) {
        final name = n.name ?? '';
        // The collector's own creator node, before Flutter rewrites it.
        if (name == 'debugCreator') {
          final m = RegExp('debugCreator:\\s*($type)').firstMatch(n.toStringDeep());
          if (m != null) return m.group(1);
        }
        // Flutter's printed shape: the header, then the widget in the child node.
        if (name.startsWith('The relevant error-causing widget was')) {
          for (final child in n.getChildren()) {
            final m = RegExp('^\\s*($type)').firstMatch(child.toStringDeep());
            if (m != null) return m.group(1);
          }
        }
      }
      // Details built by hand: the widget type sits right before its creation location.
      for (final n in nodes) {
        final m = RegExp('($type):(?:file|package|dart):').firstMatch(n.toStringDeep());
        if (m != null) return m.group(1);
      }
    } catch (_) {}
    return null;
  }
}
