import '../device/device_settings.dart';
import 'dart:convert';

import 'icon_names.dart';
import 'step_spec.dart';

/// Screen sizes and text scales a `check` runs the screen at.
class CheckMatrix {
  const CheckMatrix(
      {this.sizes = const [],
      this.textScales = const [],
      this.themes = const [],
      this.locales = const []});

  /// Brightness to look at the screen in: "dark" and/or "light". The app must
  /// follow the system brightness (themeMode: ThemeMode.system) for it to change.
  final List<String> themes;

  /// Locales to look at the screen in, e.g. ["en", "ar"]: an RTL language flips
  /// the layout, so mirrored overflows and wrong icons show up. The app must list
  /// the locale in supportedLocales and follow the system locale.
  final List<String> locales;

  /// Logical sizes, e.g. [(360, 640), (430, 932)]. Empty = the current size only.
  final List<(double, double)> sizes;

  /// Text scale factors, e.g. [1.0, 1.3]. Empty = the current scale only.
  final List<double> textScales;

  bool get isEmpty =>
      sizes.isEmpty && textScales.isEmpty && themes.isEmpty && locales.isEmpty;

  factory CheckMatrix.parse(Object? v) {
    if (v is! Map) return const CheckMatrix();
    return CheckMatrix(
      sizes: [
        for (final s in _asList(v['sizes'], 'check_matrix.sizes'))
          _pair(s, 'check_matrix.sizes'),
      ],
      textScales: [
        for (final t in _asList(v['text_scales'], 'check_matrix.text_scales'))
          _num(t, 'check_matrix.text_scales').toDouble()
      ],
      themes: [
        for (final t in (v['themes'] as List? ?? const []))
          if ('$t' == 'dark' || '$t' == 'light') '$t',
      ],
      locales: [for (final l in (v['locales'] as List? ?? const [])) '$l'],
    );
  }
}

/// Settings that apply to the whole flow.
class FlowSettings {
  const FlowSettings({
    this.settleMs = 600,
    this.timeoutMs = 20000,
    this.checkEveryStep = true,
    this.disabledChecks = const <String>{},
    this.video = true,
    this.showTaps = true,
    this.waitForData = true,
    this.dataTimeoutMs = 15000,
    this.slowStepMs = 8000,
    this.device,
    this.realDevice = false,
    this.missingPluginIsWarning = false,
    this.duplicateRequestMin = 2,
    this.baseline,
    this.accessibility = false,
    this.updateBaseline = false,
    this.visualThreshold = 0.5,
    this.failOn = const {'overflow', 'exception', 'image_error'},
    this.matrix = const CheckMatrix(),
    this.window,
    this.windowDpr,
    this.loaderTypes = const <String>{},
    this.tappableTypes = const <String>{},
    this.pageTypes = const <String>{},
    this.exploreDeny = const [
      'logout',
      'log out',
      'sign out',
      'delete',
      'remove',
      'تسجيل الخروج',
      'خروج',
      'حذف',
      'إزالة'
    ],
  });

  /// Time to let animations finish after each action.
  final int settleMs;

  /// Default time to wait for something to show up.
  final int timeoutMs;

  /// Run the screen checks after every step (not only on `check`).
  final bool checkEveryStep;

  /// Screen check kinds disabled by the flow.
  final Set<String> disabledChecks;

  /// Record frames for the run video.
  final bool video;

  /// After every action, wait until API requests finish and loaders are gone.
  final bool waitForData;

  /// The longest that wait lasts before the step gets a `slow_data` warning.
  final int dataTimeoutMs;

  /// Show a blue ring on the device screen where each tap lands.
  final bool showTaps;

  /// A step slower than this gets a `slow_step` warning.
  final int slowStepMs;

  /// Problem kinds that fail a step; the rest are warnings.
  final Set<String> failOn;

  /// Default sizes / text scales for every `check` step.
  final CheckMatrix matrix;

  /// Run the accessibility checks (contrast, unlabeled buttons) on every `check`.
  final bool accessibility;

  /// Folder of approved screenshots to compare every step with (desktop runs).
  final String? baseline;

  /// Save this run's pictures as the new baseline instead of comparing.
  final bool updateBaseline;

  /// Percent of the screen that may change before it is a `visual_change`.
  final double visualThreshold;

  /// The same GET (path and query) this many times in one step is a `duplicate_request`.
  final int duplicateRequestMin;

  /// Count a plugin with no implementation on the test device as a warning (off: it is a note).
  final bool missingPluginIsWarning;

  /// What the fake phone answers: camera, gallery, permissions, location, plugin channels.
  final DeviceSettings? device;

  /// Use installed platform plugins without replacing their channels.
  final bool realDevice;

  /// Logical window size (width, height) the app runs in, for hosts with no real phone
  /// screen (headless runs, desktop). Null: leave the host's size. Flow setting `window`.
  final (double, double)? window;

  /// Device pixel ratio for [window]. Null: keep the host's.
  final double? windowDpr;

  /// Widget type names of the app's own loaders (skeleton, shimmer, custom spinner),
  /// on top of the Material and Cupertino spinners flowcheck already knows.
  final Set<String> loaderTypes;

  /// Widget type names `explore` treats as buttons, for custom tappables it cannot recognise
  /// (built in: InkWell, GestureDetector, Material and Cupertino buttons, ListTile, FAB).
  final Set<String> tappableTypes;

  /// Widget type names that count as a page for `explore`, on top of Scaffold and CupertinoPageScaffold.
  final Set<String> pageTypes;

  /// Words that `explore` never taps.
  final List<String> exploreDeny;

  factory FlowSettings.parse(Map<String, dynamic> j) => FlowSettings(
        settleMs: _numOrNull(j['settle_ms'], 'settle_ms')?.toInt() ?? 600,
        timeoutMs: _numOrNull(j['timeout_ms'], 'timeout_ms')?.toInt() ?? 20000,
        checkEveryStep: j['check_every_step'] != false,
        disabledChecks: j['checks'] is Map
            ? {
                for (final e in (j['checks'] as Map).entries)
                  if (e.value == false) e.key.toString()
              }
            : const <String>{},
        video: j['video'] != false,
        showTaps: j['show_taps'] != false,
        waitForData: j['wait_for_data'] != false,
        dataTimeoutMs: _numOrNull(j['data_timeout_ms'], 'data_timeout_ms')?.toInt() ?? 15000,
        slowStepMs: _numOrNull(j['slow_step_ms'], 'slow_step_ms')?.toInt() ?? 8000,
        device: DeviceSettings.parse(j['device']),
        realDevice: _realDevice(j),
        missingPluginIsWarning: j['missing_plugin_is_warning'] == true,
        duplicateRequestMin: _numOrNull(j['duplicate_request_min'], 'duplicate_request_min')?.toInt() ?? 2,
        baseline: j['baseline'] == true
            ? 'flowcheck/baseline'
            : (j['baseline'] is String ? j['baseline'] as String : null),
        updateBaseline: j['update_baseline'] == true,
        accessibility: j['accessibility'] == true,
        visualThreshold: _numOrNull(j['visual_threshold'], 'visual_threshold')?.toDouble() ?? 0.5,
        failOn: j['fail_on'] is List
            ? {for (final k in j['fail_on'] as List) k.toString()}
            : const {'overflow', 'exception', 'image_error'},
        matrix: CheckMatrix.parse(j['check_matrix']),
        window: _window(j['window']),
        windowDpr: j['window'] is Map
            ? _numOrNull((j['window'] as Map)['dpr'], 'window.dpr')?.toDouble()
            : null,
        loaderTypes: j['loader_types'] is List
            ? {for (final t in j['loader_types'] as List) t.toString()}
            : const <String>{},
        tappableTypes: j['tappable_types'] is List
            ? {for (final t in j['tappable_types'] as List) t.toString()}
            : const <String>{},
        pageTypes: j['page_types'] is List
            ? {for (final t in j['page_types'] as List) t.toString()}
            : const <String>{},
        exploreDeny: j['explore_deny'] is List
            ? [for (final w in j['explore_deny'] as List) w.toString()]
            : const [
                'logout',
                'log out',
                'sign out',
                'delete',
                'remove',
                'تسجيل الخروج',
                'خروج',
                'حذف',
                'إزالة'
              ],
      );
}

/// {"window": {"width": 390, "height": 844, "dpr": 3}} or {"window": [390, 844]}.
(double, double)? _window(Object? v) {
  if (v == null) return null;
  if (v is List && v.length == 2) return _pair(v, 'window');
  if (v is Map) {
    final w = v['width'], h = v['height'];
    if (w == null && h == null) return null;
    return (_num(w, 'window.width').toDouble(), _num(h, 'window.height').toDouble());
  }
  throw FormatException('"window" must be [width, height] or '
      '{"width": 390, "height": 844}, got ${_typeName(v)}');
}

/// A whole flow file.
class UiFlow {
  UiFlow(
      {required this.name,
      required this.steps,
      this.settings = const FlowSettings(),
      this.vars = const {},
      this.description});

  final String name;
  final String? description;
  final List<StepSpec> steps;
  final FlowSettings settings;

  /// Values for ${name} placeholders.
  final Map<String, String> vars;

  factory UiFlow.parse(String source) =>
      FlowParser.parse(jsonDecode(source) as Map<String, dynamic>);
}

/// Reads the JSON shape into a [UiFlow]. Every error names the step it is in.
class FlowParser {
  static const actions = <String>{
    'tap',
    'double_tap',
    'long_press',
    'enter_text',
    'clear_text',
    'expect',
    'expect_gone',
    'expect_count',
    'expect_value',
    'wait',
    'wait_until',
    'scroll',
    'scroll_until',
    'swipe',
    'drag',
    'pull_to_refresh',
    'back',
    'dismiss_keyboard',
    'check',
    'screenshot',
    'explore',
    'set_device',
    'network',
    'set',
    'repeat',
    'if',
    'log',
  };

  static UiFlow parse(Map<String, dynamic> j) {
    _checkKeys(j.keys, _flowKeys, 'the flow');
    final steps = _steps(j['steps'], 'steps');
    final settings = FlowSettings.parse(j);
    bool hasDeviceChange(List<StepSpec> list) => list.any((step) =>
        step.action == 'set_device' ||
        hasDeviceChange(step.children) ||
        hasDeviceChange(step.elseChildren));
    if (settings.realDevice && hasDeviceChange(steps)) {
      throw const FormatException('set_device requires device_mode simulated');
    }
    return UiFlow(
      name: (j['name'] ?? 'flow').toString(),
      description: _strOrNull(j['description'], 'description'),
      steps: steps,
      settings: settings,
      vars: {
        for (final e in (j['vars'] as Map? ?? const {}).entries)
          e.key.toString(): e.value.toString()
      },
    );
  }

  static List<StepSpec> _steps(Object? v, String where) {
    if (v is! List) throw FormatException('$where must be a list of steps');
    return [for (var i = 0; i < v.length; i++) _step(v[i], '$where[$i]')];
  }

  static StepSpec _step(Object? v, String where) {
    if (v is! Map)
      throw FormatException(
          '$where: a step is an object like {"tap": "Sign in"}');
    final m = Map<String, dynamic>.from(v);
    final found = m.keys.where(actions.contains).toList();
    if (found.isEmpty)
      throw FormatException(
          '$where: no action in $m (known: ${actions.join(", ")})');
    if (found.length > 1)
      throw FormatException(
          '$where: one action per step, found ${found.join(" and ")}');
    final action = found.single;
    _checkKeys(m.keys.where((k) => k != action),
        {..._stepCommonKeys, ...?_actionExtraKeys[action]}, where);
    final arg = m[action];
    if (arg is Map) {
      if (_targetActions.contains(action)) {
        _checkKeys(arg.keys, _targetKeys, '$where: ${action}');
      }
      final icon = arg['icon'];
      if (icon is String && !flowcheckIconNames.contains(icon)) {
        throw FormatException('$where: unknown icon "$icon"'
            '${_suggest(icon, flowcheckIconNames)}\n'
            '  supported icons: ${(flowcheckIconNames.toList()..sort()).join(', ')}');
      }
    }
    return StepSpec(
      action: action,
      arg: arg,
      raw: m,
      note: _strOrNull(m['note'], 'note'),
      timeoutMs:
          _numOrNull(m['timeout_ms'], 'timeout_ms')?.toInt() ??
              _numOrNull(m['ms'], 'ms')?.toInt(),
      optional: m['optional'] == true,
      children: m['steps'] != null
          ? _steps(m['steps'], '$where.steps')
          : (m['then'] != null ? _steps(m['then'], '$where.then') : const []),
      elseChildren:
          m['else'] != null ? _steps(m['else'], '$where.else') : const [],
    );
  }
}


/// Keys a step may carry next to its action key.
const _stepCommonKeys = {'note', 'timeout_ms', 'ms', 'optional', 'steps', 'then', 'else'};

/// Extra keys each action accepts next to its action key.
const _actionExtraKeys = <String, Set<String>>{
  'enter_text': {'value', 'submit'},
  'expect_value': {'value'},
  'expect_count': {'count', 'min', 'max'},
  'scroll': {'by', 'within'},
  'scroll_until': {'max_scrolls', 'within'},
  'swipe': {'direction', 'distance'},
  'drag': {'by'},
  'pull_to_refresh': {'within'},
  'check': {'sizes', 'text_scales', 'themes', 'locales', 'accessibility'},
  'explore': {'max', 'deny', 'include_tabs'},
  'wait_until': {'ignore_types'},
  'network': {'delay_ms', 'only'},
};

/// Actions whose value is a widget target, so an object value may only use
/// target keys.
const _targetActions = {
  'tap',
  'double_tap',
  'long_press',
  'expect',
  'expect_gone',
  'expect_count',
  'expect_value',
  'clear_text',
  'enter_text',
  'scroll_until',
  'drag',
  'pull_to_refresh',
  'if',
};

/// Keys a target object may use.
const _targetKeys = {
  'key',
  'text',
  'text_contains',
  'label',
  'type',
  'icon',
  'index',
  'target',
  'x',
  'y',
};

/// Settings a flow file may have at the top level.
const _flowKeys = {
  r'$schema',
  'name',
  'description',
  'vars',
  'settle_ms',
  'timeout_ms',
  'device_mode',
  'checks',
  'check_every_step',
  'video',
  'window',
  'loader_types',
  'tappable_types',
  'page_types',
  'wait_for_data',
  'data_timeout_ms',
  'missing_plugin_is_warning',
  'duplicate_request_min',
  'baseline',
  'update_baseline',
  'visual_threshold',
  'accessibility',
  'device',
  'show_taps',
  'slow_step_ms',
  'fail_on',
  'check_matrix',
  'explore_deny',
  'steps',
};

/// Rejects a key flowcheck does not know, so a typo (`timout_ms`) fails in
/// `flowcheck validate` instead of being ignored at run time.
void _checkKeys(Iterable<Object?> keys, Set<String> known, String where) {
  for (final k in keys) {
    final name = '$k';
    if (known.contains(name)) continue;
    throw FormatException('$where: unknown key "$name"'
        '${_suggest(name, known)}\n'
        '  known keys: ${(known.toList()..sort()).join(', ')}');
  }
}

/// ` — did you mean "x"?` when the name is close to a known one.
String _suggest(String name, Iterable<String> known) {
  final lower = name.toLowerCase();
  for (final k in known) {
    if (k.toLowerCase() == lower) return ' (keys are case-sensitive: use "$k")';
  }
  String? best;
  var bestDistance = 3;
  for (final k in known) {
    final d = _editDistance(lower, k.toLowerCase());
    if (d < bestDistance) {
      bestDistance = d;
      best = k;
    }
  }
  return best == null ? '' : ' — did you mean "$best"?';
}

int _editDistance(String a, String b) {
  var previous = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 0; i < a.length; i++) {
    final current = List<int>.filled(b.length + 1, 0);
    current[0] = i + 1;
    for (var j = 0; j < b.length; j++) {
      final cost = a.codeUnitAt(i) == b.codeUnitAt(j) ? 0 : 1;
      var best = previous[j + 1] + 1;
      if (current[j] + 1 < best) best = current[j] + 1;
      if (previous[j] + cost < best) best = previous[j] + cost;
      current[j + 1] = best;
    }
    previous = current;
  }
  return previous[b.length];
}

List _asList(Object? v, String name) {
  if (v == null) return const [];
  if (v is List) return v;
  throw FormatException('"$name" must be a list, got ${_typeName(v)}');
}

num _num(Object? v, String name) {
  if (v is num) return v;
  throw FormatException('"$name" must be a number, got ${_typeName(v)}');
}

num? _numOrNull(Object? v, String name) {
  if (v == null) return null;
  if (v is num) return v;
  throw FormatException('"$name" must be a number, got ${_typeName(v)}'
      '${v is String ? ' (write it without quotes: $v)' : ''}');
}

String? _strOrNull(Object? v, String name) {
  if (v == null) return null;
  if (v is String) return v;
  throw FormatException('"$name" must be text, got ${_typeName(v)}');
}

(double, double) _pair(Object? v, String name) {
  if (v is List && v.length == 2) {
    return (_num(v[0], name).toDouble(), _num(v[1], name).toDouble());
  }
  throw FormatException('"$name" must be [width, height], got $v');
}

String _typeName(Object? v) =>
    v == null ? 'nothing' : (v is String ? 'text' : v.runtimeType.toString());

bool _realDevice(Map<String, dynamic> json) {
  final mode = json['device_mode'] ?? 'simulated';
  if (mode != 'simulated' && mode != 'real') {
    throw const FormatException('device_mode must be simulated or real');
  }
  if (mode == 'real' && json['device'] != null) {
    throw const FormatException(
        'device settings cannot be used with device_mode real');
  }
  return mode == 'real';
}
