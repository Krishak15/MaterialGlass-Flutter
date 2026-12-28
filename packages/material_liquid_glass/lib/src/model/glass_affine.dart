// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show MatrixUtils;
import 'package:flutter/widgets.dart' show Matrix4;

/// The flat part of a transform: where a parent puts, scales and turns glass.
///
/// A point goes to `(a * x + c * y + dx, b * x + d * y + dy)`.
@immutable
class GlassAffine {
  const GlassAffine(this.a, this.b, this.c, this.d, this.dx, this.dy);

  const GlassAffine.shift(double dx, double dy) : this(1, 0, 0, 1, dx, dy);

  /// Leaves out depth and perspective, which glass doesn't follow.
  factory GlassAffine.of(Matrix4 matrix) {
    final m = matrix.storage;
    return GlassAffine(m[0], m[1], m[4], m[5], m[12], m[13]);
  }

  final double a, b, c, d, dx, dy;

  @override
  bool operator ==(Object other) =>
      other is GlassAffine &&
      other.a == a &&
      other.b == b &&
      other.c == c &&
      other.d == d &&
      other.dx == dx &&
      other.dy == dy;

  @override
  int get hashCode => Object.hash(a, b, c, d, dx, dy);

  double get _area => a * d - b * c;

  /// Whether it squeezes everything flat, so that nothing can be seen.
  bool get isFlat => !_area.isFinite || _area.abs() < 1e-9;

  /// How much larger it makes things, on average.
  double get scale => math.sqrt(_area.abs());

  /// The same with lengths [ratio] times as long on both sides, such as in
  /// physical pixels.
  GlassAffine inPixels(double ratio) =>
      GlassAffine(a, b, c, d, dx * ratio, dy * ratio);

  /// This, and then [next].
  GlassAffine then(GlassAffine next) => GlassAffine(
    next.a * a + next.c * b,
    next.b * a + next.d * b,
    next.a * c + next.c * d,
    next.b * c + next.d * d,
    next.a * dx + next.c * dy + next.dx,
    next.b * dx + next.d * dy + next.dy,
  );

  GlassAffine get inverse {
    final k = 1 / _area;
    return GlassAffine(
      d * k,
      -b * k,
      -c * k,
      a * k,
      (c * dy - d * dx) * k,
      (b * dx - a * dy) * k,
    );
  }

  Matrix4 get matrix => Matrix4(
    a,
    b,
    0,
    0, //
    c,
    d,
    0,
    0, //
    0,
    0,
    1,
    0, //
    dx,
    dy,
    0,
    1,
  );

  /// The box around [rect] after this.
  Rect box(Rect rect) => MatrixUtils.transformRect(matrix, rect);
}
