import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// One video frame: which step it belongs to and the PNG bytes.
class Frame {
  Frame(this.step, this.png);
  final int step;
  final Uint8List png;
}

/// Takes screenshots of the app from inside (no screen recorder needed), and
/// draws a ring where the last tap landed so the video shows what was pressed.
class FrameRecorder {
  FrameRecorder(this.tester, {this.enabled = true, this.everyMs = 180, this.maxFrames = 900, this.frameScale = 0.5, this.drawTap = true});

  /// Paint the ring on frames ourselves (when the live ring is off, so videos still show taps).
  final bool drawTap;

  /// Video frames are smaller than step screenshots (they travel from the phone).
  final double frameScale;

  final WidgetTester tester;
  final bool enabled;
  final int everyMs;
  final int maxFrames;

  final List<Frame> frames = [];
  int step = 0;
  Offset? _tap;
  DateTime _tapAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);

  /// Shows a ring at [p] (logical pixels) for the next second of frames.
  void markTap(Offset p) {
    _tap = p;
    _tapAt = DateTime.now();
  }

  bool _capped = false;

  Future<void> tick({bool force = false}) async {
    if (!enabled) return;
    if (frames.length >= maxFrames) {
      if (!_capped) {
        _capped = true;
        print('FLOWCHECK video: $maxFrames frames reached '
            '(~${(maxFrames * everyMs / 1000).round()}s), the rest of this flow is not recorded');
      }
      return;
    }
    final now = DateTime.now();
    if (!force && now.difference(_last).inMilliseconds < everyMs) return;
    _last = now;
    final png = await capture(withTap: true, scale: frameScale);
    if (png != null) frames.add(Frame(step, png));
  }

  /// A PNG of the current screen; with [withTap], the tap ring drawn on it.
  Future<Uint8List?> capture({bool withTap = false, double scale = 1.0}) async {
    try {
      final view = tester.binding.renderViews.first;
      // ignore: invalid_use_of_protected_member
      final layer = view.debugLayer as OffsetLayer?;
      if (layer == null) return null;
      final size = view.size;
      final ratio = (size.width > 700 ? 0.6 : 1.0) * scale;
      final showTap = drawTap && withTap && _tap != null && DateTime.now().difference(_tapAt).inMilliseconds < 1000;
      final tap = _tap;
      return await tester.runAsync<Uint8List?>(() async {
        var img = await layer.toImage(Offset.zero & size, pixelRatio: ratio);
        if (showTap && tap != null) {
          final rec = ui.PictureRecorder();
          final c = Canvas(rec);
          c.drawImage(img, Offset.zero, Paint());
          final center = tap * ratio;
          c.drawCircle(center, 26 * ratio, Paint()..color = const Color(0x552979FF));
          c.drawCircle(
            center,
            26 * ratio,
            Paint()
              ..color = const Color(0xFF2979FF)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4 * ratio,
          );
          final marked = await rec.endRecording().toImage(img.width, img.height);
          img.dispose();
          img = marked;
        }
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        img.dispose();
        return data?.buffer.asUint8List();
      });
    } catch (_) {
      return null;
    }
  }
}
