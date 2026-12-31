// Ported from GlassAppearance.kt. See tool/upstream/UPSTREAM.md.
import 'dart:math' as math;
import 'dart:ui' show Color, Offset, lerpDouble;

import 'package:flutter/foundation.dart';

import 'glass_shape.dart';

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
    this.refractiveIndex = 1.5,
    this.lightAngle = math.pi / 4,
    this.rimStrength = 1,
    this.rimSharpness = 4,
    this.rimFloor = 0.15,
    this.rimFalloff = 1,
    this.saturation = 1,
    this.contrast = 1,
    this.brightness = 0,
    this.glowWidth = 14,
    this.shadowColor = const Color(0x00000000),
    this.shadowBlur = 16,
    this.shadowOffset = const Offset(0, 4),
  });

  /// How far in from the edge the surface curves.
  final double bevelWidth;

  /// How tall the surface is.
  final double extrusion;

  /// How hard the bevel bends what is behind it, in physical pixels at
  /// [kReferencePixelRatio].
  final double strength;

  /// How far the color channels split, in physical pixels at
  /// [kReferencePixelRatio]. This is the color fringe.
  final double aberration;

  /// How much the backdrop is blurred first. 0 is sharp.
  final double blurRadius;

  /// How dense the glass is. 1 is air, which bends nothing, water is about 1.33
  /// and glass 1.5. Below 1, down to 0.4, it bends the other way, as a bubble
  /// does: what is around the shape shows squeezed together along its edge.
  final double refractiveIndex;

  /// Where the light comes from, in radians, clockwise from the right. It also
  /// shows on the opposite edge.
  final double lightAngle;

  /// How bright the light on the edge is. 0 is none.
  final double rimStrength;

  /// How tightly the light keeps to [lightAngle]. Higher is narrower.
  final double rimSharpness;

  /// How much of the light goes all the way around, from 0 to 1.
  final double rimFloor;

  /// How fast the light fades from the edge inward. Higher is a thinner line.
  final double rimFalloff;

  /// How strong the colors behind the glass are. 0 is gray, 1 leaves them, and
  /// more makes them vivid.
  final double saturation;

  /// How far apart light and dark are behind the glass. 1 leaves them.
  final double contrast;

  /// Added to what is behind the glass, from -1 to 1. Below 0 dims it, so white
  /// text is easier to read.
  final double brightness;

  /// How far in the glow of a [GlassShapeSpec.glow] reaches.
  final double glowWidth;

  /// The color of the shadow around the glass. Clear means there is none.
  final Color shadowColor;

  /// How soft the shadow is.
  final double shadowBlur;

  /// Where the shadow falls.
  final Offset shadowOffset;

  /// Returns this look with the given values replaced.
  GlassAppearance copyWith({
    double? bevelWidth,
    double? extrusion,
    double? strength,
    double? aberration,
    double? blurRadius,
    double? refractiveIndex,
    double? lightAngle,
    double? rimStrength,
    double? rimSharpness,
    double? rimFloor,
    double? rimFalloff,
    double? saturation,
    double? contrast,
    double? brightness,
    double? glowWidth,
    Color? shadowColor,
    double? shadowBlur,
    Offset? shadowOffset,
  }) {
    return GlassAppearance(
      bevelWidth: bevelWidth ?? this.bevelWidth,
      extrusion: extrusion ?? this.extrusion,
      strength: strength ?? this.strength,
      aberration: aberration ?? this.aberration,
      blurRadius: blurRadius ?? this.blurRadius,
      refractiveIndex: refractiveIndex ?? this.refractiveIndex,
      lightAngle: lightAngle ?? this.lightAngle,
      rimStrength: rimStrength ?? this.rimStrength,
      rimSharpness: rimSharpness ?? this.rimSharpness,
      rimFloor: rimFloor ?? this.rimFloor,
      rimFalloff: rimFalloff ?? this.rimFalloff,
      saturation: saturation ?? this.saturation,
      contrast: contrast ?? this.contrast,
      brightness: brightness ?? this.brightness,
      glowWidth: glowWidth ?? this.glowWidth,
      shadowColor: shadowColor ?? this.shadowColor,
      shadowBlur: shadowBlur ?? this.shadowBlur,
      shadowOffset: shadowOffset ?? this.shadowOffset,
    );
  }

  /// This look with only [share] of it there. At 0 it changes nothing.
  @internal
  GlassAppearance faded(double share) => share >= 1
      ? this
      : lerp(
          copyWith(
            strength: 0,
            aberration: 0,
            blurRadius: 0,
            rimStrength: 0,
            saturation: 1,
            contrast: 1,
            brightness: 0,
            shadowColor: shadowColor.withValues(alpha: 0),
          ),
          this,
          share,
        );

  /// The look on the way from [a] to [b].
  static GlassAppearance lerp(GlassAppearance a, GlassAppearance b, double t) {
    if (identical(a, b)) return a;
    double mix(double from, double to) => from + (to - from) * t;
    return GlassAppearance(
      bevelWidth: mix(a.bevelWidth, b.bevelWidth),
      extrusion: mix(a.extrusion, b.extrusion),
      strength: mix(a.strength, b.strength),
      aberration: mix(a.aberration, b.aberration),
      blurRadius: mix(a.blurRadius, b.blurRadius),
      refractiveIndex: mix(a.refractiveIndex, b.refractiveIndex),
      lightAngle: mix(a.lightAngle, b.lightAngle),
      rimStrength: mix(a.rimStrength, b.rimStrength),
      rimSharpness: mix(a.rimSharpness, b.rimSharpness),
      rimFloor: mix(a.rimFloor, b.rimFloor),
      rimFalloff: mix(a.rimFalloff, b.rimFalloff),
      saturation: mix(a.saturation, b.saturation),
      contrast: mix(a.contrast, b.contrast),
      brightness: mix(a.brightness, b.brightness),
      glowWidth: mix(a.glowWidth, b.glowWidth),
      shadowColor: Color.lerp(a.shadowColor, b.shadowColor, t)!,
      shadowBlur: mix(a.shadowBlur, b.shadowBlur),
      shadowOffset: Offset.lerp(a.shadowOffset, b.shadowOffset, t)!,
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

  /// How far the shadow reaches past the glass, or 0 without one.
  double get shadowReach => shadowColor.a <= 0
      ? 0
      : shadowBlur + math.max(shadowOffset.dx.abs(), shadowOffset.dy.abs());

  /// How far outside a shape the shader can read, in physical pixels.
  double sampleReachPx(double devicePixelRatio) {
    final scale = devicePixelRatio / kReferencePixelRatio;
    // The bend is as strong as `strength` says at 1.5.
    final bend = math.max(
      1,
      (3 * (1 - 1 / math.max(0.4, refractiveIndex))).abs(),
    );
    return (strength + aberration) * bend * scale +
        blurRadius * devicePixelRatio;
  }

  @override
  bool operator ==(Object other) =>
      other is GlassAppearance &&
      other.bevelWidth == bevelWidth &&
      other.extrusion == extrusion &&
      other.strength == strength &&
      other.aberration == aberration &&
      other.blurRadius == blurRadius &&
      other.refractiveIndex == refractiveIndex &&
      other.lightAngle == lightAngle &&
      other.rimStrength == rimStrength &&
      other.rimSharpness == rimSharpness &&
      other.rimFloor == rimFloor &&
      other.rimFalloff == rimFalloff &&
      other.saturation == saturation &&
      other.contrast == contrast &&
      other.brightness == brightness &&
      other.glowWidth == glowWidth &&
      other.shadowColor == shadowColor &&
      other.shadowBlur == shadowBlur &&
      other.shadowOffset == shadowOffset;

  @override
  int get hashCode => Object.hash(
    bevelWidth,
    extrusion,
    strength,
    aberration,
    blurRadius,
    refractiveIndex,
    lightAngle,
    rimStrength,
    rimSharpness,
    rimFloor,
    rimFalloff,
    saturation,
    contrast,
    brightness,
    glowWidth,
    shadowColor,
    shadowBlur,
    shadowOffset,
  );
}
