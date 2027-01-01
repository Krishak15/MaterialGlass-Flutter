// Not part of the public API.
//
// Lengths are in units, where a capital H is 100 high. A line lies around x = 0, as
// far to the left as to the right, its swashes left aside. Only what a frame gives
// is in logical pixels, and there the middle is that of the box with the swashes.
// Two lines can be in two fonts: then the first is brought to the size of the
// second.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset, Rect;

import 'tube_font_data.dart';
import 'tube_geometry.dart';
import 'tube_pen.dart';
import 'tube_pieces.dart';

/// Where the box of a line starts and ends.
typedef TubeSides = ({double left, double right});

/// Takes the stroke of [count] pieces in the tracer, which still has to move by
/// [shift]. [radius] is that of the tube now, and [size] how thick the stroke is in
/// those.
typedef _Draw = void Function(
  int count, {
  required double radius,
  required double size,
  double heat,
  double shift,
});

/// A line of tubes on its way, from 0 to 1.
abstract class TubeMotion {
  /// Lets a motion be const.
  const TubeMotion();

  /// How many units one font size is.
  double get _em;

  /// The tube's radius at [u], in units.
  double _radiusAt(double u);

  /// Where the line's box starts and ends at [u], in units.
  TubeSides _sidesAt(double u, double weight);

  /// Puts one stroke after the other into the tracer, as it is at [u].
  void _strokes(double u, double weight, _Draw draw);

  /// The line as it is at [u], for a [TubeMorph] to go on from. [weight] is how
  /// thick the tube is then.
  TubeSnapshot snapshot(double u, {double weight = 1});

  /// How wide the line is at [u], in logical pixels, its swashes included.
  double widthAt(double u, {required double fontSize, double weight = 1}) {
    final sides = _sidesAt(u, weight);
    return (sides.right - sides.left) * fontSize / _em;
  }

  /// Replaces what is in [out] by the line at [u]. [origin] is where the middle
  /// of the line stands on the baseline. [weight] is how thick the tube is, where
  /// 1 is the font's own.
  void frame(
    double u,
    TubePieces out, {
    required double fontSize,
    Offset origin = Offset.zero,
    double weight = 1,
  }) {
    final scale = fontSize / _em;
    out
      ..clear()
      ..radius = _radiusAt(u) * weight * scale;
    if (!(scale > 0) || !(weight > 0)) return;
    final sides = _sidesAt(u, weight);
    final middle = (sides.left + sides.right) / 2;
    _strokes(
      u,
      weight,
      (count, {required radius, required size, heat = 0, shift = 0}) =>
          _tracer.trace(
            count,
            out,
            tolerance: radius * (_tolerance + 0.14 * heat),
            reach: radius * (_rest + 3 * heat) * math.min(1, size),
            scale: scale,
            dx: origin.dx + (shift - middle) * scale,
            dy: origin.dy,
          ),
    );
  }

  /// The box around what is drawn at [u], in logical pixels from where [frame] has
  /// its origin, which is in it as well. Letters on their way can go past the box
  /// that the line has then.
  Rect inkAt(double u, {required double fontSize, double weight = 1}) {
    final scale = fontSize / _em;
    if (!(scale > 0) || !(weight > 0)) return Rect.zero;
    final sides = _sidesAt(u, weight);
    final middle = (sides.left + sides.right) / 2;
    var left = 0.0;
    var top = 0.0;
    var right = 0.0;
    var bottom = 0.0;
    _strokes(u, weight, (
      count, {
      required radius,
      required size,
      heat = 0,
      shift = 0,
    }) {
      // The last of a stroke that leaves doesn't count, or the box would jump once
      // it is gone.
      final share = smoother(_nothing, 4 * _nothing, size);
      final points = _tracer.points;
      final nodes = _tracer.nodes;
      for (var i = 0; i < count; i++) {
        final at = 4 * i;
        final r = math.max(nodes[i], nodes[i + 1]);
        final (x0, x1) = curveSpan(points[at], points[at + 2], points[at + 4]);
        final (y0, y1) = curveSpan(
          points[at + 1],
          points[at + 3],
          points[at + 5],
        );
        left = math.min(left, (x0 - r + shift - middle) * share);
        top = math.min(top, (y0 - r) * share);
        right = math.max(right, (x1 + r + shift - middle) * share);
        bottom = math.max(bottom, (y1 + r) * share);
      }
    });
    return Rect.fromLTRB(
      left * scale,
      top * scale,
      right * scale,
      bottom * scale,
    );
  }
}

/// One tracer does for all, as frames are made one at a time.
final TubeTracer _tracer = TubeTracer();

double _unit(double u) => u.isNaN ? 1 : clampUnit(u);

double _mix(double a, double b, double t) => a + (b - a) * t;

/// Tubes melt into others this many radii away.
const _rest = 1.25;

/// How far a curve may move to save a piece, in radii.
const _tolerance = 0.035;

/// A stroke thinner than this share of the tube isn't drawn.
const _nothing = 0.03;

/// A letter with less than this left to change doesn't melt for it.
const _settled = 0.02;

/// A letter that a stroke could be taken for.
class _Reading {
  const _Reading(this.text, this.font, this.left);

  final String text;
  final TubeFontData font;

  /// How much of the way to that letter is left, from 0 to 1.
  final double left;
}

/// A stroke at one moment.
class _Stroke {
  _Stroke(
    this.points, {
    required this.closed,
    required this.size,
    this.drawn,
    this.nodes,
  });

  /// Where it is without the heat.
  final Float64List points;
  final bool closed;

  /// How thick it is, in radii of its letter.
  final double size;

  /// Where it is drawn, if heat bends it, piece for piece as in [points].
  final Float64List? drawn;

  /// The radii it is drawn with, at weight 1.
  final Float64List? nodes;

  /// A closed stroke can start anywhere: these are eight places.
  late final List<Float64List?> _turns = closed
      ? [for (var i = 0; i < 8; i++) turnCuts(breaksOf(points), i / 8)]
      : const [null];

  /// Nine points along the stroke for each of [_turns].
  late final List<Float64List> _samples = [
    for (final cuts in _turns) _sample(cuts),
  ];

  Float64List _sample(Float64List? cuts) {
    final path = cuts == null ? points : cutStroke(points, cuts);
    final breaks = breaksOf(path);
    final out = Float64List(18);
    for (var i = 0; i <= 8; i++) {
      pointAt(path, breaks, i / 8, out, 2 * i);
    }
    return out;
  }

  _Stroke cut(Float64List cuts) => _Stroke(
    cutStroke(points, cuts),
    closed: closed,
    size: size,
    drawn: drawn == null ? null : cutStroke(drawn!, cuts),
    nodes: nodes == null ? null : cutNodes(nodes!, cuts),
  );
}

/// A letter at one moment, or one that isn't there yet or any more.
class _Glyph {
  _Glyph({
    required this.readings,
    required this.strokes,
    required this.radius,
    required this.x,
    required this.width,
    double? poolX,
    this.poolY = -34,
    this.heat = 0,
    this.speed = 0,
    this.leaving = false,
  }) : poolX = poolX ?? x + width / 2;

  /// The letter it is becoming, and the one it comes from.
  final List<_Reading> readings;
  final List<_Stroke> strokes;
  final double radius;
  final double x;
  final double width;

  /// Where its heat pulls it.
  final double poolX;
  final double poolY;
  final double heat;

  /// How fast it goes towards the first of [readings], as a share of what is
  /// left.
  final double speed;

  /// Whether it is on its way out.
  final bool leaving;

  _Reading? readAs(_Glyph other) {
    final wanted = other.readings.first;
    for (final reading in readings) {
      if (reading.text == wanted.text && identical(reading.font, wanted.font)) {
        return reading;
      }
    }
    return null;
  }

  /// Whether both are the same letter, if perhaps in two fonts.
  bool stands(_Glyph other) =>
      readings.any((reading) => reading.text == other.readings.first.text);
}

/// Every letter of a line as it was when its motion was interrupted.
class TubeSnapshot {
  TubeSnapshot._(
    this._em,
    this._width,
    this._sides,
    this._glyphs, [
    this._speed = 0,
    this._drift = 0,
  ]);

  factory TubeSnapshot._of(TubeLine line) => TubeSnapshot._(
    line.font.em,
    line.width,
    (weight) => _sidesOf(line, weight),
    [
      for (final char in line.chars)
        _Glyph(
          readings: [_Reading(char.text, line.font, 0)],
          strokes: [
            for (final strand in char.strands)
              _Stroke(
                _moved(strand.points, 1, -line.width / 2),
                closed: strand.closed,
                size: strand.size,
              ),
          ],
          radius: line.font.radius,
          x: char.x - line.width / 2,
          width: char.width,
        ),
    ],
  );

  TubeSnapshot._empty(double em)
    : this._(em, 0, (_) => (left: 0, right: 0), const []);

  final double _em;
  final double _width;

  /// Where its box starts and ends, by the weight.
  final TubeSides Function(double weight) _sides;
  final List<_Glyph> _glyphs;

  /// How fast the unchanged letters slide, as a share of what is left.
  final double _speed;

  /// How much wider the line was about to become.
  final double _drift;

  /// The same at the scale of a font whose size is [em] units.
  TubeSnapshot _at(double em) {
    final k = em / _em;
    if (k == 1 || !k.isFinite) return this;
    final sides = _sides;
    return TubeSnapshot._(
      em,
      _width * k,
      (weight) {
        final own = sides(weight);
        return (left: own.left * k, right: own.right * k);
      },
      [
        for (final glyph in _glyphs)
          _Glyph(
            readings: glyph.readings,
            strokes: [
              for (final stroke in glyph.strokes)
                _Stroke(
                  _moved(stroke.points, k, 0),
                  closed: stroke.closed,
                  size: stroke.size,
                  drawn: stroke.drawn == null
                      ? null
                      : _moved(stroke.drawn!, k, 0),
                  nodes: stroke.nodes == null
                      ? null
                      : Float64List.fromList([
                          for (final r in stroke.nodes!) r * k,
                        ]),
                ),
            ],
            radius: glyph.radius * k,
            x: glyph.x * k,
            width: glyph.width * k,
            poolX: glyph.poolX * k,
            poolY: glyph.poolY * k,
            heat: glyph.heat,
            speed: glyph.speed,
            leaving: glyph.leaving,
          ),
      ],
      _speed,
      _drift * k,
    );
  }
}

TubeSides _sidesOf(TubeLine line, double weight) => (
  left: line.left(weight) - line.width / 2,
  right: line.right(weight) - line.width / 2,
);

Float64List _moved(Float64List points, double scale, double dx) {
  final out = Float64List(points.length);
  for (var i = 0; i < points.length; i += 2) {
    out[i] = points[i] * scale + dx;
    out[i + 1] = points[i + 1] * scale;
  }
  return out;
}

/// Two strokes with as many pieces each, one of which becomes the other.
class _Pair {
  _Pair(this.a, this.b, Float64List shares, int order)
    : count = pieceCount(a.points),
      sag = Float64List(2 * shares.length - 1),
      bead = Float64List(shares.length) {
    for (var i = 0; i < shares.length; i++) {
      bead[i] = math.sin(shares[i] * 5.2 + order * 2.1 + 1);
      sag[2 * i] = _sagAt(shares[i], order);
      if (i == 0) continue;
      sag[2 * i - 1] = _sagAt((shares[i - 1] + shares[i]) / 2, order);
    }
  }

  static double _sagAt(double share, int order) =>
      math.sin(math.pi * clampUnit(share)) *
      (1 + 0.35 * math.sin(order * 1.7 + share * 3));

  final _Stroke a;
  final _Stroke b;
  final int count;

  /// How far each point hangs down in the heat.
  final Float64List sag;

  /// How the thickness swells in the heat, at the end of each piece.
  final Float64List bead;

  /// What an interrupted motion drew beside what this one would at its start. It
  /// fades, so that nothing jumps.
  Float64List? strayPoints;
  Float64List? strayNodes;
}

class _Letter {
  _Letter(
    this.a,
    this.b, {
    required this.gain,
    required this.speed,
    required this.pairs,
  }) : solid = gain < _settled,
       x = b.poolX;

  final _Glyph a;
  final _Glyph b;

  /// How hot it gets: not at all if it is the letter already.
  final double gain;
  final double speed;
  final List<_Pair> pairs;
  final bool solid;

  /// Where it is in the line, for the order from left to right.
  double x;

  /// How much later than the first letter it starts.
  double delay = 0;

  // Where it is now.
  double set = 0;
  double grown = 0;
  double heat = 0;
  double stray = 0;
}

/// Goes to the end of a move that starts at [speed], a share of the way a time.
double _carryOn(double to, double t, double speed) {
  final x = clampUnit(t / to);
  // Above 2 it would overshoot.
  final v = math.min(speed * to, 2.0);
  return smoother(0, 1, x) + v * x * (1 - x * x * (6 - x * (8 - 3 * x)));
}

/// Turns one line into another. Letters that stay are solid and slide. The
/// others swell, sag and run together, and set as the new ones, from left to
/// right.
class TubeMorph extends TubeMotion {
  /// From one line to another. No line is an empty one: then each letter grows
  /// from a drop. [moving] is where an interrupted motion was, and takes the place
  /// of [from]. [stagger] is how much of the time lies between the first and the
  /// last letter's start.
  factory TubeMorph.between(
    TubeLine? from,
    TubeLine? to, {
    TubeSnapshot? moving,
    double stagger = 0.28,
  }) {
    final em = to?.font.em ?? moving?._em ?? from?.font.em ?? 1;
    final start =
        (moving ?? (from == null ? null : TubeSnapshot._of(from)))?._at(em) ??
        TubeSnapshot._empty(em);
    final end = to == null ? TubeSnapshot._empty(em) : TubeSnapshot._of(to);
    final change = end._width - start._width;
    return TubeMorph._(
      em: em,
      fromWidth: start._width,
      toWidth: end._width,
      fromSides: start._glyphs.isEmpty ? _around(start, end) : start._sides,
      toSides: end._glyphs.isEmpty ? _around(end, start) : end._sides,
      fromRadius: start._glyphs.isEmpty ? null : start._glyphs.first.radius,
      toRadius: to?.font.radius,
      // Letters that turn back start from rest.
      speed: change * start._drift > 0 ? start._speed : 0,
      stagger: clampUnit(stagger).clamp(0, 0.9).toDouble(),
      pour: start._glyphs.isEmpty,
      drain: end._glyphs.isEmpty,
      letters: _plan(start._glyphs, end._glyphs),
    );
  }

  TubeMorph._({
    required this._em,
    required this._fromWidth,
    required this._toWidth,
    required this._fromSides,
    required this._toSides,
    required double? fromRadius,
    required double? toRadius,
    required this._speed,
    required this._stagger,
    required this._pour,
    required this._drain,
    required this._letters,
  }) : _fromRadius = fromRadius ?? toRadius ?? 0,
       _toRadius = toRadius ?? fromRadius ?? 0 {
    if (_letters.isEmpty) return;
    final xs = _letters.map((letter) => letter.x);
    final first = xs.reduce(math.min);
    final span = xs.reduce(math.max) - first;
    for (final letter in _letters) {
      if (span > 0) letter.delay = (letter.x - first) / span * _stagger;
    }
  }

  /// The sides of a line without letters, where the [other] one has its middle, so
  /// that the letters there don't move aside.
  static TubeSides Function(double weight) _around(
    TubeSnapshot line,
    TubeSnapshot other,
  ) => (weight) {
    final own = line._sides(weight);
    final around = other._sides(weight);
    final shift = (around.left + around.right) / 2 - (own.left + own.right) / 2;
    return (left: own.left + shift, right: own.right + shift);
  };

  @override
  final double _em;
  final double _fromWidth;
  final double _toWidth;
  final TubeSides Function(double weight) _fromSides;
  final TubeSides Function(double weight) _toSides;
  final double _fromRadius;
  final double _toRadius;
  final double _speed;
  final double _stagger;

  /// Whether the line comes from nothing.
  final bool _pour;

  /// Whether nothing is left of it.
  final bool _drain;
  final List<_Letter> _letters;

  double _slide(double u) =>
      _speed > 0 ? _carryOn(0.9, u, _speed) : smoother(0.05, 0.9, u);

  double _change(_Letter letter, double u) {
    if (letter.solid) return _slide(u);
    if (letter.speed > 0) {
      return _carryOn(0.8 * (1 - _stagger), u, letter.speed);
    }
    return smoother(0.22, 0.80, (u - letter.delay) / (1 - _stagger));
  }

  void _move(_Letter letter, double u) {
    letter.set = _change(letter, u);
    final t = letter.solid
        ? u
        : clampUnit(
            (u - (letter.speed > 0 ? 0 : letter.delay)) / (1 - _stagger),
          );
    final bell = letter.solid
        ? 0.0
        : letter.gain * smoother(0, 0.42, t) * (1 - smoother(0.5, 1, t));
    letter.stray = 1 - smoother(0, 0.5, t);
    // With no other letters to run out of, one starts as a drop and then opens,
    // and ends as it began.
    letter.grown = _pour
        ? smoother(0.02, 0.5, t)
        : (_drain ? smoother(0.5, 0.98, t) : letter.set);
    letter.heat = 1 - (1 - bell) * (1 - letter.a.heat * letter.stray);
  }

  @override
  TubeSides _sidesAt(double u, double weight) {
    final slide = _slide(_unit(u));
    final from = _fromSides(weight);
    final to = _toSides(weight);
    return (
      left: _mix(from.left, to.left, slide),
      right: _mix(from.right, to.right, slide),
    );
  }

  @override
  double _radiusAt(double u) => _mix(_fromRadius, _toRadius, _slide(_unit(u)));

  @override
  void _strokes(double u, double weight, _Draw draw) {
    final now = _unit(u);
    for (final letter in _letters) {
      _move(letter, now);
      final r = _mix(letter.a.radius, letter.b.radius, letter.set) * weight;
      for (final pair in letter.pairs) {
        final size = _sizeOf(letter, pair);
        if (size < _nothing) continue;
        _bend(
          letter,
          pair,
          letter.set,
          letter.grown,
          letter.heat,
          letter.stray,
        );
        for (var i = 0; i <= pair.count; i++) {
          _tracer.nodes[i] *= weight;
        }
        draw(pair.count, radius: r, size: size, heat: letter.heat);
      }
    }
  }

  /// How thick a stroke is now, in radii.
  static double _sizeOf(_Letter letter, _Pair pair) {
    final a = letter.a.radius;
    final b = letter.b.radius;
    if (a == b) return _mix(pair.a.size, pair.b.size, letter.grown);
    final r = _mix(a, b, letter.set);
    return r > 0 ? _mix(pair.a.size * a, pair.b.size * b, letter.grown) / r : 0;
  }

  /// Puts a stroke into the tracer: its shape [set] of the way, its thickness
  /// [grown] of the way, and bent by the [heat].
  static void _bend(
    _Letter letter,
    _Pair pair,
    double set,
    double grown,
    double heat,
    double stray,
  ) {
    final n = pair.count;
    final tracer = _tracer..room(n);
    final points = tracer.points;
    final nodes = tracer.nodes;
    final from = pair.a.points;
    final to = pair.b.points;
    final length = 4 * n + 2;
    for (var i = 0; i < length; i++) {
      points[i] = _mix(from[i], to[i], set);
    }
    if (heat > 0) {
      // The stroke goes slack: each point moves towards its neighbours.
      final slack = heat * 0.5;
      for (var pass = 0; pass < 3; pass++) {
        var x = points[0];
        var y = points[1];
        for (var i = 2; i < length - 2; i += 2) {
          final ownX = points[i];
          final ownY = points[i + 1];
          points[i] = _mix(ownX, (x + points[i + 2]) / 2, slack);
          points[i + 1] = _mix(ownY, (y + points[i + 3]) / 2, slack);
          x = ownX;
          y = ownY;
        }
      }
      // And it sinks into a pool.
      final poolX = _mix(letter.a.poolX, letter.b.poolX, set);
      final poolY = _mix(letter.a.poolY, letter.b.poolY, set);
      final narrow = 1 - heat * 0.30;
      final low = 1 - heat * 0.46;
      for (var i = 0; i < length; i += 2) {
        points[i] = poolX + (points[i] - poolX) * narrow;
        points[i + 1] =
            poolY +
            8 * heat +
            (points[i + 1] - poolY) * low +
            heat * 11 * pair.sag[i >> 1];
      }
    }
    final radius = _mix(
      pair.a.size * letter.a.radius,
      pair.b.size * letter.b.radius,
      grown,
    );
    final swell = radius * (1 + heat * 0.75);
    for (var i = 0; i <= n; i++) {
      nodes[i] = swell * (1 + heat * 0.16 * pair.bead[i]);
    }
    final strayPoints = pair.strayPoints;
    final strayNodes = pair.strayNodes;
    if (stray <= 0 || strayPoints == null || strayNodes == null) return;
    for (var i = 0; i < length; i++) {
      points[i] += strayPoints[i] * stray;
    }
    for (var i = 0; i <= n; i++) {
      nodes[i] = math.max(0, nodes[i] + strayNodes[i] * stray);
    }
  }

  @override
  TubeSnapshot snapshot(double u, {double weight = 1}) {
    final now = _unit(u);
    final glyphs = <_Glyph>[];
    for (final letter in _letters) {
      _move(letter, now);
      final set = letter.set;
      final strokes = <_Stroke>[];
      for (final pair in letter.pairs) {
        final size = _sizeOf(letter, pair);
        if (size < _nothing) continue;
        final n = pair.count;
        final points = Float64List(4 * n + 2);
        for (var i = 0; i < points.length; i++) {
          points[i] = _mix(pair.a.points[i], pair.b.points[i], set);
        }
        final bent =
            letter.heat > 0 || letter.stray > 0 && pair.strayPoints != null;
        if (bent) {
          _bend(letter, pair, set, letter.grown, letter.heat, letter.stray);
        }
        strokes.add(
          _Stroke(
            points,
            closed: (pair.a.closed || pair.b.closed) && _meets(points),
            size: size,
            drawn: bent ? _tracer.points.sublist(0, points.length) : null,
            nodes: bent ? _tracer.nodes.sublist(0, n + 1) : null,
          ),
        );
      }
      if (strokes.isEmpty) continue;
      final a = letter.a;
      final b = letter.b;
      final left = 1 - set;
      glyphs.add(
        _Glyph(
          readings: [
            for (final reading in b.readings)
              _Reading(reading.text, reading.font, letter.gain * left),
            for (final reading in a.readings)
              _Reading(reading.text, reading.font, _mix(reading.left, 1, set)),
          ],
          strokes: strokes,
          radius: _mix(a.radius, b.radius, set),
          x: _mix(a.x, b.x, set),
          width: _mix(a.width, b.width, set),
          poolX: _mix(a.poolX, b.poolX, set),
          poolY: _mix(a.poolY, b.poolY, set),
          heat: letter.heat,
          speed: _speedOf((u) => _change(letter, u), now),
          leaving: b.readings.isEmpty,
        ),
      );
    }
    final width = _mix(_fromWidth, _toWidth, _slide(now));
    // Not worked out again later, as it would hold on to every motion before it.
    final sides = _sidesAt(now, weight);
    return TubeSnapshot._(
      _em,
      width,
      (_) => sides,
      glyphs,
      _speedOf(_slide, now),
      _toWidth - width,
    );
  }

  /// How fast a move goes at [u], as a share of what is left of it.
  static double _speedOf(double Function(double u) move, double u) {
    final left = 1 - move(u);
    if (left < 0.02) return 0;
    return math.max(0, (move(u + 1e-3) - move(u)) / 1e-3 / left);
  }

  static bool _meets(Float64List points) =>
      (points[0] - points[points.length - 2]).abs() < 1e-6 &&
      (points[1] - points[points.length - 1]).abs() < 1e-6;
}

/// Which letter becomes which, and how.
List<_Letter> _plan(List<_Glyph> from, List<_Glyph> to) {
  final matches = _match(from, to);
  // The nearest letters on both sides that have a place in both lines.
  final n = matches.length;
  final before = List.filled(n, -1);
  final after = List.filled(n, -1);
  for (var i = 1; i < n; i++) {
    before[i] = _whole(matches[i - 1]) ? i - 1 : before[i - 1];
  }
  for (var i = n - 2; i >= 0; i--) {
    after[i] = _whole(matches[i + 1]) ? i + 1 : after[i + 1];
  }

  /// Nothing but a drop, beside where that neighbour is in the line that
  /// doesn't have the letter.
  _Glyph drop(int i, _Glyph other, {required bool atEnd}) {
    final left = before[i];
    final right = after[i];
    final onLeft = left >= 0 && (right < 0 || i - left <= right - i);
    final at = onLeft ? left : right;
    var x = other.x + other.width / 2;
    if (at >= 0) {
      final near = atEnd ? matches[at].$2! : matches[at].$1!;
      x = onLeft ? near.x + near.width + 4 : near.x - 4;
    }
    return _Glyph(
      readings: const [],
      strokes: const [],
      radius: other.radius,
      x: x,
      width: 0,
      poolY: -26,
    );
  }

  return [
    for (final (i, (a, b)) in matches.indexed)
      _letter(a ?? drop(i, b!, atEnd: false), b ?? drop(i, a!, atEnd: true)),
  ];
}

bool _whole((_Glyph?, _Glyph?) match) => match.$1 != null && match.$2 != null;

_Letter _letter(_Glyph a, _Glyph b) {
  final reading = b.readings.isEmpty ? null : a.readAs(b);
  // A letter already half the one it should be needs half the heat.
  final gain = reading?.left ?? 1.0;
  final goesOn =
      reading != null && identical(reading, a.readings.first) && !a.leaving;
  // One that was leaving leaves, even if it is interrupted again and again.
  final speed = a.leaving && b.readings.isEmpty
      ? math.max(a.speed, 1.5)
      : (goesOn ? a.speed : 0.0);
  final letter = _Letter(
    a,
    b,
    gain: gain,
    speed: speed,
    // A letter that stays is laid on itself first, or its strokes would change
    // places when it slides far.
    pairs: _pairs(
      _strokesOf(a),
      _strokesOf(b),
      gain < _settled ? b.x - a.x : 0,
    ),
  );
  if (b.readings.isEmpty) letter.x = a.poolX;
  for (final pair in letter.pairs) {
    final drawn = pair.a.drawn;
    final nodes = pair.a.nodes;
    if (drawn == null || nodes == null) continue;
    TubeMorph._bend(letter, pair, 0, 0, a.heat, 0);
    pair
      ..strayPoints = Float64List.fromList([
        for (var i = 0; i < drawn.length; i++) drawn[i] - _tracer.points[i],
      ])
      ..strayNodes = Float64List.fromList([
        for (var i = 0; i < nodes.length; i++) nodes[i] - _tracer.nodes[i],
      ]);
  }
  return letter;
}

/// A letter without strokes counts as a drop where its pool is.
List<_Stroke> _strokesOf(_Glyph glyph) => glyph.strokes.isNotEmpty
    ? glyph.strokes
    : [
        _Stroke(
          Float64List.fromList([
            for (var i = 0; i < 3; i++) ...[glyph.poolX, glyph.poolY],
          ]),
          closed: false,
          size: 0,
        ),
      ];

/// Beyond this many comparisons letters are matched by their place alone.
const _mostComparisons = 250000;

/// Pairs the letters so that the fewest change. One without a partner comes or
/// goes.
List<(_Glyph?, _Glyph?)> _match(List<_Glyph> a, List<_Glyph> b) {
  final out = <(_Glyph?, _Glyph?)>[];
  var i = 0;
  var j = 0;
  while (i < a.length && j < b.length && a[i].stands(b[j])) {
    out.add((a[i++], b[j++]));
  }
  final skip = i;
  final n = a.length - skip;
  final m = b.length - skip;
  if (n * m > _mostComparisons) {
    for (var k = skip; k < math.max(a.length, b.length); k++) {
      out.add((k < a.length ? a[k] : null, k < b.length ? b[k] : null));
    }
    return out;
  }
  const alone = 1.1;
  final cost = Float64List((n + 1) * (m + 1));
  double costAt(int i, int j) => cost[i * (m + 1) + j];
  double turn(int i, int j) =>
      costAt(i + 1, j + 1) + (a[skip + i].stands(b[skip + j]) ? 0 : 1);
  for (i = n; i >= 0; i--) {
    for (j = m; j >= 0; j--) {
      cost[i * (m + 1) + j] = i == n || j == m
          ? (n - i + m - j) * alone
          : math.min(
              turn(i, j),
              math.min(costAt(i + 1, j) + alone, costAt(i, j + 1) + alone),
            );
    }
  }
  i = j = 0;
  while (i < n || j < m) {
    if (i < n && j < m && costAt(i, j) == turn(i, j)) {
      out.add((a[skip + i++], b[skip + j++]));
    } else if (j == m || i < n && costAt(i, j) == costAt(i + 1, j) + alone) {
      out.add((a[skip + i++], null));
    } else {
      out.add((null, b[skip + j++]));
    }
  }
  return out;
}

/// How two strokes lie on each other best: how far apart they are then, where
/// each starts if it is closed, and whether the second runs backwards.
typedef _Fit = ({double apart, int a, int b, bool backwards});

_Fit _align(_Stroke a, _Stroke b, double slide) {
  _Fit best = (apart: double.infinity, a: 0, b: 0, backwards: false);
  // Of two closed strokes only one has to turn.
  final turns = a.closed && b.closed ? 1 : a._samples.length;
  for (var i = 0; i < turns; i++) {
    final p = a._samples[i];
    for (var j = 0; j < b._samples.length; j++) {
      final q = b._samples[j];
      var along = 0.0;
      var against = 0.0;
      for (var k = 0; k < 18; k += 2) {
        final dx = p[k] - q[k] + slide;
        final dy = p[k + 1] - q[k + 1];
        final ex = p[k] - q[16 - k] + slide;
        final ey = p[k + 1] - q[17 - k];
        along += dx * dx + dy * dy;
        against += ex * ex + ey * ey;
      }
      // Ends that fit as well either way, as with a drop, are left as they are.
      if (along < best.apart - 1e-6) {
        best = (apart: along, a: i, b: j, backwards: false);
      }
      if (against < best.apart - 1e-6) {
        best = (apart: against, a: i, b: j, backwards: true);
      }
    }
  }
  return best;
}

_Pair _pair(_Stroke from, _Stroke to, double slide, int order) {
  final fit = _align(from, to, slide);
  var a = from;
  var b = to;
  final turnA = from._turns[fit.a];
  final turnB = to._turns[fit.b];
  if (turnA != null) a = a.cut(turnA);
  if (turnB != null) b = b.cut(turnB);
  if (fit.backwards) b = b.cut(reverseCuts(pieceCount(b.points)));
  final breaksA = breaksOf(a.points);
  final breaksB = breaksOf(b.points);
  // Both get as many pieces as the one with more.
  if (breaksA.length >= breaksB.length) {
    b = b.cut(splitCuts(breaksB, snapBreaks(breaksA, breaksB)));
    return _Pair(a, b, breaksA, order);
  }
  a = a.cut(splitCuts(breaksA, snapBreaks(breaksB, breaksA)));
  return _Pair(a, b, breaksB, order);
}

/// Gives every stroke the nearest one of the other letter. Where that has fewer,
/// some are taken more than once. [slide] is how far the whole letter goes, if it
/// stays the same.
List<_Pair> _pairs(List<_Stroke> a, List<_Stroke> b, double slide) {
  final aIsMore = a.length >= b.length;
  final many = aIsMore ? a : b;
  final few = aIsMore ? b : a;
  final apart = [
    for (final x in many)
      [for (final y in few) _align(x, y, aIsMore ? slide : -slide).apart],
  ];
  final order =
      [
        for (var i = 0; i < many.length; i++)
          for (var j = 0; j < few.length; j++) (i, j),
      ]..sort((p, q) {
        final by = apart[p.$1][p.$2].compareTo(apart[q.$1][q.$2]);
        if (by != 0) return by;
        return p.$1 != q.$1 ? p.$1 - q.$1 : p.$2 - q.$2;
      });
  final partner = List.filled(many.length, -1);
  final taken = List.filled(few.length, false);
  for (final (i, j) in order) {
    if (partner[i] >= 0 || taken[j]) continue;
    partner[i] = j;
    taken[j] = true;
  }
  for (var i = 0; i < many.length; i++) {
    if (partner[i] >= 0) continue;
    partner[i] = 0;
    for (var j = 1; j < few.length; j++) {
      if (apart[i][j] < apart[i][partner[i]]) partner[i] = j;
    }
  }
  return [
    for (var i = 0; i < many.length; i++)
      aIsMore
          ? _pair(many[i], few[partner[i]], slide, i)
          : _pair(few[partner[i]], many[i], slide, i),
  ];
}

/// A line that stands still.
class TubeStill extends TubeMotion {
  /// Holds [line].
  const TubeStill(this.line);

  /// The line.
  final TubeLine line;

  @override
  double get _em => line.font.em;

  @override
  double _radiusAt(double u) => line.font.radius;

  @override
  TubeSides _sidesAt(double u, double weight) => _sidesOf(line, weight);

  @override
  void _strokes(double u, double weight, _Draw draw) {
    final r = line.font.radius * weight;
    for (final char in line.chars) {
      for (final strand in char.strands) {
        final n = pieceCount(strand.points);
        _tracer
          ..room(n)
          ..points.setAll(0, strand.points)
          ..nodes.fillRange(0, n + 1, r * strand.size);
        draw(n, radius: r, size: strand.size, shift: -line.width / 2);
      }
    }
  }

  @override
  TubeSnapshot snapshot(double u, {double weight = 1}) =>
      TubeSnapshot._of(line);
}

/// A stroke in the order of the pen.
class _Written {
  _Written(this.strand, this.start, double dotLength)
    : count = pieceCount(strand.points) {
    ends = Float64List(count + 1);
    for (var i = 0; i < count; i++) {
      ends[i + 1] = ends[i] + pieceLength(strand.points, i);
    }
    length = strand.dot ? dotLength : ends[count];
  }

  final TubeStrand strand;

  /// How far the pen has gone when it gets here.
  final double start;
  final int count;

  /// Where the pieces end along the stroke.
  late final Float64List ends;
  late final double length;
}

/// Writes a line with a pen: letter after letter, each stroke along its length,
/// with a tip of hot glass that cools behind it.
class TubeWriting extends TubeMotion {
  /// Writes [line].
  TubeWriting(this.line) {
    final radius = line.font.radius;
    var start = 0.0;
    final chars = line.chars;
    for (var i = 0; i < chars.length; i++) {
      final strokes = <_Written>[];
      for (final strand in penOrder(
        chars[i],
        before: i > 0 ? chars[i - 1] : null,
        after: i < chars.length - 1 ? chars[i + 1] : null,
        radius: radius,
      )) {
        final stroke = _Written(strand, start, 4 * radius);
        strokes.add(stroke);
        start += stroke.length;
      }
      _chars.add(strokes);
    }
    _tail = 6 * radius;
    _way = start + _tail;
  }

  /// The line.
  final TubeLine line;

  /// The strokes of each letter.
  final List<List<_Written>> _chars = [];

  /// How far behind the pen the glass is still hot.
  late final double _tail;
  late final double _way;

  double _penAt(double u) {
    final t = _unit(u);
    return t * t * (3 - 2 * t) * _way;
  }

  /// Puts what the pen has drawn of a stroke into the tracer. Gives the number of
  /// pieces.
  int _draw(_Written stroke, double pen) {
    final drawn = math.min(pen - stroke.start, stroke.length);
    final n = stroke.count;
    final tracer = _tracer..room(n + 4);
    final points = tracer.points;
    final nodes = tracer.nodes;
    final from = stroke.strand.points;
    final full = line.font.radius * stroke.strand.size * _sizeAt(stroke, pen);
    double radiusAt(double length) {
      final hot = clampUnit(1 - (pen - stroke.start - length) / _tail);
      return full * (1 + 0.4 * hot * hot);
    }

    if (stroke.strand.dot) {
      points.setAll(0, from);
      nodes.fillRange(0, n + 1, radiusAt(drawn));
      return n;
    }
    points[0] = from[0];
    points[1] = from[1];
    nodes[0] = radiusAt(0);
    var count = 0;
    var at = 0.0;
    var i = 0;
    while (at < drawn && i < n) {
      // The heat needs breaks of its own, as a radius changes evenly in a piece.
      var next = math.min(stroke.ends[i + 1], drawn);
      for (var third = 3; third > 0; third--) {
        final mark = pen - stroke.start - _tail * third / 3;
        if (mark > at + 1e-6 && mark < next - 1e-6) {
          next = mark;
          break;
        }
      }
      final base = stroke.ends[i];
      final own = stroke.ends[i + 1] - base;
      if (own > 0) {
        final cut = _cut
          ..[0] = i.toDouble()
          ..[1] = clampUnit((at - base) / own)
          ..[2] = clampUnit((next - base) / own);
        cutPiece(from, cut, points, 4 * count + 2);
        nodes[++count] = radiusAt(next);
      }
      at = next;
      if (at >= stroke.ends[i + 1]) i++;
    }
    return count;
  }

  static final Float64List _cut = Float64List(3);

  /// Where the pen touches down, a stroke grows from nothing.
  double _sizeAt(_Written stroke, double pen) => smoother(
    0,
    math.min(2 * line.font.radius, stroke.length),
    pen - stroke.start,
  );

  @override
  double get _em => line.font.em;

  @override
  double _radiusAt(double u) => line.font.radius;

  @override
  TubeSides _sidesAt(double u, double weight) => _sidesOf(line, weight);

  @override
  void _strokes(double u, double weight, _Draw draw) {
    final pen = _penAt(u);
    if (pen >= _way) return TubeStill(line)._strokes(u, weight, draw);
    final r = line.font.radius * weight;
    for (final strokes in _chars) {
      for (final stroke in strokes) {
        if (pen <= stroke.start) continue;
        final n = _draw(stroke, pen);
        for (var i = 0; i <= n; i++) {
          _tracer.nodes[i] *= weight;
        }
        draw(
          n,
          radius: r,
          size: stroke.strand.size * _sizeAt(stroke, pen),
          shift: -line.width / 2,
        );
      }
    }
  }

  @override
  TubeSnapshot snapshot(double u, {double weight = 1}) {
    final pen = _penAt(u);
    if (pen >= _way) return TubeSnapshot._of(line);
    final shift = -line.width / 2;
    final glyphs = <_Glyph>[];
    for (final (i, char) in line.chars.indexed) {
      final strokes = <_Stroke>[];
      var drawn = 0.0;
      var length = 0.0;
      for (final stroke in _chars[i]) {
        length += stroke.length;
        if (pen <= stroke.start) continue;
        drawn += math.min(pen - stroke.start, stroke.length);
        final size = stroke.strand.size * _sizeAt(stroke, pen);
        final n = _draw(stroke, pen);
        if (size < _nothing || n == 0) continue;
        final points = _moved(_tracer.points.sublist(0, 4 * n + 2), 1, shift);
        strokes.add(
          _Stroke(
            points,
            closed: stroke.strand.closed && TubeMorph._meets(points),
            size: size,
            drawn: points,
            nodes: _tracer.nodes.sublist(0, n + 1),
          ),
        );
      }
      if (strokes.isEmpty) continue;
      glyphs.add(
        _Glyph(
          readings: [
            _Reading(
              char.text,
              line.font,
              length > 0 ? clampUnit(1 - drawn / length) : 0,
            ),
          ],
          strokes: strokes,
          radius: line.font.radius,
          x: char.x + shift,
          width: char.width,
        ),
      );
    }
    return TubeSnapshot._(
      line.font.em,
      line.width,
      (weight) => _sidesOf(line, weight),
      glyphs,
    );
  }
}
