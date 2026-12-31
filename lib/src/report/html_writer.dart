import 'dart:convert';

import 'flow_report.dart';
import 'step_result.dart';

/// File name of a step's screenshot inside the report folder.
String shotName(StepResult s) =>
    'shots/step_${s.path.replaceAll('.', '_').padLeft(2, '0')}.png';

/// File name of a step's screenshot at another size / text scale.
String variantName(StepResult s, String label) =>
    'shots/step_${s.path.replaceAll('.', '_').padLeft(2, '0')}__${label.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}.png';

String _icon(String paths) =>
    '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" '
    'stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">$paths</svg>';

const _iconCheck = '<path d="M20 6L9 17l-5-5"/>';
const _iconWarn =
    '<path d="M12 3.5L2.5 20h19L12 3.5z"/><path d="M12 10v4.5"/><path d="M12 17.2v.3"/>';
const _iconX = '<path d="M6 6l12 12M18 6L6 18"/>';
const _iconSkip = '<path d="M5 5l6 7-6 7"/><path d="M12 5l6 7-6 7"/>';
const _iconPhone =
    '<rect x="7" y="2.5" width="10" height="19" rx="2.5"/><path d="M10.5 18.5h3"/>';
const _iconGlobe =
    '<circle cx="12" cy="12" r="8.5"/><path d="M3.5 12h17"/><path d="M12 3.5c2.5 2.3 3.8 5.2 3.8 8.5s-1.3 6.2-3.8 8.5c-2.5-2.3-3.8-5.2-3.8-8.5S9.5 5.8 12 3.5z"/>';
const _iconClock =
    '<circle cx="12" cy="12" r="8.5"/><path d="M12 7.5V12l3 2"/>';
const _iconImage =
    '<rect x="3" y="5" width="18" height="14" rx="2"/><circle cx="8.5" cy="10" r="1.6"/><path d="M21 16l-5-5-9 9"/>';
const _iconBolt =
    '<path d="M13 2.5L4.5 13.5H11L9.5 21.5l8.5-11H11.5L13 2.5z"/>';

const _statusIcon = {
  'pass': _iconCheck,
  'warn': _iconWarn,
  'fail': _iconX,
  'skip': _iconSkip,
};

const _statusLabel = {
  'pass': 'Passed',
  'warn': 'Warning',
  'fail': 'Failed',
  'skip': 'Skipped',
};

/// One self-contained HTML page per flow: summary, video, every step with its
/// screenshot and problems. Filter by status or search text; tap a picture to zoom.
String toHtml(FlowReport r, {bool hasVideo = false}) {
  final esc = const HtmlEscape().convert;
  final ok = r.failed == 0;
  final total = r.steps.length;
  String pct(int n) => total == 0 ? '0' : (n * 100 / total).toStringAsFixed(1);
  final durationS = (r.duration.inMilliseconds / 1000).toStringAsFixed(1);
  final started = r.started.toLocal().toString().substring(0, 19);
  final meta = [
    ...r.device.entries.map((e) => '${e.key}: ${e.value}'),
    '$durationS s',
    started,
  ].join(' · ');

  final b = StringBuffer();
  b.writeln('''<!doctype html><html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>flowcheck · ${esc(r.flowName)}</title>
<style>
:root{--ok:#0da678;--ok-bg:#e3f6ef;--warn:#c47b00;--warn-bg:#fdf0d8;--bad:#e0413a;--bad-bg:#fdeceb;--skip:#8a94a6;--skip-bg:#eceff3;--accent:#0d9488;--bg:#eef1f4;--card:#fff;--ink:#161c24;--mut:#6b7686;--line:#dde3ea;--chip:#f1f4f7;--head1:#0b1220;--head2:#0c2b2e;--shadow:0 1px 2px #10182814,0 8px 24px -12px #10182826}
@media(prefers-color-scheme:dark){:root{--bg:#0d1117;--card:#161b22;--ink:#e6edf3;--mut:#93a1b3;--line:#2a323d;--chip:#1f2630;--ok-bg:#0f2b21;--warn-bg:#2e2410;--bad-bg:#331614;--skip-bg:#232a33;--shadow:0 1px 2px #0008,0 8px 24px -12px #000a}}
*{box-sizing:border-box}body{margin:0;font:15px/1.55 system-ui,-apple-system,"Segoe UI",Inter,"Noto Sans Arabic",sans-serif;background:var(--bg);color:var(--ink)}
a{color:var(--accent)}:focus-visible{outline:2px solid var(--accent);outline-offset:2px;border-radius:8px}
.ic{width:1em;height:1em;flex:none;vertical-align:-.12em}
header{background:linear-gradient(120deg,var(--head1),var(--head2));color:#fff;padding:20px 32px 72px}
.bar{display:flex;align-items:center;gap:12px;max-width:1100px;margin:0 auto}
.logo{width:34px;height:34px;border-radius:10px;background:linear-gradient(135deg,#14b8a6,#0d9488);display:grid;place-items:center;font-size:19px;box-shadow:0 4px 14px #14b8a655}
.wordmark{font-weight:800;letter-spacing:.2px}.wordmark small{display:block;font-weight:500;color:#9fb4c0;font-size:12px}
.back{margin-inline-start:auto;color:#dbe7ee;text-decoration:none;font-size:13px;font-weight:600;border:1px solid #ffffff2e;padding:7px 14px;border-radius:99px;background:#ffffff14}
.back:hover{background:#ffffff26}
.hero{max-width:1100px;margin:26px auto 0}
.hero h1{margin:0;font-size:32px;line-height:1.2;overflow-wrap:anywhere}
.hero p{margin:8px 0 0;color:#a9bfca;max-width:75ch}
.hero .meta{margin-top:14px;display:flex;flex-wrap:wrap;gap:8px;align-items:center}
.mchip{background:#ffffff14;border:1px solid #ffffff22;color:#cfe0e8;border-radius:99px;padding:3px 12px;font-size:12.5px}
.pill{display:inline-flex;align-items:center;gap:7px;padding:5px 14px;border-radius:99px;font-weight:800;font-size:13px;letter-spacing:.4px;background:var(--ok)} .pill.bad{background:var(--bad)} .pill .ic{font-size:14px}
main{max-width:1100px;margin:0 auto;padding:0 24px 32px}
.stats{display:grid;grid-template-columns:repeat(5,1fr);gap:12px;margin:-48px 0 14px}
.stat{background:var(--card);border:1px solid var(--line);border-radius:16px;padding:16px 18px 12px;box-shadow:var(--shadow);border-top:4px solid var(--line)}
.stat b{font-size:27px;display:block;line-height:1.1}.stat span{color:var(--mut);font-size:12px;text-transform:uppercase;letter-spacing:.8px;font-weight:700}
.stat.ok{border-top-color:var(--ok)}.stat.ok b{color:var(--ok)}.stat.warn{border-top-color:var(--warn)}.stat.warn b{color:var(--warn)}.stat.bad{border-top-color:var(--bad)}.stat.bad b{color:var(--bad)}
.segs{display:flex;height:8px;border-radius:99px;overflow:hidden;background:var(--line);margin:2px 0 20px}
.segs i{display:block;height:100%}.segs .p{background:var(--ok)}.segs .w{background:#f2b93b}.segs .f{background:var(--bad)}.segs .s{background:var(--skip)}
.toolbar{position:sticky;top:12px;z-index:5;display:flex;flex-wrap:wrap;gap:10px;align-items:center;background:var(--card);border:1px solid var(--line);border-radius:16px;padding:10px 12px;box-shadow:var(--shadow);margin-bottom:18px}
.filters{display:flex;gap:6px;flex-wrap:wrap}
.filters button{border:0;background:var(--chip);color:var(--ink);border-radius:99px;padding:7px 15px;cursor:pointer;font:inherit;font-weight:600;font-size:13.5px}
.filters button .n{opacity:.65;font-weight:700;margin-inline-start:4px}
.filters button.on{background:var(--ink);color:var(--card)} .filters button.on[data-f="fail"]{background:var(--bad);color:#fff}.filters button.on[data-f="warn"]{background:var(--warn);color:#fff}.filters button.on[data-f="pass"]{background:var(--ok);color:#fff}
.search{margin-inline-start:auto;display:flex;align-items:center;gap:7px;background:var(--chip);border-radius:99px;padding:6px 14px;color:var(--mut)}
.search input{border:0;background:transparent;font:inherit;font-size:13.5px;color:var(--ink);outline:none;width:170px}
details.video{background:var(--card);border:1px solid var(--line);border-radius:16px;padding:12px 16px;margin-bottom:18px;box-shadow:var(--shadow)}
details.video summary{cursor:pointer;font-weight:700}
details.video video{width:100%;max-width:420px;border-radius:14px;display:block;margin:14px auto 2px;border:1px solid var(--line)}
.steps{position:relative}
.steps::before{content:"";position:absolute;inset-inline-start:29px;top:14px;bottom:14px;width:2px;background:var(--line)}
.step{position:relative;background:var(--card);border:1px solid var(--line);border-radius:16px;padding:14px 18px;margin:12px 0;box-shadow:var(--shadow)}
.step.depth1{margin-inline-start:26px}.step.depth2{margin-inline-start:52px}
.head{display:flex;align-items:center;gap:12px;min-width:0}
.node{width:30px;height:30px;flex:none;border-radius:50%;display:grid;place-items:center;color:#fff;font-size:15px;box-shadow:0 0 0 4px var(--card)}
.node.pass{background:var(--ok)}.node.warn{background:#f2b93b;color:#5b3a00}.node.fail{background:var(--bad)}.node.skip{background:var(--skip)}
.stepno{font-family:ui-monospace,monospace;font-weight:700;color:var(--mut);font-size:13px;background:var(--chip);border-radius:8px;padding:2px 9px;flex:none}
.step h3{margin:0;font-size:15.5px;flex:1;min-width:0;overflow-wrap:anywhere}
.ms{color:var(--mut);font-size:12.5px;font-weight:600;flex:none;display:inline-flex;gap:5px;align-items:center}
.stag{font-size:11px;font-weight:800;letter-spacing:.5px;text-transform:uppercase;border-radius:99px;padding:3px 10px;flex:none}
.stag.pass{background:var(--ok-bg);color:var(--ok)}.stag.warn{background:var(--warn-bg);color:var(--warn)}.stag.fail{background:var(--bad-bg);color:var(--bad)}.stag.skip{background:var(--skip-bg);color:var(--skip)}
.err{font-size:13px;margin-top:12px;color:var(--bad);background:var(--bad-bg);border:1px solid #e0413a33;font-family:ui-monospace,monospace;padding:10px 14px;border-radius:12px;overflow-wrap:anywhere;white-space:pre-wrap}
.p{font-size:13.5px;margin-top:10px;padding:9px 13px;border-radius:12px;background:var(--warn-bg);display:flex;flex-wrap:wrap;gap:6px;align-items:baseline}
.p.f{background:var(--bad-bg)}
.p .kind{font-size:11px;font-weight:800;letter-spacing:.4px;background:var(--card);border:1px solid var(--line);border-radius:99px;padding:2px 10px;flex:none}
.p .msg{flex:1;min-width:200px}.p .meta2{color:var(--mut);font-size:12px}
.chips{display:flex;flex-wrap:wrap;gap:7px;margin-top:12px}
.mchip2{display:inline-flex;align-items:center;gap:6px;font-size:12.5px;background:var(--chip);border:1px solid var(--line);border-radius:99px;padding:4px 12px;color:var(--mut)}
.mchip2.dev{color:var(--accent);font-weight:600}
.net{margin-top:12px}.net summary{cursor:pointer;color:var(--accent);font-weight:700;font-size:13px;display:inline-flex;gap:6px;align-items:center}
.netwrap{overflow-x:auto;margin-top:8px;border:1px solid var(--line);border-radius:12px}
.net table{border-collapse:collapse;width:100%;font-size:12.5px}
.net th{text-align:start;background:var(--chip);color:var(--mut);padding:6px 12px;font-size:11px;text-transform:uppercase;letter-spacing:.6px}
.net td{padding:6px 12px;border-top:1px solid var(--line);font-family:ui-monospace,monospace;white-space:nowrap}
.net td.path{font-family:inherit;white-space:normal;overflow-wrap:anywhere}
.net tr.bad td{color:var(--bad);font-weight:700}.net td.m{font-weight:800}
.imgs{display:flex;gap:14px;flex-wrap:wrap;margin-top:14px}
.imgs figure{margin:0;text-align:center}
.imgs .frame{background:var(--chip);border:1px solid var(--line);border-radius:20px;padding:7px;transition:transform .15s,box-shadow .15s}
.imgs .frame:hover{transform:translateY(-3px);box-shadow:var(--shadow)}
.imgs img{height:232px;width:auto;max-width:180px;border-radius:14px;border:1px solid var(--line);cursor:zoom-in;display:block;background:#fff}
.imgs figcaption{font-size:11.5px;color:var(--mut);margin-top:7px;font-weight:600}
.empty{background:var(--card);border:1px dashed var(--line);border-radius:16px;padding:36px;text-align:center;color:var(--mut)}
#zoom{position:fixed;inset:0;background:#070b12e6;display:none;flex-direction:column;align-items:center;justify-content:center;gap:12px;z-index:9;padding:20px}
#zoom img{max-height:86vh;max-width:94vw;border-radius:16px;box-shadow:0 20px 60px #000}
#zoom .cap{color:#dbe7ee;font-size:13px;font-weight:600}
#zoom .x{position:absolute;top:16px;inset-inline-end:20px;width:40px;height:40px;border-radius:50%;border:1px solid #ffffff3a;background:#ffffff14;color:#fff;font-size:20px;cursor:pointer}
footer{color:var(--mut);text-align:center;font-size:12.5px;padding:10px 24px 30px}
@media(max-width:700px){header{padding:18px 20px 64px}.hero h1{font-size:25px}main{padding:0 14px 24px}.stats{grid-template-columns:repeat(2,1fr)}.search{margin-inline-start:0;width:100%}.search input{width:100%}.imgs img{height:190px}.step.depth1{margin-inline-start:12px}.step.depth2{margin-inline-start:24px}}
@media print{.toolbar,.back,#zoom{display:none!important}.steps::before{display:none}.step{box-shadow:none;break-inside:avoid}header{padding-bottom:28px}.stats{margin-top:16px}}
</style></head><body>
<header><div class="bar"><span class="logo">${_icon(_iconCheck)}</span><span class="wordmark">flowcheck<small>test report</small></span><a class="back" href="../index.html">&larr; All flows</a></div>
<div class="hero"><h1 dir="auto">${esc(r.flowName)}</h1>''');
  if (r.description != null) {
    b.writeln('<p dir="auto">${esc(r.description!)}</p>');
  }
  b.writeln(
      '<div class="meta"><span class="pill${ok ? '' : ' bad'}">${_icon(ok ? _iconCheck : _iconX)}${ok ? 'PASSED' : 'FAILED'}</span>'
      '<span class="mchip" dir="auto">${esc(meta)}</span></div></div></header><main>');
  b.writeln('<div class="stats">'
      '<div class="stat"><b>${r.steps.length}</b><span>steps</span></div>'
      '<div class="stat ok"><b>${r.passed}</b><span>passed</span></div>'
      '<div class="stat warn"><b>${r.warned}</b><span>warnings</span></div>'
      '<div class="stat bad"><b>${r.failed}</b><span>failed</span></div>'
      '<div class="stat"><b>${r.problems}</b><span>problems</span></div></div>');
  b.writeln(
      '<div class="segs" role="img" aria-label="${pct(r.passed)} percent passed">'
      '<i class="p" style="width:${pct(r.passed)}%"></i>'
      '<i class="w" style="width:${pct(r.warned)}%"></i>'
      '<i class="f" style="width:${pct(r.failed)}%"></i>'
      '<i class="s" style="width:${pct(r.skipped)}%"></i></div>');
  if (hasVideo) {
    b.writeln(
        '<details class="video"><summary>Run video</summary><video src="run.mp4" controls muted playsinline></video></details>');
  }
  b.writeln(
      '<div class="toolbar"><div class="filters" role="group" aria-label="Filter steps">'
      '<button class="on" data-f="all">All<span class="n">${r.steps.length}</span></button>'
      '<button data-f="fail">Failed<span class="n">${r.failed}</span></button>'
      '<button data-f="warn">Warnings<span class="n">${r.warned}</span></button>'
      '<button data-f="pass">Passed<span class="n">${r.passed}</span></button></div>'
      '<label class="search"><svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"><circle cx="11" cy="11" r="7"/><path d="M20 20l-3.5-3.5"/></svg>'
      '<input id="q" type="search" placeholder="Search steps…" aria-label="Search steps"></label></div>');
  if (r.steps.isEmpty) {
    b.writeln('<div class="empty">No steps recorded.</div>');
  } else {
    b.writeln('<div class="steps">');
    for (final s in r.steps) {
      final icon = _statusIcon[s.status] ?? _iconSkip;
      b.writeln(
          '<section class="step ${s.status} depth${s.depth.clamp(0, 2)}" data-s="${s.status}">'
          '<div class="head"><span class="node ${s.status}">${_icon(icon)}</span>'
          '<span class="stepno">${esc(s.path)}</span>'
          '<h3 dir="auto">${esc(s.description)}</h3>'
          '<span class="ms">${_icon(_iconBolt)}${s.ms} ms</span>'
          '<span class="stag ${s.status}">${_statusLabel[s.status] ?? s.status}</span></div>');
      b.writeln('<div class="body">');
      if (s.error != null)
        b.writeln('<div class="err" dir="auto">${esc(s.error!)}</div>');
      for (final p in s.problems) {
        b.writeln(
            '<div class="p${p.fails ? ' f' : ''}" dir="auto"><span class="kind">${esc(p.kind)}</span>'
            '<span class="msg">${esc(p.message)}</span>'
            '${p.widget != null ? '<span class="meta2">· ${esc(p.widget!)}</span>' : ''}'
            '${p.variant != null ? '<span class="meta2">· ${esc(p.variant!)}</span>' : ''}</div>');
      }
      final chips = <String>[
        for (final d in s.device)
          '<span class="mchip2 dev">${_icon(_iconPhone)}<span dir="auto">${esc(d)}</span></span>',
        if (s.waitedForDataMs > 0)
          '<span class="mchip2">${_icon(_iconClock)}waited ${s.waitedForDataMs} ms for data</span>',
        if (s.visualChange != null)
          '<span class="mchip2">${_icon(_iconImage)}visual change: ${s.visualChange!.toStringAsFixed(2)}% vs baseline</span>',
      ];
      if (chips.isNotEmpty)
        b.writeln('<div class="chips">${chips.join()}</div>');
      if (s.network.isNotEmpty) {
        b.writeln(
            '<details class="net"><summary>${_icon(_iconGlobe)}${s.network.length} API request(s)</summary>'
            '<div class="netwrap"><table><thead><tr><th>at</th><th>method</th><th>path</th><th>status</th><th>ms</th></tr></thead><tbody>');
        for (final n in s.network) {
          final st = n['status'];
          final offline = n['offline'] == true;
          final bad = offline || (st is int && st >= 400);
          final statusLabel = offline ? 'offline' : '${st ?? '…'}';
          final statusCell = offline
              ? '<td>offline</td>'
              : '<td class="${bad ? 'badcell' : ''}">$statusLabel</td>';
          b.writeln(
              '<tr class="${bad ? 'bad' : ''}"><td>+${n['at'] ?? '?'}ms</td>'
              '<td class="m">${esc('${n['method']}')}</td>'
              '<td class="path" dir="ltr">${esc('${n['path']}${n['query'] ?? ''}')}</td>'
              '$statusCell<td>${n['ms'] ?? '…'} ms</td></tr>');
        }
        b.writeln('</tbody></table></div></details>');
      }
      b.writeln('</div>'); // body
      if (s.screenshot != null || s.variants.isNotEmpty) {
        b.writeln('<div class="imgs">');
        if (s.screenshot != null) {
          b.writeln(
              '<figure><div class="frame"><img src="${shotName(s)}" loading="lazy" alt="Step ${esc(s.path)} screenshot"></div><figcaption>screen</figcaption></figure>');
        }
        for (final v in s.variants.keys) {
          b.writeln(
              '<figure><div class="frame"><img src="${variantName(s, v)}" loading="lazy" alt="Step ${esc(s.path)} at ${esc(v)}"></div><figcaption>${esc(v)}</figcaption></figure>');
        }
        b.writeln('</div>');
      }
      b.writeln('</section>');
    }
    b.writeln('</div>'); // steps
  }
  b.writeln(
      '''</main><div id="zoom" role="dialog" aria-label="Screenshot"><button class="x" aria-label="Close">&times;</button><img alt=""><div class="cap"></div></div>
<footer>flowcheck · ${esc(r.flowName)} · ${(r.duration.inMilliseconds / 1000).toStringAsFixed(1)}s</footer>
<script>
let cur='all',q='';
function apply(){document.querySelectorAll('.step').forEach(s=>{const f=cur==='all'||s.dataset.s===cur;const t=!q||s.textContent.toLowerCase().includes(q);s.style.display=(f&&t)?'':'none'})}
document.querySelectorAll('.filters button').forEach(b=>b.onclick=()=>{document.querySelectorAll('.filters button').forEach(x=>x.classList.remove('on'));b.classList.add('on');cur=b.dataset.f;apply()});
const qi=document.getElementById('q');if(qi)qi.oninput=()=>{q=qi.value.trim().toLowerCase();apply()};
const z=document.getElementById('zoom'),zi=z.querySelector('img'),zc=z.querySelector('.cap');
document.querySelectorAll('.imgs img').forEach(i=>i.onclick=()=>{zi.src=i.src;const f=i.closest('figure');zc.textContent=f?f.querySelector('figcaption').textContent:'';z.style.display='flex'});
function closeZoom(){z.style.display='none';zi.src=''}
z.onclick=e=>{if(e.target===z)closeZoom()};z.querySelector('.x').onclick=closeZoom;
document.addEventListener('keydown',e=>{if(e.key==='Escape')closeZoom()});
</script></body></html>''');
  return b.toString();
}
