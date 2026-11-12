import 'dart:convert';

import '../capture/frame_recorder.dart';
import 'flow_report.dart';
import 'html_writer.dart';
import 'junit_writer.dart';

/// Every file of one flow's report, as path → bytes (or text), ready to be written
/// on this machine or sent from the phone to the computer.
Map<String, Object> reportFiles(FlowReport r, List<Frame> frames) {
  final out = <String, Object>{};
  for (final s in r.steps) {
    if (s.screenshot != null) out[shotName(s)] = s.screenshot!;
    for (final e in s.variants.entries) {
      out[variantName(s, e.key)] = e.value;
    }
  }
  for (var i = 0; i < frames.length; i++) {
    out['frames/f_${i.toString().padLeft(5, '0')}.png'] = frames[i].png;
  }
  out['report.json'] = const JsonEncoder.withIndent('  ').convert(r.toJson());
  out['report.html'] = toHtml(r, hasVideo: frames.isNotEmpty);
  out['junit.xml'] = toJUnit([r]);
  return out;
}
