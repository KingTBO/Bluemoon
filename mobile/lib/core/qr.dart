// A small QR code encoder for the Friends invite link, a port of the web app's js/qr.js (byte mode, error correction M,
// versions 1 to 10, so up to 213 bytes). qrMatrix(text) gives rows of true (dark) and false. test/friends_test.dart checks it
// gives the very same squares as the web app's, which tests/qr.test.js decodes with an independent QR reader.
import 'dart:convert';

const _eccPerBlock = [0, 10, 16, 26, 18, 24, 16, 18, 22, 22, 26], _blocks = [0, 1, 1, 2, 2, 4, 4, 4, 5, 5, 5];

int _rawModules(int v) {
  var r = (16 * v + 128) * v + 64;
  if (v >= 2) {
    final n = v ~/ 7 + 2;
    r -= (25 * n - 10) * n - 55;
    if (v >= 7) r -= 36;
  }
  return r;
}

int _dataCodewords(int v) => _rawModules(v) ~/ 8 - _eccPerBlock[v] * _blocks[v];

int _mul(int x, int y) {
  var z = 0;
  for (var i = 7; i >= 0; i--) {
    z = ((z << 1) ^ ((z >> 7) * 0x11D)) & 0x1FF;
    z ^= ((y >> i) & 1) * x;
  }
  return z & 255;
}

List<int> _rsGen(int d) {
  final r = List.filled(d, 0);
  r[d - 1] = 1;
  var root = 1;
  for (var i = 0; i < d; i++) {
    for (var j = 0; j < d; j++) {
      r[j] = _mul(r[j], root);
      if (j + 1 < d) r[j] ^= r[j + 1];
    }
    root = _mul(root, 2);
  }
  return r;
}

List<int> _rsRem(List<int> data, List<int> gen) {
  var r = List.filled(gen.length, 0);
  for (final b in data) {
    final f = b ^ r.first;
    r = [...r.sublist(1), 0];
    for (var i = 0; i < gen.length; i++) {
      r[i] ^= _mul(gen[i], f);
    }
  }
  return r;
}

({int v, List<int> codewords}) _encode(String text) {
  final bytes = utf8.encode(text);
  var v = 1, cap = 0;
  for (; v <= 10; v++) {
    cap = _dataCodewords(v);
    if (4 + (v < 10 ? 8 : 16) + bytes.length * 8 <= cap * 8) break;
  }
  if (v > 10) throw ArgumentError('too long for this QR code');
  final bits = <int>[];
  void put(int val, int n) {
    for (var i = n - 1; i >= 0; i--) {
      bits.add((val >> i) & 1);
    }
  }

  put(4, 4);
  put(bytes.length, v < 10 ? 8 : 16);
  for (final b in bytes) {
    put(b, 8);
  }
  final t = cap * 8 - bits.length;
  put(0, t < 4 ? t : 4);
  while (bits.length % 8 != 0) {
    bits.add(0);
  }
  for (var pad = 0xEC; bits.length < cap * 8; pad ^= 0xEC ^ 0x11) {
    put(pad, 8);
  }
  final data = <int>[];
  for (var i = 0; i < bits.length; i += 8) {
    var b = 0;
    for (var k = 0; k < 8; k++) {
      b = (b << 1) | bits[i + k];
    }
    data.add(b);
  }
  final nb = _blocks[v], ecl = _eccPerBlock[v], raw = _rawModules(v) ~/ 8, shortN = nb - raw % nb, shortLen = raw ~/ nb, gen = _rsGen(ecl);
  final blocks = <List<int>>[];
  var off = 0;
  for (var i = 0; i < nb; i++) {
    final len = shortLen - ecl + (i < shortN ? 0 : 1);
    final d = data.sublist(off, off + len);
    off += len;
    final e = _rsRem(d, gen);
    if (i < shortN) d.add(0);
    blocks.add([...d, ...e]);
  }
  final out = <int>[];
  for (var i = 0; i < blocks[0].length; i++) {
    for (var j = 0; j < blocks.length; j++) {
      if (i != shortLen - ecl || j >= shortN) out.add(blocks[j][i]);
    }
  }
  return (v: v, codewords: out);
}

/// The QR code for [text]: rows of dark (true) and light squares, without the quiet zone.
List<List<bool>> qrMatrix(String text) {
  final enc = _encode(text), v = enc.v, size = v * 4 + 17;
  final m = [for (var y = 0; y < size; y++) List.filled(size, false)];
  final fn = [for (var y = 0; y < size; y++) List.filled(size, false)];
  void set(int x, int y, bool dark) {
    if (x >= 0 && x < size && y >= 0 && y < size) {
      m[y][x] = dark;
      fn[y][x] = true;
    }
  }

  for (var i = 0; i < size; i++) {
    set(6, i, i % 2 == 0);
    set(i, 6, i % 2 == 0);
  }
  void finder(int cx, int cy) {
    for (var dy = -4; dy <= 4; dy++) {
      for (var dx = -4; dx <= 4; dx++) {
        final d = dx.abs() > dy.abs() ? dx.abs() : dy.abs();
        set(cx + dx, cy + dy, d != 2 && d != 4);
      }
    }
  }

  finder(3, 3);
  finder(size - 4, 3);
  finder(3, size - 4);
  var pos = <int>[];
  if (v > 1) {
    final na = v ~/ 7 + 2, step = ((v * 4 + 4) / (na * 2 - 2)).ceil() * 2;
    pos = [6];
    for (var p = size - 7; pos.length < na; p -= step) {
      pos.insert(1, p);
    }
  }
  for (var ia = 0; ia < pos.length; ia++) {
    for (var ib = 0; ib < pos.length; ib++) {
      if ((ia == 0 && ib == 0) || (ia == 0 && ib == pos.length - 1) || (ia == pos.length - 1 && ib == 0)) continue;
      for (var dy = -2; dy <= 2; dy++) {
        for (var dx = -2; dx <= 2; dx++) {
          set(pos[ia] + dx, pos[ib] + dy, (dx.abs() > dy.abs() ? dx.abs() : dy.abs()) != 1);
        }
      }
    }
  }
  void format(int mask) {
    var r = mask;
    for (var i = 0; i < 10; i++) {
      r = (r << 1) ^ ((r >> 9) * 0x537);
    }
    final bits = ((mask << 10) | r) ^ 0x5412;
    bool g(int i) => ((bits >> i) & 1) != 0;
    for (var i = 0; i <= 5; i++) {
      set(8, i, g(i));
    }
    set(8, 7, g(6));
    set(8, 8, g(7));
    set(7, 8, g(8));
    for (var i = 9; i < 15; i++) {
      set(14 - i, 8, g(i));
    }
    for (var i = 0; i < 8; i++) {
      set(size - 1 - i, 8, g(i));
    }
    for (var i = 8; i < 15; i++) {
      set(8, size - 15 + i, g(i));
    }
    set(8, size - 8, true);
  }

  format(0);
  if (v >= 7) {
    var r = v;
    for (var i = 0; i < 12; i++) {
      r = (r << 1) ^ ((r >> 11) * 0x1F25);
    }
    final vb = (v << 12) | r;
    for (var i = 0; i < 18; i++) {
      final dark = ((vb >> i) & 1) != 0, a = size - 11 + i % 3, b = i ~/ 3;
      set(a, b, dark);
      set(b, a, dark);
    }
  }
  // the codewords, zigzag from the bottom right
  final cw = enc.codewords;
  var bi = 0;
  for (var right = size - 1; right >= 1; right -= 2) {
    if (right == 6) right = 5;
    for (var vert = 0; vert < size; vert++) {
      for (var j = 0; j < 2; j++) {
        final x = right - j, y = ((right + 1) & 2) == 0 ? size - 1 - vert : vert;
        if (!fn[y][x] && bi < cw.length * 8) {
          m[y][x] = ((cw[bi >> 3] >> (7 - (bi & 7))) & 1) != 0;
          bi++;
        }
      }
    }
  }
  void applyMask(int k) {
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final inv = switch (k) {
          0 => (x + y) % 2 == 0,
          1 => y % 2 == 0,
          2 => x % 3 == 0,
          3 => (x + y) % 3 == 0,
          4 => (x ~/ 3 + y ~/ 2) % 2 == 0,
          5 => x * y % 2 + x * y % 3 == 0,
          6 => (x * y % 2 + x * y % 3) % 2 == 0,
          _ => ((x + y) % 2 + x * y % 3) % 2 == 0,
        };
        if (inv && !fn[y][x]) m[y][x] = !m[y][x];
      }
    }
  }

  int penalty() {
    var s = 0, dark = 0;
    final lines = <String>[];
    final cols = <String>[];
    for (var y = 0; y < size; y++) {
      final rs = StringBuffer(), cs = StringBuffer();
      for (var x = 0; x < size; x++) {
        rs.write(m[y][x] ? '1' : '0');
        cs.write(m[x][y] ? '1' : '0');
        if (m[y][x]) dark++;
      }
      lines.add('$rs');
      cols.add('$cs');
    }
    for (final l in [...lines, ...cols]) {
      var run = 1;
      for (var i = 1; i <= l.length; i++) {
        if (i < l.length && l[i] == l[i - 1]) {
          run++;
        } else {
          if (run >= 5) s += 3 + run - 5;
          run = 1;
        }
      }
      var f = 0;
      for (final p in ['10111010000', '00001011101']) {
        var at = -1;
        while ((at = l.indexOf(p, at + 1)) >= 0) {
          f++;
        }
      }
      s += f * 40;
    }
    for (var y = 0; y < size - 1; y++) {
      for (var x = 0; x < size - 1; x++) {
        final c = m[y][x];
        if (c == m[y][x + 1] && c == m[y + 1][x] && c == m[y + 1][x + 1]) s += 3;
      }
    }
    s += ((dark * 20 - size * size * 10).abs() / (size * size)).ceil() * 10 - 10;
    return s;
  }

  var best = 0, bestP = 1 << 30;
  for (var k = 0; k < 8; k++) {
    applyMask(k);
    format(k);
    final pn = penalty();
    if (pn < bestP) {
      bestP = pn;
      best = k;
    }
    applyMask(k);
  }
  applyMask(best);
  format(best);
  return m;
}
