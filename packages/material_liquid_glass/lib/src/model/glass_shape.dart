// Ported from GlassCorners.kt and the geometry half of GlassScopeNode.kt.
// Pure data and math: no engine, no platform.
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

/// The most shapes one surface can merge. The shader's arrays are this long.
const int kMaxGlassShapes = 8;

/// Corner radii that follow the text direction.
@immutable
class GlassCorners {
  /// Creates corners with a radius each.
  const GlassCorners({
    required this.topStart,
    required this.topEnd,
    required this.bottomEnd,
    required this.bottomStart,
  });

  /// Creates four corners with the same [radius].
  const GlassCorners.all(double radius)
    : topStart = radius,
      topEnd = radius,
      bottomEnd = radius,
      bottomStart = radius;

  /// The radius at the top, where a line of text starts.
  final double topStart;

  /// The radius at the top, where a line of text ends.
  final double topEnd;

  /// The radius at the bottom, where a line of text ends.
  final double bottomEnd;

  /// The radius at the bottom, where a line of text starts.
  final double bottomStart;

  /// These corners on the way to a [radius] for all of them.
  @internal
  GlassCorners towards(double radius, double t) {
    double to(double own) => own + (radius - own) * t;
    return GlassCorners(
      topStart: to(topStart),
      topEnd: to(topEnd),
      bottomEnd: to(bottomEnd),
      bottomStart: to(bottomStart),
    );
  }

  /// Returns the physical corners for a text [direction].
  GlassCornerRadii resolve(TextDirection direction) {
    final ltr = direction == TextDirection.ltr;
    return GlassCornerRadii(
      topLeft: ltr ? topStart : topEnd,
      topRight: ltr ? topEnd : topStart,
      bottomRight: ltr ? bottomEnd : bottomStart,
      bottomLeft: ltr ? bottomStart : bottomEnd,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GlassCorners &&
      other.topStart == topStart &&
      other.topEnd == topEnd &&
      other.bottomEnd == bottomEnd &&
      other.bottomStart == bottomStart;

  @override
  int get hashCode => Object.hash(topStart, topEnd, bottomEnd, bottomStart);
}

/// Physical corners, in the order the shader takes them.
@immutable
class GlassCornerRadii {
  /// Creates physical corners.
  const GlassCornerRadii({
    required this.topLeft,
    required this.topRight,
    required this.bottomRight,
    required this.bottomLeft,
  });

  /// The top left radius.
  final double topLeft;

  /// The top right radius.
  final double topRight;

  /// The bottom right radius.
  final double bottomRight;

  /// The bottom left radius.
  final double bottomLeft;

  @override
  bool operator ==(Object other) =>
      other is GlassCornerRadii &&
      other.topLeft == topLeft &&
      other.topRight == topRight &&
      other.bottomRight == bottomRight &&
      other.bottomLeft == bottomLeft;

  @override
  int get hashCode => Object.hash(topLeft, topRight, bottomRight, bottomLeft);

  /// Returns these corners with every radius multiplied by [scale].
  GlassCornerRadii operator *(double scale) => GlassCornerRadii(
    topLeft: topLeft * scale,
    topRight: topRight * scale,
    bottomRight: bottomRight * scale,
    bottomLeft: bottomLeft * scale,
  );
}

/// The outline of a glass shape.
enum GlassForm {
  /// A box with round corners.
  box,

  /// A triangle with round corners and sides that bulge, its tip at the bottom.
  /// It fills its box, and big bulges reach a little past the sides. The
  /// corners all take the [GlassCorners.topStart] radius.
  petal,
}

/// What a glass shape looks like, apart from where it is.
@immutable
class GlassShapeSpec {
  /// Creates a shape's look.
  const GlassShapeSpec({
    required this.corners,
    this.tint = const Color(0x00000000),
    this.scale = 1,
    this.mergeRadius = 0,
    this.form = GlassForm.box,
    this.bulge = 0.4,
    this.turn = 0,
    this.glow = 0,
    this.emphasis = 0,
    this.accent = 0,
  });

  /// The corner radii. Any past half the shorter side make a pill.
  final GlassCorners corners;

  /// Mixed into the bent backdrop. Its alpha is the strength.
  final Color tint;

  /// Scales the shape about its center, without touching layout.
  final double scale;

  /// How far this shape reaches to melt into its neighbors.
  final double mergeRadius;

  /// The outline.
  final GlassForm form;

  /// How far the sides of a [GlassForm.petal] bulge, from 0 (straight) to 1.
  /// The top bulges less where more would tear the shape.
  final double bulge;

  /// Turns the shape about its center, in radians, without touching layout.
  final double turn;

  /// How strongly the inside of the edge glows white, from 0 to 1. It reaches
  /// `GlassAppearance.glowWidth` in.
  final double glow;

  /// How much this shape stands out, from 0 to 1, such as the selected one of a
  /// few. A `GlassStyle` uses it to choose a tint.
  final double emphasis;

  /// How much this shape keeps its own [tint] whatever the `GlassStyle` is, from
  /// 0 to 1. For a tint that says something, such as that a switch is on.
  final double accent;
}

/// One shape as an engine sees it, in logical pixels relative to its group.
@immutable
class GlassShapeData {
  /// Creates a placed shape.
  const GlassShapeData({
    required this.center,
    required this.halfSize,
    required this.radii,
    required this.tint,
    required this.mergeRadius,
    this.form = GlassForm.box,
    this.bulge = 0,
    this.turn = 0,
    this.glow = 0,
    this.emphasis = 0,
  });

  /// Places [spec] at [rect].
  factory GlassShapeData.place(
    Rect rect,
    GlassShapeSpec spec,
    TextDirection direction, {
    double groupMergeRadius = 0,
  }) {
    final scale = math.max(0.0, spec.scale);
    return GlassShapeData(
      center: rect.center,
      halfSize: Size(rect.width / 2 * scale, rect.height / 2 * scale),
      radii: spec.corners.resolve(direction) * scale,
      tint: spec.tint,
      mergeRadius: math.max(spec.mergeRadius, groupMergeRadius),
      form: spec.form,
      bulge: spec.bulge,
      turn: spec.turn,
      glow: spec.glow,
      emphasis: spec.emphasis,
    );
  }

  /// The middle of the shape.
  final Offset center;

  /// Half the width and half the height.
  final Size halfSize;

  /// The physical corner radii.
  final GlassCornerRadii radii;

  /// Mixed into the bent backdrop. Its alpha is the strength.
  final Color tint;

  /// How far the shape reaches to melt into its neighbors.
  final double mergeRadius;

  /// The outline.
  final GlassForm form;

  /// How far the sides of a petal bulge.
  final double bulge;

  /// How far it is turned about its center, in radians.
  final double turn;

  /// How strongly the inside of the edge glows.
  final double glow;

  /// How much it stands out.
  final double emphasis;

  /// This shape with its edge moved in by [by].
  GlassShapeData deflate(double by) {
    double less(double value) => math.max(0, value - by);
    return GlassShapeData(
      center: center,
      halfSize: Size(less(halfSize.width), less(halfSize.height)),
      radii: GlassCornerRadii(
        topLeft: less(radii.topLeft),
        topRight: less(radii.topRight),
        bottomRight: less(radii.bottomRight),
        bottomLeft: less(radii.bottomLeft),
      ),
      tint: tint,
      mergeRadius: mergeRadius,
      form: form,
      bulge: bulge,
      turn: turn,
      glow: glow,
      emphasis: emphasis,
    );
  }

  /// This shape with only [share] of its color and glow.
  GlassShapeData faded(double share) => _with(
    tint: tint.withValues(alpha: tint.a * share),
    glow: glow * share,
  );

  /// This shape with another [tint].
  GlassShapeData tinted(Color tint) => _with(tint: tint);

  GlassShapeData _with({Color? tint, double? glow, double? mergeRadius}) =>
      GlassShapeData(
        center: center,
        halfSize: halfSize,
        radii: radii,
        tint: tint ?? this.tint,
        mergeRadius: mergeRadius ?? this.mergeRadius,
        form: form,
        bulge: bulge,
        turn: turn,
        glow: glow ?? this.glow,
        emphasis: emphasis,
      );

  @override
  bool operator ==(Object other) =>
      other is GlassShapeData &&
      other.center == center &&
      other.halfSize == halfSize &&
      other.radii == radii &&
      other.tint == tint &&
      other.mergeRadius == mergeRadius &&
      other.form == form &&
      other.bulge == bulge &&
      other.turn == turn &&
      other.glow == glow &&
      other.emphasis == emphasis;

  @override
  int get hashCode => Object.hash(
    center,
    halfSize,
    radii,
    tint,
    mergeRadius,
    form,
    bulge,
    turn,
    glow,
    emphasis,
  );

  /// Whether there is nothing to draw.
  bool get isEmpty => halfSize.width <= 0 || halfSize.height <= 0;

  /// The shape's box, before any [turn].
  Rect get rect => Rect.fromCenter(
    center: center,
    width: halfSize.width * 2,
    height: halfSize.height * 2,
  );

  /// The box around the turned shape.
  Rect get turnedRect => _turned(0);

  /// The box around everything it draws. The sides of a petal can bulge out of
  /// its own box.
  Rect get drawnRect => _turned(form == GlassForm.petal ? _flank : 0);

  Rect _turned(double wider) {
    final halfSize = Size(this.halfSize.width + wider, this.halfSize.height);
    if (turn == 0) {
      return Rect.fromCenter(
        center: center,
        width: halfSize.width * 2,
        height: halfSize.height * 2,
      );
    }
    final c = math.cos(turn).abs();
    final s = math.sin(turn).abs();
    return Rect.fromCenter(
      center: center,
      width: 2 * (halfSize.width * c + halfSize.height * s),
      height: 2 * (halfSize.width * s + halfSize.height * c),
    );
  }

  /// The outline for engines that draw without the shader.
  Path get path {
    final path = Path();
    if (form == GlassForm.box) {
      path.addRRect(rrect);
    } else {
      _addPetal(path);
    }
    if (turn == 0) return path;
    final c = math.cos(turn);
    final s = math.sin(turn);
    return path.transform(
      Float64List.fromList([
        c, s, 0, 0, //
        -s, c, 0, 0,
        0, 0, 1, 0,
        center.dx - c * center.dx + s * center.dy,
        center.dy - s * center.dx - c * center.dy,
        0,
        1,
      ]),
    );
  }

  /// How high the round top of a petal is. Its circle has to hold the tip, or
  /// the shape tears.
  static double petalTop(Size halfSize, double corner, double bulge) {
    final room = halfSize.height - corner;
    final across = halfSize.width - corner;
    final most =
        0.9 * (room - math.sqrt(math.max(0, room * room - across * across)));
    return math.min(
      math.max(bulge * halfSize.width * 0.5, 0.01 * halfSize.width),
      most,
    );
  }

  /// How far the sides of a petal go past its box.
  double get _flank {
    if (isEmpty) return 0;
    final w = halfSize.width;
    final h = halfSize.height;
    final r = math.min(radii.topLeft, 0.55 * math.min(w, h));
    final corner = Offset(w - r, petalTop(halfSize, r, bulge) + r - h);
    final (middle, radius) = _side(corner, Offset(0, h - r));
    if (corner.dy >= middle.dy) return 0;
    return math.max(0, middle.dx + radius + r - w);
  }

  /// The middle and the radius of the arc from [corner] to [tip].
  (Offset, double) _side(Offset corner, Offset tip) {
    final side = tip - corner;
    final reach = side.distance / 2;
    final sag = math.max(bulge * reach * 0.35, 0.01 * reach);
    final radius = 0.5 * (reach * reach / sag + sag);
    final middle =
        (tip + corner) / 2 +
        Offset(-side.dy, side.dx) / (2 * reach) * (radius - sag);
    return (middle, radius);
  }

  /// The same outline as `sdPetal` in the shader.
  void _addPetal(Path path) {
    final w = halfSize.width;
    final h = halfSize.height;
    final r = math.min(radii.topLeft, 0.55 * math.min(w, h));
    final sagTop = petalTop(halfSize, r, bulge);
    final corner = Offset(w - r, sagTop + r - h);
    final tip = Offset(0, h - r);
    final r1 = 0.5 * (corner.dx * corner.dx / sagTop + sagTop);
    final (c2, r2) = _side(corner, tip);
    final c1 = Offset(0, corner.dy - sagTop + r1);
    // Each corner of the core pushed out from a disc's center by the radius.
    Offset out(Offset point, Offset from) =>
        center + point + (point - from) / (point - from).distance * r;
    Offset flip(Offset point) => Offset(-point.dx, point.dy);
    final round = Radius.circular(r);
    final top = Radius.circular(r1 + r);
    final flank = Radius.circular(r2 + r);
    final start = out(flip(corner), c1);
    path
      ..moveTo(start.dx, start.dy)
      ..arcToPoint(out(corner, c1), radius: top)
      ..arcToPoint(out(corner, c2), radius: round)
      ..arcToPoint(out(tip, c2), radius: flank)
      ..arcToPoint(out(tip, flip(c2)), radius: round)
      ..arcToPoint(out(flip(corner), flip(c2)), radius: flank)
      ..arcToPoint(start, radius: round)
      ..close();
  }

  /// The outline of a [GlassForm.box], before any [turn].
  RRect get rrect {
    final limit = math.min(halfSize.width, halfSize.height);
    Radius r(double value) => Radius.circular(value.clamp(0.0, limit));
    return RRect.fromRectAndCorners(
      rect,
      topLeft: r(radii.topLeft),
      topRight: r(radii.topRight),
      bottomRight: r(radii.bottomRight),
      bottomLeft: r(radii.bottomLeft),
    );
  }
}

/// The area a set of shapes can draw into, in the shapes' own space.
///
/// One smooth union pushes the edge out by at most a quarter of its merge
/// radius, and there is one union for each shape after the first. [shadow] is
/// how far a shadow reaches past that.
Rect glassPaintBounds(List<GlassShapeData> shapes, {double shadow = 0}) {
  assert(shapes.isNotEmpty);
  var bounds = shapes.first.drawnRect;
  var merge = shapes.first.mergeRadius;
  for (final shape in shapes.skip(1)) {
    bounds = bounds.expandToInclude(shape.drawnRect);
    merge = math.max(merge, shape.mergeRadius);
  }
  final unions = shapes.length - 1;
  final bulge = math.min(merge, merge / 4 * unions);
  // One more pixel for the soft edge.
  return bounds.inflate(bulge + shadow + 1);
}

/// [shapes] with about the same merge radius where they lie on each other.
///
/// The shader joins a shape to what is there with the radius of whichever of the
/// others is nearest. Between two that reach differently far, that jumps, and a
/// third one on top of both gets a tear in its outline. Shapes that are apart keep
/// what they have, so one can reach out while the rest stay crisp.
List<GlassShapeData> evenMergeRadii(List<GlassShapeData> shapes) {
  if (shapes.length < 3) return shapes;
  final first = shapes.first.mergeRadius;
  if (shapes.every((shape) => shape.mergeRadius == first)) return shapes;
  var reach = [for (final shape in shapes) shape.mergeRadius];
  // Twice, so that it also gets from one to the next but one.
  for (var pass = 0; pass < 2; pass++) {
    final before = reach;
    reach = [
      for (var i = 0; i < shapes.length; i++)
        [
          for (var j = 0; j < shapes.length; j++)
            before[i] +
                math.max(0, before[j] - before[i]) *
                    (i == j ? 0 : _closeness(shapes[i], shapes[j])),
        ].reduce(math.max),
    ];
  }
  return [
    for (final (i, shape) in shapes.indexed) shape._with(mergeRadius: reach[i]),
  ];
}

/// 0 for shapes with a gap between them, and 1 once they overlap by a fifth.
double _closeness(GlassShapeData a, GlassShapeData b) {
  final one = a.turnedRect;
  final other = b.turnedRect;
  double along(double from, double to, double size) =>
      size <= 0 ? 1 : (to - from) / size;
  final overlap = math.min(
    along(
      math.max(one.left, other.left),
      math.min(one.right, other.right),
      math.min(one.width, other.width),
    ),
    along(
      math.max(one.top, other.top),
      math.min(one.bottom, other.bottom),
      math.min(one.height, other.height),
    ),
  );
  final t = ((overlap + 0.14) / 0.34).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}
