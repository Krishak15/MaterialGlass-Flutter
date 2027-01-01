// Not part of the public API.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

/// What a tube is made of at one moment: quadratic curves with a radius at each
/// end, in logical pixels in the render box's own space.
class TubePieces {
  /// How many numbers a piece takes in [data]: `x0 y0 cx cy x1 y1 r0 r1 reach
  /// start`. The reach is how far a piece melts into others. The start is 1 when
  /// it starts a run: pieces of one run join without melting.
  static const int stride = 10;

  /// The pieces, one after the other. It may be longer than needed, and is
  /// reused between frames.
  Float32List data = Float32List(64 * stride);

  /// How many pieces there are.
  int count = 0;

  /// The tube's own radius, at rest. It sets how far light bends.
  double radius = 0;

  bool _cut = false;

  /// Takes all pieces out.
  void clear() {
    count = 0;
    _cut = false;
  }

  /// Adds a piece. One with a number that isn't finite is left out, as it would
  /// blank every pixel it reaches.
  void add(
    double x0,
    double y0,
    double cx,
    double cy,
    double x1,
    double y1,
    double r0,
    double r1,
    double reach,
    double start,
  ) {
    if (!(x0 + y0 + cx + cy + x1 + y1 + r0 + r1 + reach).isFinite) {
      _cut = true;
      return;
    }
    final at = count * stride;
    if (at + stride > data.length) {
      data = Float32List(data.length * 2)..setRange(0, at, data);
    }
    final to = data;
    to[at] = x0;
    to[at + 1] = y0;
    to[at + 2] = cx;
    to[at + 3] = cy;
    to[at + 4] = x1;
    to[at + 5] = y1;
    to[at + 6] = r0;
    to[at + 7] = r1;
    to[at + 8] = reach;
    to[at + 9] = count == 0 || _cut || start > 0.5 ? 1 : 0;
    _cut = false;
    count++;
  }

  /// The box around what is drawn, with the radii and the bulges where pieces
  /// melt together. The shadow is not in it.
  Rect bounds() {
    if (count == 0) return Rect.zero;
    var left = double.infinity;
    var top = double.infinity;
    var right = double.negativeInfinity;
    var bottom = double.negativeInfinity;
    final from = data;
    for (var at = 0; at < count * stride; at += stride) {
      final x0 = from[at];
      final y0 = from[at + 1];
      final x1 = from[at + 4];
      final y1 = from[at + 5];
      // The curve stays within its ends and the middles of its two legs.
      final ax = (x0 + from[at + 2]) / 2;
      final ay = (y0 + from[at + 3]) / 2;
      final bx = (x1 + from[at + 2]) / 2;
      final by = (y1 + from[at + 3]) / 2;
      // One melt bulges by a quarter of the reach at most. Twice that, for
      // places where several meet.
      final room = math.max(from[at + 6], from[at + 7]) + from[at + 8] / 2;
      left = math.min(
        left,
        math.min(x0, math.min(x1, math.min(ax, bx))) - room,
      );
      top = math.min(top, math.min(y0, math.min(y1, math.min(ay, by))) - room);
      right = math.max(
        right,
        math.max(x0, math.max(x1, math.max(ax, bx))) + room,
      );
      bottom = math.max(
        bottom,
        math.max(y0, math.max(y1, math.max(ay, by))) + room,
      );
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }
}
