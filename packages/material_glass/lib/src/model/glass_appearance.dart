// Ported from GlassAppearance.kt. See tool/upstream/UPSTREAM.md.
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';

/// The pixel ratio at which [GlassAppearance.strength] and
/// [GlassAppearance.aberration] mean the same as in the original.
///
/// The original passes both to its shader as raw pixels, so its glass bends
/// less, relative to its size, on denser screens. Here they scale with the
/// pixel ratio. At this ratio the two look the same. It is a starting guess:
/// phase 0 settles it by comparing both apps on one phone.
const double kReferencePixelRatio = 3.0;

/// How the glass looks. Lengths are logical pixels unless noted.
@immutable
class GlassAppearance {
  /// Creates a look. The defaults are the original's.
  const GlassAppearance({
    this.bevelWidth = 20,
    this.extrusion = 6,
    this.strength = 100,
    this.aberration = 32,
    this.blurRadius = 2,
  });

  /// How far in from the edge the surface curves.
  final double bevelWidth;

  /// How tall the surface is.
  final double extrusion;

  /// How hard the bevel bends what is behind it, in physical pixels at
  /// [kReferencePixelRatio].
  final double strength;

  /// How far the color channels split, in physical pixels at
  /// [kReferencePixelRatio].
  final double aberration;

  /// How much the backdrop is blurred first. 0 is sharp.
  final double blurRadius;

  /// Returns this look with the given values replaced.
  GlassAppearance copyWith({
    double? bevelWidth,
    double? extrusion,
    double? strength,
    double? aberration,
    double? blurRadius,
  }) {
    return GlassAppearance(
      bevelWidth: bevelWidth ?? this.bevelWidth,
      extrusion: extrusion ?? this.extrusion,
      strength: strength ?? this.strength,
      aberration: aberration ?? this.aberration,
      blurRadius: blurRadius ?? this.blurRadius,
    );
  }

  /// Glass heights with the bevel and extrusion the original tuned for them.
  static const List<(double, double, double)> _anchors = [
    (32, 6, 2.5),
    (40, 8, 3),
    (56, 12, 4),
    (96, 20, 6),
  ];

  /// This appearance with the bevel and extrusion for glass [height] tall.
  ///
  /// For pieces that merge, pass the smallest piece's height.
  GlassAppearance sizedFor(double height) {
    if (height <= _anchors.first.$1) {
      return copyWith(
        bevelWidth: _anchors.first.$2,
        extrusion: _anchors.first.$3,
      );
    }
    var lo = _anchors[_anchors.length - 2];
    var hi = _anchors.last;
    for (var i = 1; i < _anchors.length; i++) {
      if (height <= _anchors[i].$1) {
        lo = _anchors[i - 1];
        hi = _anchors[i];
        break;
      }
    }
    final t = (height - lo.$1) / (hi.$1 - lo.$1);
    return copyWith(
      bevelWidth: lerpDouble(lo.$2, hi.$2, t),
      extrusion: lerpDouble(lo.$3, hi.$3, t),
    );
  }

  /// How far outside a shape the shader can read, in physical pixels.
  double sampleReachPx(double devicePixelRatio) {
    final scale = devicePixelRatio / kReferencePixelRatio;
    return (strength + aberration) * scale + blurRadius * devicePixelRatio;
  }

  @override
  bool operator ==(Object other) =>
      other is GlassAppearance &&
      other.bevelWidth == bevelWidth &&
      other.extrusion == extrusion &&
      other.strength == strength &&
      other.aberration == aberration &&
      other.blurRadius == blurRadius;

  @override
  int get hashCode =>
      Object.hash(bevelWidth, extrusion, strength, aberration, blurRadius);
}
