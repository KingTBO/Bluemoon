import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Tiles two to a row, one of which may be open: an open tile is as wide as the page and stands in a row of its own,
/// and the others close ranks round it (轻伴's Days, 0.317.0; Tengbo, 2026-12-26: "如果用户对于某个数据 想展开看一看
/// 它可以点开 然后有一个卡片展开的动画").
///
/// [from] is the tile that was open (null: none), [to] the one that is open now, and [t] how far the change has come,
/// 0 to 1: every tile's place and width is that far between the two arrangements, so a tile grows where it stands
/// while its neighbours move out of its way. A tile's height is its own (its owner opens the part under its face with
/// the same [t]). A tile left without a neighbour in its row is as wide as the page too, and so is every tile of
/// [wide], open or not (a row of the page, 0.332.0).
class TileGrid extends MultiChildRenderObjectWidget {
  final int? from, to;
  final double t, gap;
  final Set<int> wide;
  const TileGrid({super.key, required this.from, required this.to, required this.t, this.gap = 10, this.wide = const {}, required super.children});

  @override
  RenderTileGrid createRenderObject(BuildContext context) => RenderTileGrid(from, to, t, gap, wide);

  @override
  void updateRenderObject(BuildContext context, RenderTileGrid renderObject) => renderObject.set(from, to, t, gap, wide);
}

class _Slot extends ContainerBoxParentData<RenderBox> {}

class RenderTileGrid extends RenderBox with ContainerRenderObjectMixin<RenderBox, _Slot>, RenderBoxContainerDefaultsMixin<RenderBox, _Slot> {
  int? _from, _to;
  double _t, _gap;
  Set<int> _wide;
  RenderTileGrid(this._from, this._to, this._t, this._gap, [this._wide = const {}]);

  void set(int? from, int? to, double t, double gap, [Set<int> wide = const {}]) {
    if (from == _from && to == _to && t == _t && gap == _gap && wide.length == _wide.length && wide.containsAll(_wide)) return;
    _from = from;
    _to = to;
    _t = t;
    _gap = gap;
    _wide = wide;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Slot) child.parentData = _Slot();
  }

  /// How wide each tile is when [open] is the open one: the open tile, a tile of [_wide] and any tile left without a
  /// neighbour are as wide as the page, the others stand two to a row.
  List<double> _widths(int? open, int n, double full, double col) {
    final w = List.filled(n, col);
    bool pairs(int i) => i != open && !_wide.contains(i);
    for (var i = 0; i < n;) {
      if (pairs(i) && i + 1 < n && pairs(i + 1)) {
        i += 2;
      } else {
        w[i++] = full;
      }
    }
    return w;
  }

  /// Where each tile stands when it is [w] wide and [h] high, and how high the whole is.
  (List<Offset>, double) _place(List<double> w, List<double> h, double full, double col) {
    final at = <Offset>[];
    var c = 0, y = 0.0, row = 0.0;
    for (var i = 0; i < w.length; i++) {
      if (w[i] >= full - .01) {
        if (c == 1) {
          y += row + _gap;
          c = 0;
          row = 0;
        }
        at.add(Offset(0, y));
        y += h[i] + _gap;
      } else {
        at.add(Offset(c * (col + _gap), y));
        row = math.max(row, h[i]);
        if (++c == 2) {
          y += row + _gap;
          c = 0;
          row = 0;
        }
      }
    }
    if (c == 1) y += row + _gap;
    return (at, math.max(0, y - _gap));
  }

  @override
  void performLayout() {
    final full = constraints.maxWidth, col = (full - _gap) / 2, n = childCount;
    final wa = _widths(_from, n, full, col), wb = _widths(_to, n, full, col), h = <double>[];
    var i = 0;
    for (var c = firstChild; c != null; c = childAfter(c), i++) {
      c.layout(BoxConstraints.tightFor(width: lerpDouble(wa[i], wb[i], _t)), parentUsesSize: true);
      h.add(c.size.height);
    }
    final a = _place(wa, h, full, col), b = _place(wb, h, full, col);
    i = 0;
    for (var c = firstChild; c != null; c = childAfter(c), i++) {
      (c.parentData! as _Slot).offset = Offset.lerp(a.$1[i], b.$1[i], _t)!;
    }
    size = constraints.constrain(Size(full, lerpDouble(a.$2, b.$2, _t)!));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) {
    // the tile that is opening (or closing) passes over its neighbours, so it is drawn last
    RenderBox? top;
    var i = 0;
    for (var c = firstChild; c != null; c = childAfter(c), i++) {
      if (_t < 1 && (i == _to || (_to == null && i == _from))) {
        top = c;
        continue;
      }
      context.paintChild(c, (c.parentData! as _Slot).offset + offset);
    }
    if (top != null) context.paintChild(top, (top.parentData! as _Slot).offset + offset);
  }
}
