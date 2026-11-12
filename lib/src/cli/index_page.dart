import 'dart:convert';

/// The landing page of a report folder: one card per flow.
String indexPage(List<Map<String, dynamic>> reports) {
  final esc = const HtmlEscape().convert;
  final cards = reports.map((r) {
    final ok = r['failed'] == 0;
    final slug = (r['flow'] as String).replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');
    return '<a class="c ${ok ? 'ok' : 'bad'}" href="$slug/report.html"><b dir="auto">${esc(r['flow'] as String)}</b>'
        '<span>✅ ${r['passed']} · ⚠️ ${r['warned']} · ❌ ${r['failed']} · ⏭️ ${r['skipped']}</span>'
        '<i>${((r['duration_ms'] as int) / 1000).toStringAsFixed(1)}s</i></a>';
  }).join('\n');
  final allOk = reports.every((r) => r['failed'] == 0);
  return '''<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>flowcheck report</title><style>
body{margin:0;font:15px/1.5 Inter,system-ui,sans-serif;background:#f4f6f8;color:#14171a}
header{background:#0f1720;color:#fff;padding:28px 32px}h1{margin:0}
main{max-width:900px;margin:0 auto;padding:24px;display:grid;gap:12px}
.c{display:flex;gap:16px;align-items:center;background:#fff;border-radius:14px;padding:16px 18px;text-decoration:none;color:inherit;box-shadow:0 1px 3px #0002;border-inline-start:6px solid #12a36a}
.c.bad{border-color:#e0413a}.c b{flex:1}.c i{color:#667;font-style:normal}
</style></head><body><header><h1>${allOk ? '✅ All flows passed' : '❌ Some flows failed'}</h1><p>${reports.length} flow(s)</p></header>
<main>$cards</main></body></html>''';
}
