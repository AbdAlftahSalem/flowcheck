import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flowcheck/src/capture/baseline.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Uint8List> _png(int w, int h, {int redFrom = -1}) async {
  final rec = ui.PictureRecorder();
  final c = ui.Canvas(rec);
  c.drawRect(ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), ui.Paint()..color = const ui.Color(0xFFFFFFFF));
  if (redFrom >= 0) {
    c.drawRect(ui.Rect.fromLTWH(0, redFrom.toDouble(), w.toDouble(), (h - redFrom).toDouble()),
        ui.Paint()..color = const ui.Color(0xFFFF0000));
  }
  final img = await rec.endRecording().toImage(w, h);
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('fc_baseline'));
  tearDown(() => tmp.deleteSync(recursive: true));

  testWidgets('first run saves, same picture is 0%, a change is measured', (t) async {
    await t.runAsync(() async {
      final b = Baseline(tmp.path);
      final plain = await _png(100, 100);
      expect(await b.compare('s1', plain), isNull, reason: 'first run saves the picture');
      expect(File('${tmp.path}/s1.png').existsSync(), isTrue);

      final same = await b.compare('s1', plain);
      expect(same!.percentChanged, 0);
      expect(same.diffPng, isNull);

      final changed = await b.compare('s1', await _png(100, 100, redFrom: 75));
      expect(changed!.percentChanged, closeTo(25, 0.5));
      expect(changed.diffPng, isNotNull);
    });
  });

  testWidgets('a different size is reported as 100% with both sizes', (t) async {
    await t.runAsync(() async {
      final b = Baseline(tmp.path);
      await b.compare('s', await _png(50, 50));
      final r = await b.compare('s', await _png(60, 50));
      expect(r!.percentChanged, 100);
      expect(r.sizeChanged, '50×50 → 60×50');
    });
  });

  testWidgets('update writes the new picture instead of comparing', (t) async {
    await t.runAsync(() async {
      await Baseline(tmp.path).compare('s', await _png(40, 40));
      final up = Baseline(tmp.path, update: true);
      expect(await up.compare('s', await _png(40, 40, redFrom: 0)), isNull);
      final r = await Baseline(tmp.path).compare('s', await _png(40, 40, redFrom: 0));
      expect(r!.percentChanged, 0);
    });
  });

  test('keyFor makes a file-safe name and keeps Arabic', () {
    expect(Baseline.keyFor('9.2', 'tap «حفظ» now!'), '9-2_tap_حفظ_now_');
  });
}
