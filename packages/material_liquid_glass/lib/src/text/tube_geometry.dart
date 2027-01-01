// Not part of the public API.
//
// A stroke is a flat list of points: `x0 y0 cx cy x1 y1 cx cy x2 y2 …`, where
// each quadratic starts at the end of the one before. A list of n pieces has
// 2n + 1 points.
import 'dart:math' as math;
import 'dart:typed_data';

import 'tube_pieces.dart';

/// [x] kept from 0 to 1.
double clampUnit(double x) => x < 0 ? 0 : (x > 1 ? 1 : x);

/// From 0 to 1 as [x] goes from [from] to [to], at rest at both ends.
double smoother(double from, double to, double x) {
  final t = clampUnit((x - from) / (to - from));
  return t * t * t * (t * (6 * t - 15) + 10);
}

double _length(double x, double y) => math.sqrt(x * x + y * y);

/// How many pieces a stroke has.
int pieceCount(Float64List points) => points.length >> 2;

/// About how long piece [i] is.
double pieceLength(Float64List points, int i) {
  final at = 4 * i;
  final x0 = points[at];
  final y0 = points[at + 1];
  final cx = points[at + 2];
  final cy = points[at + 3];
  final x1 = points[at + 4];
  final y1 = points[at + 5];
  return (2 * _length(x1 - x0, y1 - y0) +
          _length(cx - x0, cy - y0) +
          _length(x1 - cx, y1 - cy)) /
      3;
}

/// About how long a stroke is.
double strokeLength(Float64List points) {
  var length = 0.0;
  for (var i = 0; i < pieceCount(points); i++) {
    length += pieceLength(points, i);
  }
  return length;
}

/// How far a quadratic curve goes one way.
(double, double) curveSpan(double a, double c, double b) {
  var low = math.min(a, b);
  var high = math.max(a, b);
  if (c < low || c > high) {
    final t = (a - c) / (a - 2 * c + b);
    final turn = a + t * (2 * (c - a) + t * (a - 2 * c + b));
    low = math.min(low, turn);
    high = math.max(high, turn);
  }
  return (low, high);
}

/// How far a stroke goes along an [axis], 0 for x and 1 for y.
(double, double) strokeSpan(Float64List points, int axis) {
  var low = double.infinity;
  var high = double.negativeInfinity;
  for (var at = axis; at + 4 < points.length; at += 4) {
    final (from, to) = curveSpan(points[at], points[at + 2], points[at + 4]);
    low = math.min(low, from);
    high = math.max(high, to);
  }
  return (low, high);
}

/// Where the pieces begin and end, as shares of the length.
Float64List breaksOf(Float64List points) {
  final n = pieceCount(points);
  final breaks = Float64List(n + 1);
  final length = strokeLength(points);
  var sum = 0.0;
  for (var i = 0; i < n; i++) {
    sum += pieceLength(points, i);
    breaks[i + 1] = length > 0 ? sum / length : 0;
  }
  breaks[n] = 1;
  return breaks;
}

double _blossom(double p0, double c, double p1, double s, double t) {
  final a = p0 + (c - p0) * s;
  final b = c + (p1 - c) * s;
  return a + (b - a) * t;
}

/// Writes the point at [share] of the length to [out].
void pointAt(
  Float64List points,
  Float64List breaks,
  double share,
  Float64List out,
  int to,
) {
  final n = pieceCount(points);
  var i = 0;
  while (i < n - 1 && breaks[i + 1] < share) {
    i++;
  }
  final d = breaks[i + 1] - breaks[i];
  final t = d > 0 ? clampUnit((share - breaks[i]) / d) : 0.0;
  final at = 4 * i;
  out[to] = _blossom(points[at], points[at + 2], points[at + 4], t, t);
  out[to + 1] = _blossom(points[at + 1], points[at + 3], points[at + 5], t, t);
}

/// Makes a stroke of parts of another. [cuts] holds three numbers a part: the
/// piece, where it starts in it and where it ends, which may be backwards.
Float64List cutStroke(Float64List points, Float64List cuts) {
  final n = cuts.length ~/ 3;
  final out = Float64List(4 * n + 2);
  out[0] = _blossomOf(points, cuts, 0);
  out[1] = _blossomOf(points, cuts, 1);
  for (var j = 0; j < n; j++) {
    cutPiece(points, cuts, out, 4 * j + 2, 3 * j);
  }
  return out;
}

double _blossomOf(Float64List points, Float64List cuts, int axis) {
  final at = 4 * cuts[0].toInt() + axis;
  return _blossom(points[at], points[at + 2], points[at + 4], cuts[1], cuts[1]);
}

/// Writes one of [cuts], the one at [cut], to [out], without the point it starts
/// at.
void cutPiece(
  Float64List points,
  Float64List cuts,
  Float64List out,
  int to, [
  int cut = 0,
]) {
  final at = 4 * cuts[cut].toInt();
  final a = cuts[cut + 1];
  final b = cuts[cut + 2];
  for (var k = 0; k < 2; k++) {
    final p0 = points[at + k];
    final c = points[at + 2 + k];
    final p1 = points[at + 4 + k];
    out[to + k] = _blossom(p0, c, p1, a, b);
    out[to + 2 + k] = _blossom(p0, c, p1, b, b);
  }
}

/// As [cutStroke], for one number at the end of each piece.
Float64List cutNodes(Float64List nodes, Float64List cuts) {
  final n = cuts.length ~/ 3;
  final out = Float64List(n + 1);
  for (var j = 0; j < n; j++) {
    final at = cuts[3 * j].toInt();
    final from = nodes[at];
    final step = nodes[at + 1] - from;
    if (j == 0) out[0] = from + step * cuts[1];
    out[j + 1] = from + step * cuts[3 * j + 2];
  }
  return out;
}

/// The same stroke from its other end.
Float64List reversed(Float64List points) {
  final n = points.length;
  final out = Float64List(n);
  for (var i = 0; i < n; i += 2) {
    out[i] = points[n - 2 - i];
    out[i + 1] = points[n - 1 - i];
  }
  return out;
}

/// The cuts of [n] pieces from the other end.
Float64List reverseCuts(int n) {
  final cuts = Float64List(3 * n);
  for (var j = 0; j < n; j++) {
    cuts[3 * j] = (n - 1 - j).toDouble();
    cuts[3 * j + 1] = 1;
  }
  return cuts;
}

/// The cuts that make a closed stroke start at [share] of its length.
Float64List turnCuts(Float64List breaks, double share) {
  final n = breaks.length - 1;
  var i = 0;
  while (i < n - 1 && breaks[i + 1] <= share + 1e-6) {
    i++;
  }
  final d = breaks[i + 1] - breaks[i];
  final t = clampUnit((share - breaks[i]) / (d > 0 ? d : 1));
  return Float64List.fromList([
    if (t < 0.999) ...[i.toDouble(), t, 1],
    for (var k = 1; k < n; k++) ...[((i + k) % n).toDouble(), 0, 1],
    if (t > 0.001) ...[i.toDouble(), 0, t],
  ]);
}

/// The cuts that break a stroke at [shares] of its length instead.
Float64List splitCuts(Float64List breaks, Float64List shares) {
  final n = breaks.length - 1;
  final cuts = Float64List(3 * (shares.length - 1));
  var i = 0;
  for (var j = 0; j < shares.length - 1; j++) {
    final middle = (shares[j] + shares[j + 1]) / 2;
    while (i < n - 1 && breaks[i + 1] < middle) {
      i++;
    }
    final gap = breaks[i + 1] - breaks[i];
    final d = gap > 0 ? gap : 1.0;
    cuts[3 * j] = i.toDouble();
    cuts[3 * j + 1] = clampUnit((shares[j] - breaks[i]) / d);
    cuts[3 * j + 2] = clampUnit((shares[j + 1] - breaks[i]) / d);
  }
  return cuts;
}

/// Gives the stroke with fewer breaks, [few], as many as [many]. Each of its
/// breaks goes to the nearest one there, in order, and the rest lie between.
Float64List snapBreaks(Float64List many, Float64List few) {
  final n = many.length - 1;
  final m = few.length - 1;
  final width = n + 1;
  final cost = Float64List((m + 1) * width)..fillRange(0, (m + 1) * width, 1e9);
  final before = Int32List((m + 1) * width);
  cost[0] = 0;
  for (var j = 1; j <= m; j++) {
    var best = 1e9;
    var bestAt = 0;
    for (var i = j; i <= n; i++) {
      final own = cost[(j - 1) * width + i - 1];
      if (own < best) {
        best = own;
        bestAt = i - 1;
      }
      final e = many[i] - few[j];
      cost[j * width + i] = best + e * e;
      before[j * width + i] = bestAt;
    }
  }
  final out = Float64List(n + 1)..fillRange(0, n + 1, -1);
  var i = n;
  for (var j = m; j >= 0; j--) {
    out[i] = few[j];
    i = before[j * width + i];
  }
  for (var a = 0; a < n;) {
    var b = a + 1;
    while (b < n && out[b] < 0) {
      b++;
    }
    final gap = many[b] - many[a];
    for (var k = a + 1; k < b; k++) {
      out[k] =
          out[a] +
          (out[b] - out[a]) * (many[k] - many[a]) / (gap > 0 ? gap : 1);
    }
    a = b;
  }
  return out;
}

/// Takes one stroke after the other, makes do with as few pieces as look the
/// same, and adds them to a [TubePieces]. Its lists are reused.
class TubeTracer {
  /// The stroke to draw, as above. Make [room] before filling it.
  Float64List points = Float64List(4 * 32 + 2);

  /// The radius at the end of each piece.
  Float64List nodes = Float64List(33);

  /// Eight numbers a piece: the curve and the radii.
  Float64List _out = Float64List(8 * 32);

  /// Where on a curve [_gap] found the nearest point.
  final Float64List _near = Float64List(1);

  /// Makes [points] and [nodes] large enough for [n] pieces.
  void room(int n) {
    if (nodes.length > n) return;
    final size = 2 * n;
    points = Float64List(4 * size + 2);
    nodes = Float64List(size + 1);
    _out = Float64List(8 * size);
  }

  /// Draws the first [n] pieces, [scale] times as large, with the middle at [dx],
  /// [dy]. They may move by [tolerance].
  void trace(
    int n,
    TubePieces out, {
    required double tolerance,
    required double reach,
    required double scale,
    required double dx,
    required double dy,
  }) {
    if (n < 1) return;
    final count = _simplify(n, tolerance);
    final from = _out;
    var turn = 0.0;
    for (var at = 0; at < 8 * count; at += 8) {
      final x0 = from[at];
      final y0 = from[at + 1];
      final cx = from[at + 2];
      final cy = from[at + 3];
      final x1 = from[at + 4];
      final y1 = from[at + 5];
      // A run ends before it comes back to itself, as it must melt there.
      var bend = math.atan2(y1 - cy, x1 - cx) - math.atan2(cy - y0, cx - x0);
      if (bend > math.pi) bend -= 2 * math.pi;
      if (bend < -math.pi) bend += 2 * math.pi;
      var start = at == 0 ? 1.0 : 0.0;
      if ((turn + bend).abs() > 1.9) {
        start = 1;
        turn = 0;
      }
      turn += bend;
      out.add(
        dx + x0 * scale,
        dy + y0 * scale,
        dx + cx * scale,
        dy + cy * scale,
        dx + x1 * scale,
        dy + y1 * scale,
        from[at + 6] * scale,
        from[at + 7] * scale,
        reach * scale,
        start,
      );
    }
  }

  int _simplify(int n, double tolerance) {
    final p = points;
    final out = _out;
    var count = 0;
    for (var i = 0; i < n; i++) {
      if (count > 0 && _merge(8 * (count - 1), i, tolerance)) continue;
      final to = 8 * count;
      final at = 4 * i;
      out[to] = p[at];
      out[to + 1] = p[at + 1];
      out[to + 2] = p[at + 2];
      out[to + 3] = p[at + 3];
      out[to + 4] = p[at + 4];
      out[to + 5] = p[at + 5];
      out[to + 6] = nodes[i];
      out[to + 7] = nodes[i + 1];
      count++;
    }
    return count;
  }

  /// Puts piece [i] into the last one, at [a], if one curve can be both.
  bool _merge(int a, int i, double tolerance) {
    final q = _out;
    final p = points;
    final ax = q[a];
    final ay = q[a + 1];
    final acx = q[a + 2];
    final acy = q[a + 3];
    final mx = p[4 * i];
    final my = p[4 * i + 1];
    final bcx = p[4 * i + 2];
    final bcy = p[4 * i + 3];
    final bx = p[4 * i + 4];
    final by = p[4 * i + 5];
    final d0x = acx - ax;
    final d0y = acy - ay;
    final d1x = bx - bcx;
    final d1y = by - bcy;
    final ex = bx - ax;
    final ey = by - ay;
    final cross = d0x * d1y - d0y * d1x;
    final l0 = _length(d0x, d0y);
    final l1 = _length(d1x, d1y);
    final chord = _length(ex, ey);
    // Where the two ends' directions meet.
    var cx = double.nan;
    var cy = double.nan;
    if (cross.abs() > 0.02 * l0 * l1) {
      final s = (ex * d1y - ey * d1x) / cross * l0;
      final w = (d0x * ey - d0y * ex) / cross * l1;
      if (math.min(s, w) >= 0.12 * chord && math.max(s, w) <= 2.2 * chord) {
        cx = ax + d0x / l0 * s;
        cy = ay + d0y / l0 * s;
      }
    } else if (d0x * d1x + d0y * d1y > 0) {
      cx = ax + ex * 0.5;
      cy = ay + ey * 0.5;
    }
    if (cx.isNaN) {
      if (!(chord <= tolerance * 6)) return false;
      cx = mx;
      cy = my;
    }
    final r0 = q[a + 6];
    final r1 = nodes[i + 1];
    final rm = q[a + 7];
    bool fits(double x, double y, double r) {
      if (!(_gap(ax, ay, cx, cy, bx, by, x, y) <= tolerance)) return false;
      return (r0 + (r1 - r0) * _near[0] - r).abs() <= tolerance * 2;
    }

    if (!fits(
          _blossom(ax, acx, mx, 0.5, 0.5),
          _blossom(ay, acy, my, 0.5, 0.5),
          r0 + (rm - r0) * 0.5,
        ) ||
        !fits(mx, my, rm) ||
        !fits(
          _blossom(mx, bcx, bx, 0.5, 0.5),
          _blossom(my, bcy, by, 0.5, 0.5),
          rm + (r1 - rm) * 0.5,
        )) {
      return false;
    }
    q[a + 2] = cx;
    q[a + 3] = cy;
    q[a + 4] = bx;
    q[a + 5] = by;
    q[a + 7] = r1;
    return true;
  }

  /// How far a point is from a curve, searched as the shader does.
  double _gap(
    double x0,
    double y0,
    double cx,
    double cy,
    double x1,
    double y1,
    double x,
    double y,
  ) {
    final ex = x1 - x0;
    final ey = y1 - y0;
    final ax = cx - x0;
    final ay = cy - y0;
    final bx = ex - 2 * ax;
    final by = ey - 2 * ay;
    final e = ex * ex + ey * ey;
    final g1 = ax * ex + ay * ey;
    final g2 = bx * ex + by * ey;
    final along = (x - x0) * ex + (y - y0) * ey;
    final u = along < 0 ? 0.0 : (along > e ? e : along);
    final root = g1 + math.sqrt(math.max(g1 * g1 + g2 * u, 0));
    var t = clampUnit(u / math.max(root, 1e-9));
    for (var k = 0; k < 2; k++) {
      final rx = x0 + t * (2 * ax + t * bx) - x;
      final ry = y0 + t * (2 * ay + t * by) - y;
      final dx = 2 * (ax + t * bx);
      final dy = 2 * (ay + t * by);
      final g = dx * dx + dy * dy;
      final h = math.max(g + 2 * (rx * bx + ry * by), math.max(0.3 * g, 1e-9));
      t = clampUnit(t - (rx * dx + ry * dy) / h);
    }
    _near[0] = t;
    return _length(
      x0 + t * (2 * ax + t * bx) - x,
      y0 + t * (2 * ay + t * by) - y,
    );
  }
}
