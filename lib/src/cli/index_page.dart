import 'dart:convert';

String _icon(String paths) =>
    '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" '
    'stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">$paths</svg>';

/// The landing page of a report folder: one card per flow.
String indexPage(List<Map<String, dynamic>> reports) {
  final esc = const HtmlEscape().convert;
  int n(Map<String, dynamic> r, String k) => (r[k] as int?) ?? 0;
  String secs(Map<String, dynamic> r) =>
      (n(r, 'duration_ms') / 1000).toStringAsFixed(1);

  final flowsPassed = reports.where((r) => n(r, 'failed') == 0).length;
  final totalMs = reports.fold<int>(0, (a, r) => a + n(r, 'duration_ms'));
  final allOk = reports.every((r) => n(r, 'failed') == 0);
  final heroIcon = _icon(allOk
      ? '<path d="M20 6L9 17l-5-5"/>'
      : '<path d="M6 6l12 12M18 6L6 18"/>');

  String seg(String cls, int v, int total) => total == 0 || v == 0
      ? ''
      : '<i class="$cls" style="width:${(v * 100 / total).toStringAsFixed(1)}%"></i>';

  final cards = reports.map((r) {
    final ok = n(r, 'failed') == 0;
    final slug =
        (r['flow'] as String).replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');
    final totalSteps = [
      for (final k in ['passed', 'warned', 'failed', 'skipped']) n(r, k)
    ].fold<int>(0, (a, b) => a + b);
    return '''
<a class="c ${ok ? 'ok' : 'bad'}" href="$slug/report.html">
  <span class="node ${ok ? 'ok' : 'bad'}">${_icon(ok ? '<path d="M20 6L9 17l-5-5"/>' : '<path d="M6 6l12 12M18 6L6 18"/>')}</span>
  <span class="main">
    <span class="row"><b dir="auto">${esc(r['flow'] as String)}</b><span class="pill ${ok ? '' : 'bad'}">${ok ? 'PASSED' : 'FAILED'}</span><span class="dur">${secs(r)}s</span></span>
    <span class="counts">
      <span><i class="dot p"></i>${n(r, 'passed')} passed</span>
      <span><i class="dot w"></i>${n(r, 'warned')} warnings</span>
      <span><i class="dot f"></i>${n(r, 'failed')} failed</span>
      <span><i class="dot s"></i>${n(r, 'skipped')} skipped</span>
    </span>
    <span class="segs">${seg('p', n(r, 'passed'), totalSteps)}${seg('w', n(r, 'warned'), totalSteps)}${seg('f', n(r, 'failed'), totalSteps)}${seg('s', n(r, 'skipped'), totalSteps)}</span>
  </span>
  <span class="chev" aria-hidden="true">&rsaquo;</span>
</a>''';
  }).join('\n');

  return '''<!doctype html><html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>flowcheck report</title><style>
:root{--ok:#0da678;--warn:#c47b00;--bad:#e0413a;--skip:#8a94a6;--accent:#0d9488;--bg:#eef1f4;--card:#fff;--ink:#161c24;--mut:#6b7686;--line:#dde3ea;--chip:#f1f4f7;--head1:#0b1220;--head2:#0c2b2e;--shadow:0 1px 2px #10182814,0 8px 24px -12px #10182826}
@media(prefers-color-scheme:dark){:root{--bg:#0d1117;--card:#161b22;--ink:#e6edf3;--mut:#93a1b3;--line:#2a323d;--chip:#1f2630;--shadow:0 1px 2px #0008,0 8px 24px -12px #000a}}
*{box-sizing:border-box}body{margin:0;font:15px/1.55 system-ui,-apple-system,"Segoe UI",Inter,"Noto Sans Arabic",sans-serif;background:var(--bg);color:var(--ink)}
.ic{width:1em;height:1em;vertical-align:-.12em}
header{background:linear-gradient(120deg,var(--head1),var(--head2));color:#fff;padding:20px 32px 72px}
.bar{display:flex;align-items:center;gap:12px;max-width:1100px;margin:0 auto}
.logo{width:34px;height:34px;border-radius:10px;background:linear-gradient(135deg,#14b8a6,#0d9488);display:grid;place-items:center;font-size:19px;box-shadow:0 4px 14px #14b8a655}
.wordmark{font-weight:800}.wordmark small{display:block;font-weight:500;color:#9fb4c0;font-size:12px}
.hero{max-width:1100px;margin:24px auto 0}
.hero h1{margin:0;font-size:30px;display:flex;gap:12px;align-items:center;flex-wrap:wrap}
.hero p{margin:8px 0 0;color:#a9bfca}
main{max-width:1100px;margin:0 auto;padding:0 24px 32px}
.stats{display:grid;grid-template-columns:repeat(4,1fr);gap:12px;margin:-48px 0 18px}
.stat{background:var(--card);border:1px solid var(--line);border-radius:16px;padding:16px 18px 12px;box-shadow:var(--shadow);border-top:4px solid var(--line)}
.stat b{font-size:27px;display:block;line-height:1.1}.stat span{color:var(--mut);font-size:12px;text-transform:uppercase;letter-spacing:.8px;font-weight:700}
.stat.ok{border-top-color:var(--ok)}.stat.ok b{color:var(--ok)}.stat.bad{border-top-color:var(--bad)}.stat.bad b{color:var(--bad)}
.grid{display:grid;grid-template-columns:1fr 1fr;gap:14px}
.c{display:flex;gap:14px;align-items:center;background:var(--card);border:1px solid var(--line);border-radius:18px;padding:18px;text-decoration:none;color:inherit;box-shadow:var(--shadow);transition:transform .15s,box-shadow .15s}
.c:hover{transform:translateY(-3px)}
.c:focus-visible{outline:2px solid var(--accent);outline-offset:2px}
.node{width:38px;height:38px;flex:none;border-radius:50%;display:grid;place-items:center;color:#fff;font-size:18px}
.node.ok{background:var(--ok)}.node.bad{background:var(--bad)}
.main{flex:1;min-width:0;display:block}
.row{display:flex;align-items:center;gap:10px}
.row b{flex:1;min-width:0;overflow-wrap:anywhere;font-size:16.5px}
.pill{font-size:10.5px;font-weight:800;letter-spacing:.5px;border-radius:99px;padding:3px 10px;background:var(--ok);color:#fff;flex:none}
.pill.bad{background:var(--bad)}
.dur{color:var(--mut);font-size:12.5px;font-weight:700;flex:none}
.counts{display:flex;flex-wrap:wrap;gap:6px 16px;margin-top:9px;color:var(--mut);font-size:13px}
.counts .dot{display:inline-block;width:8px;height:8px;border-radius:50%;margin-inline-end:6px}
.dot.p{background:var(--ok)}.dot.w{background:#f2b93b}.dot.f{background:var(--bad)}.dot.s{background:var(--skip)}
.segs{display:flex;height:6px;border-radius:99px;overflow:hidden;background:var(--line);margin-top:12px}
.segs i{display:block;height:100%}.segs .p{background:var(--ok)}.segs .w{background:#f2b93b}.segs .f{background:var(--bad)}.segs .s{background:var(--skip)}
.chev{font-size:26px;color:var(--mut);flex:none;transition:transform .15s}
.c:hover .chev{transform:translateX(3px)}
.empty{background:var(--card);border:1px dashed var(--line);border-radius:16px;padding:36px;text-align:center;color:var(--mut)}
footer{color:var(--mut);text-align:center;font-size:12.5px;padding:6px 24px 30px}
@media(max-width:800px){.grid{grid-template-columns:1fr}.stats{grid-template-columns:repeat(2,1fr)}header{padding:18px 20px 64px}main{padding:0 14px 24px}.hero h1{font-size:24px}}
</style></head><body>
<header><div class="bar"><span class="logo">${_icon('<path d="M20 6L9 17l-5-5"/>')}</span><span class="wordmark">flowcheck<small>test report</small></span></div>
<div class="hero"><h1>$heroIcon ${allOk ? 'All flows passed' : 'Some flows failed'}</h1><p>${reports.length} flow(s) · ${(totalMs / 1000).toStringAsFixed(1)}s total</p></div></header>
<main><div class="stats">
<div class="stat"><b>${reports.length}</b><span>flows</span></div>
<div class="stat ok"><b>$flowsPassed</b><span>passed</span></div>
<div class="stat bad"><b>${reports.length - flowsPassed}</b><span>failed</span></div>
<div class="stat"><b>${(totalMs / 1000).toStringAsFixed(1)}s</b><span>total time</span></div></div>
${reports.isEmpty ? '<div class="empty">No flows recorded.</div>' : '<div class="grid">$cards</div>'}
</main><footer>flowcheck report</footer></body></html>''';
}
