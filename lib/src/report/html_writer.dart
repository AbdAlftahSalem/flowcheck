import 'dart:convert';

import 'flow_report.dart';
import 'step_result.dart';

/// File name of a step's screenshot inside the report folder.
String shotName(StepResult s) => 'shots/step_${s.path.replaceAll('.', '_').padLeft(2, '0')}.png';

/// File name of a step's screenshot at another size / text scale.
String variantName(StepResult s, String label) =>
    'shots/step_${s.path.replaceAll('.', '_').padLeft(2, '0')}__${label.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}.png';

/// One self-contained HTML page per flow: summary, video, every step with its
/// screenshot and problems. Filter by failed / warnings; tap a picture to zoom.
String toHtml(FlowReport r, {bool hasVideo = false}) {
  final esc = const HtmlEscape().convert;
  final ok = r.failed == 0;
  final b = StringBuffer();
  b.writeln('''<!doctype html><html><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>flowcheck · ${esc(r.flowName)}</title>
<style>
:root{--ok:#12a36a;--warn:#d08a00;--bad:#e0413a;--skip:#9aa0a6;--bg:#f4f6f8;--card:#fff;--ink:#14171a;--mut:#667}
*{box-sizing:border-box}body{margin:0;font:15px/1.5 Inter,system-ui,-apple-system,"Segoe UI","Noto Sans Arabic",sans-serif;background:var(--bg);color:var(--ink)}
header{background:#0f1720;color:#fff;padding:28px 32px 64px}header h1{margin:0;font-size:24px}header p{margin:6px 0 0;color:#aab}
.badge{display:inline-block;padding:4px 12px;border-radius:99px;font-weight:700;font-size:13px;margin-top:12px;background:${ok ? 'var(--ok)' : 'var(--bad)'}}
main{max-width:1100px;margin:0 auto;padding:0 24px 24px}
.stats{display:grid;grid-template-columns:repeat(5,1fr);gap:12px;margin:-40px 0 20px}
.stat{background:var(--card);border-radius:14px;padding:14px 16px;box-shadow:0 1px 3px #0002}.stat b{font-size:24px;display:block}.stat span{color:var(--mut);font-size:13px}
.filters{margin:8px 0 14px;display:flex;gap:8px}.filters button{border:0;background:#e6e9ee;border-radius:99px;padding:6px 14px;cursor:pointer;font:inherit}.filters button.on{background:#0f1720;color:#fff}
video{width:100%;max-width:360px;border-radius:14px;display:block;margin:0 auto 20px;box-shadow:0 2px 10px #0003}
.step{background:var(--card);border-radius:14px;padding:14px 16px;margin:10px 0;display:flex;gap:16px;box-shadow:0 1px 2px #0001;border-inline-start:5px solid var(--ok)}
.step.warn{border-color:var(--warn)}.step.fail{border-color:var(--bad)}.step.skip{border-color:var(--skip);opacity:.6}
.step .n{font-weight:700;min-width:52px;color:var(--mut)}.step .d{flex:1;min-width:0}.step h3{margin:0;font-size:15px}.net{margin:6px 0;font-size:12px}.net summary{cursor:pointer;color:#2979ff}.net table{border-collapse:collapse;margin-top:4px}.net td{padding:2px 8px;border-bottom:1px solid #eee;font-family:monospace}.net tr.bad td{color:#c62828}.dev{font-size:12px;color:#6a1b9a;margin:3px 0}.net-wait{font-size:12px;color:#777}.ms{color:var(--mut);font-size:12px;margin-inline-start:6px;font-weight:400}
.p{font-size:13px;margin-top:6px;padding:6px 10px;border-radius:8px;background:#fff6e0}.p.f{background:#fde8e7}.p i{color:var(--mut)}
.err{font-size:13px;margin-top:6px;color:var(--bad);font-family:ui-monospace,monospace}
.imgs{display:flex;gap:8px;flex-wrap:wrap}.imgs figure{margin:0;text-align:center;font-size:11px;color:var(--mut)}
.imgs img{width:150px;border-radius:10px;border:1px solid #dde;cursor:zoom-in;display:block}
.depth1{margin-inline-start:28px}.depth2{margin-inline-start:56px}
#zoom{position:fixed;inset:0;background:#000c;display:none;align-items:center;justify-content:center;z-index:9}#zoom img{max-height:94vh;max-width:94vw;border-radius:12px}
footer{color:var(--mut);text-align:center;font-size:12px;padding:24px}
@media(max-width:700px){.stats{grid-template-columns:repeat(3,1fr)}.step{flex-wrap:wrap}.imgs img{width:110px}}
</style></head><body>
<header><h1 dir="auto">${esc(r.flowName)}</h1>${r.description != null ? '<p dir="auto">${esc(r.description!)}</p>' : ''}
<p>${esc(r.device.entries.map((e) => '${e.key}: ${e.value}').join(' · '))} · ${(r.duration.inMilliseconds / 1000).toStringAsFixed(1)}s · ${esc(r.started.toLocal().toString().substring(0, 19))}</p>
<span class="badge">${ok ? 'PASSED' : 'FAILED'}</span></header><main>
<div class="stats">
<div class="stat"><b>${r.steps.length}</b><span>steps</span></div>
<div class="stat"><b style="color:var(--ok)">${r.passed}</b><span>passed</span></div>
<div class="stat"><b style="color:var(--warn)">${r.warned}</b><span>warnings</span></div>
<div class="stat"><b style="color:var(--bad)">${r.failed}</b><span>failed</span></div>
<div class="stat"><b>${r.problems}</b><span>problems</span></div></div>''');
  if (hasVideo) b.writeln('<video src="run.mp4" controls muted playsinline></video>');
  b.writeln('<div class="filters"><button class="on" data-f="all">All</button><button data-f="fail">Failed</button><button data-f="warn">Warnings</button></div>');
  for (final s in r.steps) {
    b.writeln('<div class="step ${s.status} depth${s.depth.clamp(0, 2)}" data-s="${s.status}"><div class="n">${{'pass': '✅', 'warn': '⚠️', 'fail': '❌', 'skip': '⏭️'}[s.status]} ${esc(s.path)}</div><div class="d">');
    b.writeln('<h3 dir="auto">${esc(s.description)}<span class="ms">${s.ms} ms</span></h3>');
    if (s.error != null) b.writeln('<div class="err" dir="auto">${esc(s.error!)}</div>');
    for (final p in s.problems) {
      b.writeln('<div class="p${p.fails ? ' f' : ''}" dir="auto"><b>${esc(p.kind)}</b> ${esc(p.message)}'
          '${p.widget != null ? ' <i>· ${esc(p.widget!)}</i>' : ''}${p.variant != null ? ' <i>· ${esc(p.variant!)}</i>' : ''}</div>');
    }
    for (final d in s.device) {
      b.writeln('<div class="dev" dir="auto">📱 ${esc(d)}</div>');
    }
    if (s.waitedForDataMs > 0) b.writeln('<div class="net-wait">⏳ waited ${s.waitedForDataMs} ms for data</div>');
    if (s.visualChange != null) b.writeln('<div class="net-wait">🖼️ visual change: ${s.visualChange!.toStringAsFixed(2)}% vs baseline</div>');
    if (s.network.isNotEmpty) {
      b.writeln('<details class="net"><summary>🌐 ${s.network.length} API request(s)</summary><table>');
      for (final n in s.network) {
        final st = n['status'];
        final offline = n['offline'] == true;
        final bad = offline || (st is int && st >= 400);
        final statusLabel = offline ? 'offline' : '${st ?? '…'}';
        b.writeln('<tr class="${bad ? 'bad' : ''}"><td>+${n['at'] ?? '?'}ms</td><td>${esc('${n['method']}')}</td><td dir="ltr">${esc('${n['path']}${n['query'] ?? ''}')}</td>'
            '<td>$statusLabel</td><td>${n['ms'] ?? '…'} ms</td></tr>');
      }
      b.writeln('</table></details>');
    }
    b.writeln('</div><div class="imgs">');
    if (s.screenshot != null) b.writeln('<figure><img src="${shotName(s)}" loading="lazy"><figcaption>screen</figcaption></figure>');
    for (final v in s.variants.keys) {
      b.writeln('<figure><img src="${variantName(s, v)}" loading="lazy"><figcaption>${esc(v)}</figcaption></figure>');
    }
    b.writeln('</div></div>');
  }
  b.writeln('''</main><div id="zoom"><img></div><footer>made by flowcheck</footer>
<script>
document.querySelectorAll('.filters button').forEach(b=>b.onclick=()=>{document.querySelectorAll('.filters button').forEach(x=>x.classList.remove('on'));b.classList.add('on');const f=b.dataset.f;document.querySelectorAll('.step').forEach(s=>s.style.display=(f==='all'||s.dataset.s===f)?'':'none')});
const z=document.getElementById('zoom');document.querySelectorAll('.imgs img').forEach(i=>i.onclick=()=>{z.querySelector('img').src=i.src;z.style.display='flex'});z.onclick=()=>z.style.display='none';
</script></body></html>''');
  return b.toString();
}
