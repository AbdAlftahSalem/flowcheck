import 'dart:convert';

import 'flow_report.dart';

/// JUnit XML, so CI (GitHub Actions, GitLab, Codemagic) shows each step as a test.
String toJUnit(List<FlowReport> reports) {
  final esc = const HtmlEscape(HtmlEscapeMode.attribute).convert;
  final b = StringBuffer('<?xml version="1.0" encoding="UTF-8"?>\n<testsuites>\n');
  for (final r in reports) {
    b.writeln('  <testsuite name="${esc(r.flowName)}" tests="${r.steps.length}" failures="${r.failed}" skipped="${r.skipped}" time="${(r.duration.inMilliseconds / 1000).toStringAsFixed(2)}">');
    for (final s in r.steps) {
      b.write('    <testcase name="${esc('${s.path} ${s.description}')}" classname="${esc(r.flowName)}" time="${(s.ms / 1000).toStringAsFixed(2)}"');
      if (s.status == 'pass') {
        b.writeln('/>');
        continue;
      }
      b.writeln('>');
      if (s.status == 'fail') {
        final msg = s.error ?? s.problems.where((p) => p.fails).map((p) => p.message).join('; ');
        b.writeln('      <failure message="${esc(msg)}"/>');
      } else if (s.status == 'skip') {
        b.writeln('      <skipped/>');
      }
      if (s.problems.isNotEmpty) {
        b.writeln('      <system-out>${esc(s.problems.map((p) => '${p.kind}: ${p.message}').join('\n'))}</system-out>');
      }
      b.writeln('    </testcase>');
    }
    b.writeln('  </testsuite>');
  }
  b.writeln('</testsuites>');
  return b.toString();
}

/// The same, from report.json files (the CLI side, after a run).
String junitFromJson(List<Map<String, dynamic>> reports) {
  final esc = const HtmlEscape(HtmlEscapeMode.attribute).convert;
  final b = StringBuffer('<?xml version="1.0" encoding="UTF-8"?>\n<testsuites>\n');
  for (final r in reports) {
    final steps = (r['steps'] as List).cast<Map<String, dynamic>>();
    b.writeln('  <testsuite name="${esc(r['flow'] as String)}" tests="${steps.length}" failures="${r['failed']}" skipped="${r['skipped']}" time="${((r['duration_ms'] as int) / 1000).toStringAsFixed(2)}">');
    for (final s in steps) {
      b.write('    <testcase name="${esc('${s['path']} ${s['description']}')}" classname="${esc(r['flow'] as String)}" time="${((s['ms'] as int) / 1000).toStringAsFixed(2)}"');
      final st = s['status'];
      if (st == 'pass') {
        b.writeln('/>');
        continue;
      }
      b.writeln('>');
      final problems = (s['problems'] as List).cast<Map<String, dynamic>>();
      if (st == 'fail') {
        final msg = s['error'] ?? problems.where((p) => p['fails'] == true).map((p) => p['message']).join('; ');
        b.writeln('      <failure message="${esc('$msg')}"/>');
      } else if (st == 'skip') {
        b.writeln('      <skipped/>');
      }
      if (problems.isNotEmpty) b.writeln('      <system-out>${esc(problems.map((p) => '${p['kind']}: ${p['message']}').join('\n'))}</system-out>');
      b.writeln('    </testcase>');
    }
    b.writeln('  </testsuite>');
  }
  b.writeln('</testsuites>');
  return b.toString();
}
