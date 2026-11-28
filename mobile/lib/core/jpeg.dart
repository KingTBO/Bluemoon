// A small baseline JPEG encoder, so a profile photo is stored as a small JPEG like the web app's (canvas.toDataURL('image/jpeg', .86))
// instead of a PNG several times larger in every backup. Flutter can decode JPEG but not write it. A port of jpeg-js's encoder
// (Andreas Ritter's JPEGEncoder, BSD licence): 4:4:4, standard quantisation and Huffman tables, quality 1 to 100.
import 'dart:typed_data';

const _zigZag = [
  0, 1, 5, 6, 14, 15, 27, 28, 2, 4, 7, 13, 16, 26, 29, 42,
  3, 8, 12, 17, 25, 30, 41, 43, 9, 11, 18, 24, 31, 40, 44, 53,
  10, 19, 23, 32, 39, 45, 52, 54, 20, 22, 33, 38, 46, 51, 55, 60,
  21, 34, 37, 47, 50, 56, 59, 61, 35, 36, 48, 49, 57, 58, 62, 63,
];

const _yqt = [
  16, 11, 10, 16, 24, 40, 51, 61, 12, 12, 14, 19, 26, 58, 60, 55,
  14, 13, 16, 24, 40, 57, 69, 56, 14, 17, 22, 29, 51, 87, 80, 62,
  18, 22, 37, 56, 68, 109, 103, 77, 24, 35, 55, 64, 81, 104, 113, 92,
  49, 64, 78, 87, 103, 121, 120, 101, 72, 92, 95, 98, 112, 100, 103, 99,
];
const _uvqt = [
  17, 18, 24, 47, 99, 99, 99, 99, 18, 21, 26, 66, 99, 99, 99, 99,
  24, 26, 56, 99, 99, 99, 99, 99, 47, 66, 99, 99, 99, 99, 99, 99,
  99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99,
  99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99,
];

const _dcLumCodes = [
  0, 0, 1, 5, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0,
  0,
];
const _dcLumVals = [
  0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11,
];
const _acLumCodes = [
  0, 0, 2, 1, 3, 3, 2, 4, 3, 5, 5, 4, 4, 0, 0, 1,
  125,
];
const _acLumVals = [
  1, 2, 3, 0, 4, 17, 5, 18, 33, 49, 65, 6, 19, 81, 97, 7,
  34, 113, 20, 50, 129, 145, 161, 8, 35, 66, 177, 193, 21, 82, 209, 240,
  36, 51, 98, 114, 130, 9, 10, 22, 23, 24, 25, 26, 37, 38, 39, 40,
  41, 42, 52, 53, 54, 55, 56, 57, 58, 67, 68, 69, 70, 71, 72, 73,
  74, 83, 84, 85, 86, 87, 88, 89, 90, 99, 100, 101, 102, 103, 104, 105,
  106, 115, 116, 117, 118, 119, 120, 121, 122, 131, 132, 133, 134, 135, 136, 137,
  138, 146, 147, 148, 149, 150, 151, 152, 153, 154, 162, 163, 164, 165, 166, 167,
  168, 169, 170, 178, 179, 180, 181, 182, 183, 184, 185, 186, 194, 195, 196, 197,
  198, 199, 200, 201, 202, 210, 211, 212, 213, 214, 215, 216, 217, 218, 225, 226,
  227, 228, 229, 230, 231, 232, 233, 234, 241, 242, 243, 244, 245, 246, 247, 248,
  249, 250,
];
const _dcChrCodes = [
  0, 0, 3, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0,
  0,
];
const _dcChrVals = [
  0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11,
];
const _acChrCodes = [
  0, 0, 2, 1, 2, 4, 4, 3, 4, 7, 5, 4, 4, 0, 1, 2,
  119,
];
const _acChrVals = [
  0, 1, 2, 3, 17, 4, 5, 33, 49, 6, 18, 65, 81, 7, 97, 113,
  19, 34, 50, 129, 8, 20, 66, 145, 161, 177, 193, 9, 35, 51, 82, 240,
  21, 98, 114, 209, 10, 22, 36, 52, 225, 37, 241, 23, 24, 25, 26, 38,
  39, 40, 41, 42, 53, 54, 55, 56, 57, 58, 67, 68, 69, 70, 71, 72,
  73, 74, 83, 84, 85, 86, 87, 88, 89, 90, 99, 100, 101, 102, 103, 104,
  105, 106, 115, 116, 117, 118, 119, 120, 121, 122, 130, 131, 132, 133, 134, 135,
  136, 137, 138, 146, 147, 148, 149, 150, 151, 152, 153, 154, 162, 163, 164, 165,
  166, 167, 168, 169, 170, 178, 179, 180, 181, 182, 183, 184, 185, 186, 194, 195,
  196, 197, 198, 199, 200, 201, 202, 210, 211, 212, 213, 214, 215, 216, 217, 218,
  226, 227, 228, 229, 230, 231, 232, 233, 234, 242, 243, 244, 245, 246, 247, 248,
  249, 250,
];

const _aasf = [1.0, 1.387039845, 1.306562965, 1.175875602, 1.0, 0.785694958, 0.5411961, 0.275899379];

/// A Huffman table: for each symbol, its code and its length in bits.
List<(int, int)> _huff(List<int> codes, List<int> vals) {
  final t = List<(int, int)>.filled(256, (0, 0));
  var code = 0, at = 0;
  for (var k = 1; k <= 16; k++) {
    for (var j = 1; j <= codes[k]; j++) {
      t[vals[at++]] = (code, k);
      code++;
    }
    code *= 2;
  }
  return t;
}

final _yDc = _huff(_dcLumCodes, _dcLumVals), _uvDc = _huff(_dcChrCodes, _dcChrVals);
final _yAc = _huff(_acLumCodes, _acLumVals), _uvAc = _huff(_acChrCodes, _acChrVals);

/// How many bits a coefficient takes, and those bits (negative numbers in one's complement, as JPEG wants).
(int, int) _bits(int v) {
  if (v == 0) return (0, 0);
  final a = v.abs();
  final n = a.bitLength;
  return (v > 0 ? v : v + (1 << n) - 1, n);
}

class _Out {
  final b = BytesBuilder(copy: false);
  int _byte = 0, _pos = 7;
  void byte(int v) => b.addByte(v & 255);
  void word(int v) {
    byte(v >> 8);
    byte(v);
  }

  void bits((int, int) c) {
    final (value, len) = c;
    for (var p = len - 1; p >= 0; p--) {
      if (value & (1 << p) != 0) _byte |= 1 << _pos;
      _pos--;
      if (_pos < 0) {
        byte(_byte);
        if (_byte == 255) byte(0); // a 0xFF in the data is followed by a 0 so it isn't read as a marker
        _pos = 7;
        _byte = 0;
      }
    }
  }

  void flush() {
    if (_pos < 7) bits(((1 << (_pos + 1)) - 1, _pos + 1));
  }
}

/// [rgba]: width x height pixels, 4 bytes each, alpha ignored. [quality]: 1 to 100, as in canvas.toDataURL's 0 to 1 times 100.
Uint8List encodeJpeg(Uint8List rgba, int width, int height, {int quality = 86}) {
  final q = quality.clamp(1, 100);
  final sf = q < 50 ? 5000 ~/ q : 200 - q * 2;
  final yT = List<int>.filled(64, 0), uvT = List<int>.filled(64, 0);
  for (var i = 0; i < 64; i++) {
    yT[_zigZag[i]] = ((_yqt[i] * sf + 50) ~/ 100).clamp(1, 255);
    uvT[_zigZag[i]] = ((_uvqt[i] * sf + 50) ~/ 100).clamp(1, 255);
  }
  final fy = Float64List(64), fuv = Float64List(64);
  for (var r = 0, k = 0; r < 8; r++) {
    for (var c = 0; c < 8; c++, k++) {
      fy[k] = 1 / (yT[_zigZag[k]] * _aasf[r] * _aasf[c] * 8);
      fuv[k] = 1 / (uvT[_zigZag[k]] * _aasf[r] * _aasf[c] * 8);
    }
  }

  final o = _Out();
  o.word(0xFFD8); // start of image
  // JFIF header
  o.word(0xFFE0);
  o.word(16);
  for (final c in [74, 70, 73, 70, 0, 1, 1, 0]) {
    o.byte(c);
  }
  o.word(1);
  o.word(1);
  o.byte(0);
  o.byte(0);
  // quantisation tables, in zigzag order
  o.word(0xFFDB);
  o.word(132);
  o.byte(0);
  for (final v in yT) {
    o.byte(v);
  }
  o.byte(1);
  for (final v in uvT) {
    o.byte(v);
  }
  // frame: 8-bit, three components, no subsampling
  o.word(0xFFC0);
  o.word(17);
  o.byte(8);
  o.word(height);
  o.word(width);
  o.byte(3);
  for (final c in [1, 0x11, 0, 2, 0x11, 1, 3, 0x11, 1]) {
    o.byte(c);
  }
  // Huffman tables
  o.word(0xFFC4);
  o.word(418);
  void table(int id, List<int> codes, List<int> vals) {
    o.byte(id);
    for (var i = 1; i <= 16; i++) {
      o.byte(codes[i]);
    }
    for (final v in vals) {
      o.byte(v);
    }
  }

  table(0, _dcLumCodes, _dcLumVals);
  table(0x10, _acLumCodes, _acLumVals);
  table(1, _dcChrCodes, _dcChrVals);
  table(0x11, _acChrCodes, _acChrVals);
  // start of scan
  o.word(0xFFDA);
  o.word(12);
  for (final c in [3, 1, 0, 2, 0x11, 3, 0x11, 0, 0x3F, 0]) {
    o.byte(c);
  }

  final yd = Float64List(64), ud = Float64List(64), vd = Float64List(64);
  final du = Int32List(64), qz = Int32List(64);
  int block(Float64List d, Float64List f, int dc, List<(int, int)> hdc, List<(int, int)> hac) {
    _fdct(d);
    for (var i = 0; i < 64; i++) {
      final v = d[i] * f[i];
      qz[i] = v > 0 ? (v + .5).toInt() : (v - .5).toInt();
    }
    for (var j = 0; j < 64; j++) {
      du[_zigZag[j]] = qz[j];
    }
    final diff = du[0] - dc;
    if (diff == 0) {
      o.bits(hdc[0]);
    } else {
      final b = _bits(diff);
      o.bits(hdc[b.$2]);
      o.bits(b);
    }
    var end = 63;
    while (end > 0 && du[end] == 0) {
      end--;
    }
    if (end == 0) {
      o.bits(hac[0]);
      return du[0];
    }
    var i = 1;
    while (i <= end) {
      final start = i;
      while (du[i] == 0 && i <= end) {
        i++;
      }
      var zeros = i - start;
      if (zeros >= 16) {
        for (var m = 1; m <= zeros >> 4; m++) {
          o.bits(hac[0xF0]);
        }
        zeros &= 15;
      }
      final b = _bits(du[i]);
      o.bits(hac[(zeros << 4) + b.$2]);
      o.bits(b);
      i++;
    }
    if (end != 63) o.bits(hac[0]);
    return du[0];
  }

  var dcY = 0, dcU = 0, dcV = 0;
  for (var y = 0; y < height; y += 8) {
    for (var x = 0; x < width; x += 8) {
      for (var p = 0; p < 64; p++) {
        // past the right or bottom edge, the last row or column repeats
        final py = (y + (p >> 3)).clamp(0, height - 1), px = (x + (p & 7)).clamp(0, width - 1);
        final i = (py * width + px) * 4;
        final r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
        yd[p] = ((19595 * r + 38470 * g + 7471 * b + 32768) >> 16) - 128.0;
        ud[p] = ((-11059 * r - 21709 * g + 32768 * b + 8421375) >> 16) - 128.0;
        vd[p] = ((32768 * r - 27439 * g - 5329 * b + 8421375) >> 16) - 128.0;
      }
      dcY = block(yd, fy, dcY, _yDc, _yAc);
      dcU = block(ud, fuv, dcU, _uvDc, _uvAc);
      dcV = block(vd, fuv, dcV, _uvDc, _uvAc);
    }
  }
  o.flush();
  o.word(0xFFD9); // end of image
  return o.b.toBytes();
}

/// The forward DCT (AAN), in place: rows, then columns.
void _fdct(Float64List d) {
  for (var pass = 0; pass < 2; pass++) {
    final step = pass == 0 ? 1 : 8, next = pass == 0 ? 8 : 1;
    for (var n = 0, o = 0; n < 8; n++, o += next) {
      final d0 = d[o], d1 = d[o + step], d2 = d[o + 2 * step], d3 = d[o + 3 * step];
      final d4 = d[o + 4 * step], d5 = d[o + 5 * step], d6 = d[o + 6 * step], d7 = d[o + 7 * step];
      final t0 = d0 + d7, t7 = d0 - d7, t1 = d1 + d6, t6 = d1 - d6, t2 = d2 + d5, t5 = d2 - d5, t3 = d3 + d4, t4 = d3 - d4;
      var t10 = t0 + t3, t11 = t1 + t2, t12 = t1 - t2;
      final t13 = t0 - t3;
      d[o] = t10 + t11;
      d[o + 4 * step] = t10 - t11;
      final z1 = (t12 + t13) * 0.707106781;
      d[o + 2 * step] = t13 + z1;
      d[o + 6 * step] = t13 - z1;
      t10 = t4 + t5;
      t11 = t5 + t6;
      t12 = t6 + t7;
      final z5 = (t10 - t12) * 0.382683433, z2 = 0.5411961 * t10 + z5, z4 = 1.306562965 * t12 + z5, z3 = t11 * 0.707106781;
      final z11 = t7 + z3, z13 = t7 - z3;
      d[o + 5 * step] = z13 + z2;
      d[o + 3 * step] = z13 - z2;
      d[o + step] = z11 + z4;
      d[o + 7 * step] = z11 - z4;
    }
  }
}
