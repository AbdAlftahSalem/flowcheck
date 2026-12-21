import 'dart:async';
import 'dart:io';

/// Counts the app's HTTP requests that are still waiting for an answer.
///
/// Installed before the app starts, so every HttpClient the app makes goes
/// through it: Dio's IOHttpClientAdapter, package:http's IOClient, NetworkImage,
/// and plain dart:io all use HttpClient underneath.
class NetworkWatch extends HttpOverrides {
  NetworkWatch._(this._previous);

  static NetworkWatch? _instance;

  /// Starts watching (once). Safe to call again.
  static NetworkWatch install() {
    final existing = _instance;
    if (existing != null) return existing;
    final w = NetworkWatch._(HttpOverrides.current);
    HttpOverrides.global = w;
    return _instance = w;
  }

  static NetworkWatch? get current => _instance;

  /// Instruments a transport that does not use dart:io HttpClient.
  /// Outside a flowcheck run this simply calls [send].
  static Future<T> trackExternal<T>({
    required String method,
    required Uri url,
    required Future<T> Function() send,
    int? Function(T response)? status,
  }) async {
    final watch = current;
    if (watch == null) return send();
    final call = watch._start(method, url)..external = true;
    final condition = watch.conditionFor(url);
    try {
      if (condition.offline) {
        call.offline = true;
        throw const SocketException('flowcheck: the phone is offline');
      }
      if (condition.delayMs > 0) {
        await Future<void>.delayed(Duration(milliseconds: condition.delayMs));
      }
      final response = await send();
      call.status = status?.call(response);
      return response;
    } catch (_) {
      call.failed = true;
      rethrow;
    } finally {
      watch._end(call, call.status);
    }
  }

  final HttpOverrides? _previous;
  int _inFlight = 0;
  final List<NetCall> _log = [];

  /// Every request seen since the last [takeLog], oldest first.
  List<NetCall> takeLog() {
    final out = List<NetCall>.of(_log);
    _log.clear();
    return out;
  }

  DateTime _lastChange = DateTime.now();

  /// Requests sent and not answered yet.
  int get inFlight => _inFlight;

  /// No request in flight for at least [quiet].
  bool isIdle({Duration quiet = const Duration(milliseconds: 300)}) =>
      _inFlight == 0 && DateTime.now().difference(_lastChange) >= quiet;

  /// The app's package name, so a request can name the app line that sent it.
  static String? appPackage;

  /// What the phone's connection is like now (see [NetCondition]).
  NetCondition condition = const NetCondition();

  NetCondition conditionFor(Uri? url) {
    final c = condition;
    if (c.only == null || url == null) return c;
    return url.toString().contains(c.only!) ? c : const NetCondition();
  }

  /// When the current step began (set by the runner), so each request says how
  /// far into the step it was sent.
  DateTime stepStarted = DateTime.now();

  NetCall _start(String method, Uri url) {
    final c = NetCall(method.toUpperCase(), url)
      ..caller = _caller()
      ..atMs = DateTime.now().difference(stepStarted).inMilliseconds;
    _log.add(c);
    _inFlight++;
    _lastChange = DateTime.now();
    return c;
  }

  /// First frame of the stack that is the app's own code ("package:<app>/…").
  /// A stack trace across an async gap still names the app line that asked.
  static String? _caller() {
    final pkg = appPackage;
    if (pkg == null) return null;
    final trace = StackTrace.current.toString();
    if (const bool.fromEnvironment('FLOWCHECK_DEBUG_STACK')) {
      // ignore: avoid_print
      print('FLOWCHECK_STACK ${trace.replaceAll('\n', ' | ')}');
    }
    final lines = trace.split('\n');
    final repos = <String>[];
    for (final l in lines) {
      final m = RegExp('package:$pkg/([^ )]+?):(\\d+)').firstMatch(l);
      if (m == null) continue;
      final where = '${m.group(1)}:${m.group(2)}';
      // Skip the shared API layer and keep the screen/controller that asked.
      if (RegExp(
              r'(api_client|dio_client|http_client|interceptor|base_repository|api_service)')
          .hasMatch(where)) {
        repos.add(where);
        continue;
      }
      return where;
    }
    return repos.isEmpty ? null : repos.first;
  }

  void _startNoUrl() {
    _inFlight++;
    _lastChange = DateTime.now();
  }

  void _end([NetCall? c, int? status]) {
    if (c != null) {
      c.ms = DateTime.now().difference(c.started).inMilliseconds;
      c.status = status;
    }
    if (_inFlight > 0) _inFlight--;
    _lastChange = DateTime.now();
  }

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final inner =
        _previous?.createHttpClient(context) ?? super.createHttpClient(context);
    return _WatchedClient(inner, this);
  }
}

/// An HttpClient that tells [NetworkWatch] when each request starts and gets its answer.
class _WatchedClient implements HttpClient {
  _WatchedClient(this._c, this._w);

  final HttpClient _c;
  final NetworkWatch _w;

  Future<HttpClientRequest> _track(Future<HttpClientRequest> Function() openNow,
      [String method = 'GET', Uri? url]) {
    final call = url == null ? null : _w._start(method, url);
    if (call == null) _w._startNoUrl();
    final cond = _w.conditionFor(url);
    Future<HttpClientRequest> open;
    if (cond.offline) {
      call?.offline = true;
      open = Future<HttpClientRequest>.delayed(
          const Duration(milliseconds: 50),
          () => throw SocketException('flowcheck: the phone is offline',
              address: null));
    } else if (cond.delayMs > 0) {
      open = Future<void>.delayed(Duration(milliseconds: cond.delayMs))
          .then((_) => openNow());
    } else {
      open = Future<HttpClientRequest>.sync(openNow);
    }
    return open.then((req) {
      req.done.then((res) => _w._end(call, res.statusCode), onError: (_) {
        if (call != null && !call.offline) call.failed = true;
        _w._end(call);
      });
      return req;
    }, onError: (Object e, StackTrace s) {
      if (call != null && !call.offline) call.failed = true;
      _w._end(call);
      return Future<HttpClientRequest>.error(e, s);
    });
  }

  Uri _hostUrl(String host, int port, String path) =>
      Uri(scheme: 'http', host: host, port: port).resolve(path);

  @override
  Future<HttpClientRequest> open(
          String method, String host, int port, String path) =>
      _track(() => _c.open(method, host, port, path), method,
          _hostUrl(host, port, path));
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) =>
      _track(() => _c.openUrl(method, url), method, url);
  @override
  Future<HttpClientRequest> get(String host, int port, String path) =>
      _track(() => _c.get(host, port, path), 'GET', _hostUrl(host, port, path));
  @override
  Future<HttpClientRequest> getUrl(Uri url) =>
      _track(() => _c.getUrl(url), 'GET', url);
  @override
  Future<HttpClientRequest> post(String host, int port, String path) => _track(
      () => _c.post(host, port, path), 'POST', _hostUrl(host, port, path));
  @override
  Future<HttpClientRequest> postUrl(Uri url) =>
      _track(() => _c.postUrl(url), 'POST', url);
  @override
  Future<HttpClientRequest> put(String host, int port, String path) =>
      _track(() => _c.put(host, port, path), 'PUT', _hostUrl(host, port, path));
  @override
  Future<HttpClientRequest> putUrl(Uri url) =>
      _track(() => _c.putUrl(url), 'PUT', url);
  @override
  Future<HttpClientRequest> delete(String host, int port, String path) =>
      _track(() => _c.delete(host, port, path), 'DELETE',
          _hostUrl(host, port, path));
  @override
  Future<HttpClientRequest> deleteUrl(Uri url) =>
      _track(() => _c.deleteUrl(url), 'DELETE', url);
  @override
  Future<HttpClientRequest> patch(String host, int port, String path) => _track(
      () => _c.patch(host, port, path), 'PATCH', _hostUrl(host, port, path));
  @override
  Future<HttpClientRequest> patchUrl(Uri url) =>
      _track(() => _c.patchUrl(url), 'PATCH', url);
  @override
  Future<HttpClientRequest> head(String host, int port, String path) => _track(
      () => _c.head(host, port, path), 'HEAD', _hostUrl(host, port, path));
  @override
  Future<HttpClientRequest> headUrl(Uri url) =>
      _track(() => _c.headUrl(url), 'HEAD', url);

  @override
  bool get autoUncompress => _c.autoUncompress;
  @override
  set autoUncompress(bool v) => _c.autoUncompress = v;
  @override
  Duration? get connectionTimeout => _c.connectionTimeout;
  @override
  set connectionTimeout(Duration? v) => _c.connectionTimeout = v;
  @override
  Duration get idleTimeout => _c.idleTimeout;
  @override
  set idleTimeout(Duration v) => _c.idleTimeout = v;
  @override
  int? get maxConnectionsPerHost => _c.maxConnectionsPerHost;
  @override
  set maxConnectionsPerHost(int? v) => _c.maxConnectionsPerHost = v;
  @override
  String? get userAgent => _c.userAgent;
  @override
  set userAgent(String? v) => _c.userAgent = v;
  @override
  set authenticate(
          Future<bool> Function(Uri url, String scheme, String? realm)? f) =>
      _c.authenticate = f;
  @override
  set authenticateProxy(
          Future<bool> Function(
                  String host, int port, String scheme, String? realm)?
              f) =>
      _c.authenticateProxy = f;
  @override
  set badCertificateCallback(
          bool Function(X509Certificate cert, String host, int port)? f) =>
      _c.badCertificateCallback = f;
  @override
  set connectionFactory(
          Future<ConnectionTask<Socket>> Function(
                  Uri url, String? proxyHost, int? proxyPort)?
              f) =>
      _c.connectionFactory = f;
  @override
  set findProxy(String Function(Uri url)? f) => _c.findProxy = f;
  @override
  set keyLog(Function(String line)? f) => _c.keyLog = f;
  @override
  void addCredentials(
          Uri url, String realm, HttpClientCredentials credentials) =>
      _c.addCredentials(url, realm, credentials);
  @override
  void addProxyCredentials(String host, int port, String realm,
          HttpClientCredentials credentials) =>
      _c.addProxyCredentials(host, port, realm, credentials);
  @override
  void close({bool force = false}) => _c.close(force: force);
}

/// One request the app sent, as the report lists it.
class NetCall {
  NetCall(this.method, this.url);
  final String method;
  final Uri url;
  final DateTime started = DateTime.now();
  int? status;
  int? ms;

  /// Sent while the phone was offline (it never left the phone).
  bool offline = false;

  /// A custom transport explicitly wrapped by trackExternal.
  bool external = false;
  bool failed = false;

  /// Milliseconds after the step began.
  int? atMs;

  /// The app line that sent it (file:line), when the stack shows one.
  String? caller;

  /// Redact common credential parameters before writing reports.
  String get safeQuery {
    final sensitive = RegExp(
        r'(token|password|secret|authorization|api.?key|session|signature|credential|^code$)',
        caseSensitive: false);
    return Uri(queryParameters: {
      for (final e in url.queryParametersAll.entries)
        e.key: sensitive.hasMatch(e.key) ? ['REDACTED'] : e.value,
    }).query;
  }

  Map<String, dynamic> toJson() => {
        'method': method,
        'path': url.path,
        if (url.query.isNotEmpty) 'query': '?$safeQuery',
        if (external) 'transport': 'external',
        if (failed) 'failed': true,
        'host': url.host,
        if (status != null) 'status': status,
        if (ms != null) 'ms': ms,
        if (caller != null) 'from': caller,
        if (atMs != null) 'at': atMs,
        if (offline) 'offline': true,
      };
}

/// The phone's connection during a flow: normal, offline, or slow.
///
///   {"network": "offline"}                          every request fails like no signal
///   {"network": "slow", "delay_ms": 3000}           every request waits 3 s first
///   {"network": "offline", "only": "/payments"}     only matching URLs
///   {"network": "normal"}
class NetCondition {
  const NetCondition({this.offline = false, this.delayMs = 0, this.only});
  final bool offline;
  final int delayMs;
  final String? only;

  String get label =>
      offline ? 'offline' : (delayMs > 0 ? 'slow (+${delayMs}ms)' : 'normal');
}
