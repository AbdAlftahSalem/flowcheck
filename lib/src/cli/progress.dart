/// Live progress for `flowcheck run`.
///
/// `flutter drive` and `flutter test` print a lot while they build, install and
/// connect, then go quiet for minutes. The run command shows the flow's own
/// lines and hides the rest in flutter_output.log. This class turns the hidden
/// lines into short phase updates ("building the app…", "installing…") and a
/// heartbeat while nothing prints, so a long first build never looks hung.
library;

/// Maps raw flutter output to user-facing progress lines. Pure: no I/O, so the
/// CLI can be tested through this class alone.
class RunProgress {
  /// The phase the run is in, shown in heartbeat lines.
  String phase = 'starting';

  DateTime _lastPrint = DateTime.now();
  final DateTime _started = DateTime.now();
  int _flowIndex = 0;
  int _flowCount = 0;
  String _flowName = '';

  /// How often a heartbeat prints while nothing else does.
  static const heartbeatAfter = Duration(seconds: 15);

  /// A friendly line for a raw flutter output line, or null when the line says
  /// nothing new. Prints each phase once: the same phase never repeats.
  String? phaseLine(String line) {
    final l = line.toLowerCase();
    String? next;
    if (l.contains('running gradle task') || l.contains('running xcode build')) {
      next = 'building the app for the device (a first build can take several minutes)';
    } else if (l.contains('downloading') && (l.contains('gradle') || l.contains('maven') || l.contains('package'))) {
      next = 'downloading the build tools';
    } else if (l.contains('installing') || l.contains('installing and launching')) {
      next = 'installing on the device (watch the phone for an install prompt)';
    } else if (l.contains('syncing files')) {
      next = 'sending the app to the device';
    } else if (l.contains('vm service') || l.contains('connecting to') || l.contains('observatory')) {
      next = 'connecting to the app';
    }
    if (next == null || next == phase) return null;
    phase = next;
    return '⏳ $phase';
  }

  /// Parses the generated test's `FLOWCHECK_FLOW i/n name` marker into
  /// `flow i/n: name`, or null for any other line.
  String? flowLine(String line) {
    if (!line.startsWith('FLOWCHECK_FLOW ')) return null;
    final rest = line.substring('FLOWCHECK_FLOW '.length);
    final sp = rest.indexOf(' ');
    if (sp < 0) return null;
    final idx = rest.substring(0, sp); // "3/18"
    _flowName = rest.substring(sp + 1);
    final parts = idx.split('/');
    if (parts.length == 2) {
      _flowIndex = int.tryParse(parts[0]) ?? _flowIndex;
      _flowCount = int.tryParse(parts[1]) ?? _flowCount;
    }
    phase = 'running flows';
    return '━━ flow $idx: $_flowName';
  }

  /// True while the app is still being built/installed (no flow started yet).
  bool get beforeFirstFlow => _flowIndex == 0;

  /// Call whenever anything prints, so the heartbeat stays quiet while there
  /// is real output.
  void markPrinted() => _lastPrint = DateTime.now();

  /// A heartbeat line when nothing printed for [heartbeatAfter], else null.
  /// [logPath] points at the full flutter output so the user can look deeper.
  /// [now] is injectable for tests.
  String? heartbeat(String logPath, {DateTime? now}) {
    final t = now ?? DateTime.now();
    final silent = t.difference(_lastPrint);
    if (silent < heartbeatAfter) return null;
    _lastPrint = t;
    final where = _flowIndex > 0 ? 'flow $_flowIndex/$_flowCount ($_flowName)' : phase;
    return '… still $where — ${_clock(t.difference(_started))} elapsed (full output: $logPath)';
  }

  static String _clock(Duration d) {
    final m = d.inMinutes;
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
