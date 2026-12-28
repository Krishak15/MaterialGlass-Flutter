// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The colors that glass takes from what is behind it.
@immutable
class GlassAmbience {
  const GlassAmbience({
    required this.light,
    required this.soft,
    required this.picked,
    required this.accent,
    required this.onAccent,
  });

  /// Before anything has been measured.
  static const GlassAmbience unknown = GlassAmbience(
    light: true,
    soft: Color(0xFFE6E6E6),
    picked: Color(0xFFCCCCCC),
    accent: Color(0xFF444444),
    onAccent: Color(0xFFFFFFFF),
  );

  /// Picks them for [colors], those behind the glass.
  ///
  /// [was] is what it had, or null the first time. Over middling grays it stays
  /// as light or dark as it was. [light] decides that instead, if given.
  factory GlassAmbience.of(
    List<Color> colors, {
    GlassAmbience? was,
    bool? light,
  }) {
    // Colorful parts count for more, or sky and sand would add up to gray.
    var red = 0.0;
    var green = 0.0;
    var blue = 0.0;
    var weights = 0.0;
    var luminance = 0.0;
    for (final color in colors) {
      final weight = 0.08 + _chroma(color.r, color.g, color.b);
      red += color.r * weight;
      green += color.g * weight;
      blue += color.b * weight;
      weights += weight;
      luminance += color.computeLuminance();
    }
    red /= weights;
    green /= weights;
    blue /= weights;
    luminance /= colors.length;
    final isLight =
        light ??
        switch (was?.light) {
          null => luminance > 0.24,
          true => luminance > 0.19,
          false => luminance > 0.29,
        };
    final chroma = _chroma(red, green, blue);
    final hue = HSLColor.fromColor(
      Color.from(alpha: 1, red: red, green: green, blue: blue),
    ).hue;
    Color shade(double most, double lightness) => HSLColor.fromAHSL(
      1,
      hue,
      math.min(most, chroma * 2.6),
      lightness,
    ).toColor();
    return isLight
        ? GlassAmbience(
            light: true,
            soft: shade(0.7, 0.86),
            picked: shade(0.6, 0.74),
            accent: shade(0.6, 0.3),
            onAccent: const Color(0xFFFFFFFF),
          )
        : GlassAmbience(
            light: false,
            soft: shade(0.55, 0.2),
            picked: shade(0.5, 0.34),
            accent: shade(0.75, 0.82),
            onAccent: shade(0.6, 0.1),
          );
  }

  /// Between two of them, while one fades into the other.
  static GlassAmbience lerp(GlassAmbience from, GlassAmbience to, double t) {
    if (t >= 1) return to;
    return GlassAmbience(
      light: to.light,
      soft: Color.lerp(from.soft, to.soft, t)!,
      picked: Color.lerp(from.picked, to.picked, t)!,
      accent: Color.lerp(from.accent, to.accent, t)!,
      onAccent: Color.lerp(from.onAccent, to.onAccent, t)!,
    );
  }

  final bool light;

  /// Tints plain glass.
  final Color soft;

  /// Tints a piece that is selected, on or playing.
  final Color picked;

  /// Marks and pieces that would have an accent color.
  final Color accent;

  /// What is on [accent].
  final Color onAccent;

  /// Whether [other] looks different enough to change over.
  bool differsFrom(GlassAmbience other) =>
      light != other.light ||
      _far(soft, other.soft) ||
      _far(accent, other.accent);

  static bool _far(Color a, Color b) =>
      (a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs() > 0.06;

  static double _chroma(double r, double g, double b) =>
      math.max(r, math.max(g, b)) - math.min(r, math.min(g, b));
}
