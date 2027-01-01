// The profile photo's JPEG encoder: what it writes is a real JPEG that Flutter reads back close to the original.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fasting_app/core/jpeg.dart';
import 'package:flutter_test/flutter_test.dart';

Future<(Uint8List, int, int)> decode(Uint8List bytes) async {
  final c = await ui.instantiateImageCodec(bytes);
  final f = await c.getNextFrame();
  final d = await f.image.toByteData(format: ui.ImageByteFormat.rawRgba);
  return (d!.buffer.asUint8List(), f.image.width, f.image.height);
}

void main() {
  test('a gradient with shapes comes back as a JPEG of the same size, close to the original', () async {
    for (final (w, h) in [(256, 256), (37, 21)]) {
      final px = Uint8List(w * h * 4);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final i = (y * w + x) * 4;
          final inDot = (x - w / 2) * (x - w / 2) + (y - h / 2) * (y - h / 2) < (w / 4) * (w / 4);
          px[i] = inDot ? 250 : (x * 255 ~/ w);
          px[i + 1] = inDot ? 200 : (y * 255 ~/ h);
          px[i + 2] = inDot ? 30 : 128;
          px[i + 3] = 255;
        }
      }
      final jpg = encodeJpeg(px, w, h);
      expect(jpg.sublist(0, 2), [0xFF, 0xD8]);
      expect(jpg.sublist(jpg.length - 2), [0xFF, 0xD9]);
      final (back, bw, bh) = await decode(jpg);
      expect((bw, bh), (w, h));
      var err = 0.0;
      for (var i = 0; i < px.length; i++) {
        if (i % 4 == 3) continue;
        err += (px[i] - back[i]).abs();
      }
      final mean = err / (w * h * 3);
      expect(mean, lessThan(5), reason: '${w}x$h mean error per channel $mean');
      if (w == 256) expect(jpg.length, lessThan(40000), reason: 'small enough for the backup (${jpg.length} bytes)');
    }
  });
}
