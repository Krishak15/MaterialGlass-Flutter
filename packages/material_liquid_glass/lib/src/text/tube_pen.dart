// Not part of the public API.
//
// The fonts only have the lines a letter is made of, in any order and either way
// round. This finds out how a hand would write them.
import 'dart:math' as math;
import 'dart:typed_data';

import 'tube_font_data.dart';
import 'tube_geometry.dart';

/// More strokes than this stay in the order of the font, as trying out every order
/// would take too long.
const _mostStrokes = 9;

/// The strokes of [char] in the order and the direction of a pen: first the one
/// that comes from the letter [before], then the others with as few lifts as can
/// be, and the dots and short bars last. [after] is the letter that the pen goes
/// on to. [radius] is that of the tube.
List<TubeStrand> penOrder(
  TubeChar char, {
  TubeChar? before,
  TubeChar? after,
  required double radius,
}) {
  final strands = char.strands;
  if (strands.isEmpty || strands.length > _mostStrokes) return strands;
  final parts = _takenApart(strands, radius);
  final left = parts.map((part) => part.box.left).reduce(math.min);
  for (final part in parts) {
    part.judge(parts, left, radius);
  }
  final top = parts.map((part) => part.box.top).reduce(math.min);
  return _Plan(parts, left, top, before, after, radius).best();
}

/// A place on a stroke.
class _Spot {
  const _Spot(this.away, this.piece, this.t, this.share);

  /// How far it is from the point that was looked for.
  final double away;
  final int piece;
  final double t;

  /// How much of the stroke comes before it.
  final double share;
}

/// The place on a stroke that is nearest to a point, among those between two
/// shares of its length.
_Spot _nearest(
  Float64List points,
  double x,
  double y, {
  double from = 0,
  double to = 1,
}) {
  const steps = 8;
  final breaks = breaksOf(points);
  final at = Float64List(2);
  var best = const _Spot(double.infinity, 0, 0, 0);
  for (var i = 0; i < pieceCount(points); i++) {
    for (var k = 0; k <= steps; k++) {
      final share = breaks[i] + (breaks[i + 1] - breaks[i]) * k / steps;
      if (share < from || share > to) continue;
      pointAt(points, breaks, share, at, 0);
      final away = _away(at[0], at[1], x, y);
      if (away < best.away) best = _Spot(away, i, k / steps, share);
    }
  }
  return best;
}

double _away(double x0, double y0, double x1, double y1) =>
    math.sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0));

/// A stroke, or a part of one, that is written in one go.
class _Part {
  _Part(this.strand, this.points, {this.whole = true, this.isRing = false}) {
    final (left, right) = strokeSpan(points, 0);
    final (top, bottom) = strokeSpan(points, 1);
    box = (left: left, top: top, right: right, bottom: bottom);
    length = strand.dot ? 0 : strokeLength(points);
    turn = _turnOf(points);
  }

  final TubeStrand strand;
  final Float64List points;
  final bool whole;

  /// Whether it ends where it starts.
  final bool isRing;
  late final ({double left, double top, double right, double bottom}) box;
  late final double length;

  /// How far it turns in all, in radians, and to the right if it is above 0.
  late final double turn;

  /// Whether it is a dot or a short bar, which come last.
  bool isLate = false;

  /// Whether it could also be what leads into the letter.
  bool leadsIn = false;

  double get middle => (box.left + box.right) / 2;

  double x(bool end) => points[end ? points.length - 2 : 0];
  double y(bool end) => points[end ? points.length - 1 : 1];

  void judge(List<_Part> all, double left, double radius) {
    final others = all.where((part) => part != this && !part.strand.dot);
    final longest = all.map((part) => part.length).reduce(math.max);
    final isBar =
        whole &&
        !strand.joined &&
        !strand.closed &&
        turn.abs() < 0.8 &&
        (y(true) - y(false)).abs() < 0.5 * (x(true) - x(false)).abs();
    isLate = strand.dot || isBar && length < longest * 0.55;
    if (!isLate || strand.dot) return;
    // It starts where the letter does, unless another stroke does so higher up,
    // and it ends on one.
    final first = x(false) > x(true);
    leadsIn =
        x(first) < left + 2 * radius &&
        !others.any((other) => other._touches(this, first, radius)) &&
        others.any((other) => other._touches(this, !first, radius)) &&
        !others.any(
          (other) => [false, true].any(
            (end) =>
                other.x(end) < left + 3 * radius &&
                other.y(end) < y(first) &&
                !_touches(other, end, 2 * radius),
          ),
        );
  }

  /// Whether an [end] of [other] lies on this one.
  bool _touches(_Part other, bool end, double radius) =>
      _nearest(points, other.x(end), other.y(end)).away < 1.5 * radius;

  /// What is odd about writing it this way, as a length.
  double effort(bool backwards) {
    if (strand.dot) return 0;
    // Rings are written to the left.
    if (isRing) return (backwards ? -turn : turn) > 0 ? 40 : 0;
    final right = x(!backwards) - x(backwards);
    final up = y(backwards) - y(!backwards);
    // What leads from one stroke to the next may go up, if it is short and not
    // steep. It is odder in round strokes, which go down from the top on either
    // side.
    final straight = length < 1.3 * _away(0, 0, right, up);
    final leads = up < 75 && right > (straight ? 0.5 : 0.9) * up;
    final rise = (turn.abs() > 2.2 ? 1.0 : 0.85) * (leads ? up - right : up);
    // Loops over the line are written to the left too, and those below it aren't.
    final loops = (backwards ? -turn : turn) > 4 && box.top + box.bottom < 0;
    return 0.5 * math.max(0, -right) + math.max(0, rise) + (loops ? 40 : 0);
  }

  TubeStrand written(bool backwards) => TubeStrand(
    backwards ? reversed(points) : points,
    closed: strand.closed,
    dot: strand.dot,
    size: strand.size,
    glyph: strand.glyph,
  )..joined = strand.joined;
}

double _turnOf(Float64List points) {
  var sum = 0.0;
  double? last;
  for (var i = 0; i + 3 < points.length; i += 2) {
    final dx = points[i + 2] - points[i];
    final dy = points[i + 3] - points[i + 1];
    if (dx * dx + dy * dy < 1e-6) continue;
    final way = math.atan2(dy, dx);
    if (last != null) {
      var bend = way - last;
      if (bend > math.pi) bend -= 2 * math.pi;
      if (bend < -math.pi) bend += 2 * math.pi;
      sum += bend;
    }
    last = way;
  }
  return sum;
}

/// Cuts strokes where a hand would do something else in between.
List<_Part> _takenApart(List<TubeStrand> strands, double radius) {
  final out = <_Part>[];
  for (final strand in strands) {
    final points = strand.points;
    if (strand.dot || strand.closed) {
      out.add(_Part(strand, points, isRing: strand.closed));
      continue;
    }
    final ring = _ringCut(points, radius);
    final cut = ring ?? _loopCut(strand, strands, radius);
    if (cut == null) {
      out.add(_Part(strand, points));
      continue;
    }
    final end = pieceCount(points).toDouble();
    out
      ..add(_Part(strand, _between(points, 0, cut), whole: false))
      ..add(
        _Part(
          strand,
          _between(points, cut, end),
          whole: false,
          isRing: ring != null,
        ),
      );
  }
  return out;
}

/// The pieces of a stroke from one place to another, where 1.5 is the middle of the
/// second piece.
Float64List _between(Float64List points, double from, double to) => cutStroke(
  points,
  Float64List.fromList([
    for (var i = from.floor(); i < to; i++) ...[
      i.toDouble(),
      math.max(0, from - i),
      math.min(1, to - i),
    ],
  ]),
);

/// Where a stroke that leads into a ring gets to the ring, if it goes around it to
/// the right, as an `o` after another does in the script font.
double? _ringCut(Float64List points, double radius) {
  final n = points.length;
  final spot = _nearest(points, points[n - 2], points[n - 1], to: 0.6);
  if (spot.away > 1.5 * radius || spot.share < 0.05) return null;
  final cut = spot.piece + spot.t;
  final ring = _between(points, cut, pieceCount(points).toDouble());
  // A loop below the line also turns right, and is written like that.
  return _turnOf(ring) > 4 && strokeSpan(ring, 1).$2 < 3 * radius ? cut : null;
}

/// Where a loop leaves a stroke that it comes back to, as the one of an `h` that
/// leaves what leads into its arch. The loop is written first then.
double? _loopCut(TubeStrand strand, List<TubeStrand> all, double radius) {
  final points = strand.points;
  for (final other in all) {
    if (identical(other, strand) || other.dot || other.closed) continue;
    final loop = other.points;
    final breaks = breaksOf(loop);
    final length = strokeLength(loop);
    for (final end in const [false, true]) {
      final x = loop[end ? loop.length - 2 : 0];
      final y = loop[end ? loop.length - 1 : 1];
      final spot = _nearest(points, x, y);
      if (spot.away > 2 * radius || spot.share < 0.05 || spot.share > 0.95) {
        continue;
      }
      // What comes before it has to lead in from the left.
      if (![0, points.length - 2].any((at) {
        final right = x - points[at];
        return right > 4 * radius &&
            right > 0.6 * (points[at + 1] - y).abs() &&
            _nearest(loop, points[at], points[at + 1]).away > 2 * radius;
      })) {
        continue;
      }
      final at = Float64List(2);
      var gone = false;
      for (var k = 1; k < 40; k++) {
        pointAt(loop, breaks, end ? 1 - k / 40 : k / 40, at, 0);
        if (_away(at[0], at[1], x, y) > 6 * radius) gone = true;
        if (gone &&
            _nearest(points, at[0], at[1]).away <
                math.max(radius, length / 80)) {
          return spot.piece + spot.t;
        }
      }
    }
  }
  return null;
}

/// Tries out every order.
class _Plan {
  _Plan(
    this.parts,
    this.left,
    this.top,
    TubeChar? before,
    TubeChar? after,
    this.radius,
  ) : _from = [
        if (before != null)
          for (final strand in before.strands)
            if (!strand.dot) strand.points,
      ],
      _before = _endsOf(before),
      _after = _endsOf(after);

  final List<_Part> parts;
  final double left;
  final double top;
  final double radius;
  final List<Float64List> _from;
  final List<(double, double)> _before;
  final List<(double, double)> _after;

  static List<(double, double)> _endsOf(TubeChar? char) => [
    if (char != null)
      for (final strand in char.strands)
        if (!strand.dot && !strand.closed)
          for (final at in [0, strand.points.length - 2])
            (strand.points[at], strand.points[at + 1]),
  ];

  bool _meets(List<(double, double)> ends, double x, double y) =>
      ends.any((end) => _away(end.$1, end.$2, x, y) < 1.5 * radius);

  double _start(_Part part, bool backwards) {
    final x = part.x(backwards);
    final y = part.y(backwards);
    var away = double.infinity;
    for (final (endX, endY) in _before) {
      away = math.min(away, _away(endX, endY, x, y));
    }
    if (away < 3 * radius) return 0.3 * away;
    final touches = _from.any(
      (points) => _nearest(points, x, y).away < 1.5 * radius,
    );
    // Else it starts on the left, and rather at the top.
    return touches ? 0 : 40 + 0.25 * (x - left) + 0.05 * (y - top);
  }

  /// As [_Part.effort], but a stroke from the letter before or to the one after
  /// goes the way the line does.
  double _effort(_Part part, bool backwards) {
    if (part.strand.dot || part.strand.closed) return part.effort(backwards);
    bool meets(List<(double, double)> ends, bool end) =>
        _meets(ends, part.x(end), part.y(end));
    if (meets(_before, !backwards) || meets(_after, backwards)) return 200;
    if (meets(_before, backwards) || meets(_after, !backwards)) return 0;
    return part.effort(backwards);
  }

  double _lift(_Part from, bool fromBack, _Part to, bool toBack) {
    final away = _away(
      from.x(!fromBack),
      from.y(!fromBack),
      to.x(toBack),
      to.y(toBack),
    );
    return away < 2 * radius ? 0.1 * away : 12 + 0.1 * away;
  }

  /// A search over which are written and which is the last of them.
  List<TubeStrand> best() {
    final n = parts.length;
    final all = (1 << n) - 1;
    final cost = Float64List((all + 1) * 2 * n)
      ..fillRange(0, (all + 1) * 2 * n, double.infinity);
    final came = Int32List(cost.length)..fillRange(0, cost.length, -1);
    var early = 0;
    for (var i = 0; i < n; i++) {
      if (!parts[i].isLate) early |= 1 << i;
    }
    bool mayFollow(int mask, int i) =>
        mask & early == early || !parts[i].isLate;
    for (var i = 0; i < n; i++) {
      if (!mayFollow(0, i) && !parts[i].leadsIn) continue;
      for (var back = 0; back < 2; back++) {
        cost[(1 << i) * 2 * n + 2 * i + back] =
            _start(parts[i], back == 1) + _effort(parts[i], back == 1);
      }
    }
    for (var mask = 1; mask < all; mask++) {
      for (var last = 0; last < 2 * n; last++) {
        final so = cost[mask * 2 * n + last];
        if (so == double.infinity) continue;
        for (var i = 0; i < n; i++) {
          if (mask & 1 << i != 0 || !mayFollow(mask, i)) continue;
          // Letters are written from left to right.
          var order = 0.0;
          for (var k = 0; k < n; k++) {
            if (mask & 1 << k == 0) continue;
            order += math.max(0, parts[k].middle - parts[i].middle);
          }
          for (var back = 0; back < 2; back++) {
            final sum =
                so +
                order +
                _lift(parts[last >> 1], last.isOdd, parts[i], back == 1) +
                _effort(parts[i], back == 1);
            final to = (mask | 1 << i) * 2 * n + 2 * i + back;
            if (sum < cost[to] - 1e-9) {
              cost[to] = sum;
              came[to] = mask * 2 * n + last;
            }
          }
        }
      }
    }
    var at = -1;
    var least = double.infinity;
    for (var last = 0; last < 2 * n; last++) {
      final part = parts[last >> 1];
      final x = part.x(last.isEven);
      final y = part.y(last.isEven);
      final sum =
          cost[all * 2 * n + last] +
          (part.isLate || _after.isEmpty || _meets(_after, x, y) ? 0 : 20);
      if (sum < least) {
        least = sum;
        at = all * 2 * n + last;
      }
    }
    final out = <TubeStrand>[];
    var next = -1;
    for (; at >= 0; at = came[at]) {
      final last = at % (2 * n);
      final part = parts[last >> 1];
      final written = part.written(last.isOdd);
      // Both parts of a stroke in one go are the stroke again.
      if (next >= 0 &&
          identical(parts[next >> 1].strand, part.strand) &&
          next - last == (last.isOdd ? -2 : 2)) {
        out.last.points = Float64List.fromList([
          ...written.points,
          ...out.last.points.skip(2),
        ]);
      } else {
        out.add(written);
      }
      next = last;
    }
    return out.reversed.toList();
  }
}
