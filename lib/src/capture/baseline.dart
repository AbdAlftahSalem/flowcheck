import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Compares each step's screenshot with the one from an approved earlier run.
///
/// The first run writes the pictures into the baseline folder. Later runs
/// compare pixel by pixel and report how much of the screen changed, with a
/// picture of the changed pixels in red. `--update-baseline` (or the flow
/// setting `"update_baseline": true`) accepts the new pictures.
///
/// Files only: a run on a phone has no project folder, so it skips this.
class Baseline {
  Baseline(this.dir, {this.update = false, this.threshold = 0.5, this.tolerance = 24});

  /// Folder of approved pictures, e.g. "flowcheck/baseline/<flow>".
  final String dir;

  /// Write the new picture instead of comparing.
  final bool update;

  /// Percent of the screen that may change before it is a `visual_change`.
  final double threshold;

  /// Per-channel difference (0–255) a pixel may have and still count as the
  /// same, so font antialiasing and shadows do not count as a change.
  final int tolerance;

  static String keyFor(String path, String description) {
    final clean = description.replaceAll(RegExp(r'[^A-Za-z0-9\u0600-\u06FF]+'), '_');
    // Cut on whole code points, so a name never ends inside an emoji.
    final points = clean.runes.toList();
    final short =
        points.length > 40 ? String.fromCharCodes(points.take(40)) : clean;
    return '${path.replaceAll('.', '-')}_$short';
  }

  /// Returns null when there was nothing to compare (first run, or update).
  Future<BaselineResult?> compare(String key, Uint8List png) async {
    final f = File('$dir/$key.png');
    if (update || !f.existsSync()) {
      f.parent.createSync(recursive: true);
      f.writeAsBytesSync(png);
      return null;
    }
    final old = f.readAsBytesSync();
    final a = await _rgba(old);
    final b = await _rgba(png);
    if (a.width != b.width || a.height != b.height) {
      return BaselineResult(100, null, sizeChanged: '${a.width}×${a.height} → ${b.width}×${b.height}');
    }
    var changed = 0;
    final diff = Uint8List(b.bytes.length);
    for (var i = 0; i < b.bytes.length; i += 4) {
      final d = (a.bytes[i] - b.bytes[i]).abs() > tolerance ||
          (a.bytes[i + 1] - b.bytes[i + 1]).abs() > tolerance ||
          (a.bytes[i + 2] - b.bytes[i + 2]).abs() > tolerance;
      if (d) {
        changed++;
        diff[i] = 255;
        diff[i + 3] = 255;
      } else {
        // The old picture faded, so the red pixels stand out.
        diff[i] = diff[i + 1] = diff[i + 2] = 200 + (b.bytes[i] ~/ 5);
        diff[i + 3] = 255;
      }
    }
    final pct = changed * 100 / (b.width * b.height);
    Uint8List? diffPng;
    if (changed > 0) diffPng = await _encode(diff, b.width, b.height);
    return BaselineResult(double.parse(pct.toStringAsFixed(2)), diffPng);
  }

  static Future<_Rgba> _rgba(Uint8List png) async {
    final codec = await ui.instantiateImageCodec(png);
    final frame = await codec.getNextFrame();
    final img = frame.image;
    final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    final out = _Rgba(img.width, img.height, data!.buffer.asUint8List());
    img.dispose();
    return out;
  }

  static Future<Uint8List> _encode(Uint8List rgba, int w, int h) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(rgba);
    final desc = ui.ImageDescriptor.raw(buffer, width: w, height: h, pixelFormat: ui.PixelFormat.rgba8888);
    final codec = await desc.instantiateCodec();
    final img = (await codec.getNextFrame()).image;
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return png!.buffer.asUint8List();
  }
}

class BaselineResult {
  BaselineResult(this.percentChanged, this.diffPng, {this.sizeChanged});
  final double percentChanged;
  final Uint8List? diffPng;
  final String? sizeChanged;
}

class _Rgba {
  _Rgba(this.width, this.height, this.bytes);
  final int width;
  final int height;
  final Uint8List bytes;
}
