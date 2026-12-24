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

  /// Returns these corners with every radius multiplied by [scale].
  GlassCornerRadii operator *(double scale) => GlassCornerRadii(
        topLeft: topLeft * scale,
        topRight: topRight * scale,
        bottomRight: bottomRight * scale,
        bottomLeft: bottomLeft * scale,
      );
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
  });

  /// The corner radii. Any past half the shorter side make a pill.
  final GlassCorners corners;

  /// Mixed into the bent backdrop. Its alpha is the strength.
  final Color tint;

  /// Scales the shape about its center, without touching layout.
  final double scale;

  /// How far this shape reaches to melt into its neighbors.
  final double mergeRadius;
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

  /// Whether there is nothing to draw.
  bool get isEmpty => halfSize.width <= 0 || halfSize.height <= 0;

  /// The shape's box.
  Rect get rect => Rect.fromCenter(
        center: center,
        width: halfSize.width * 2,
        height: halfSize.height * 2,
      );

  /// The outline for engines that draw without the shader.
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
/// radius, and there is one union for each shape after the first.
Rect glassPaintBounds(List<GlassShapeData> shapes) {
  assert(shapes.isNotEmpty);
  var bounds = shapes.first.rect;
  var merge = shapes.first.mergeRadius;
  for (final shape in shapes.skip(1)) {
    bounds = bounds.expandToInclude(shape.rect);
    merge = math.max(merge, shape.mergeRadius);
  }
  final unions = shapes.length - 1;
  final bulge = math.min(merge, merge / 4 * unions);
  // One more pixel for the soft edge.
  return bounds.inflate(bulge + 1);
}
