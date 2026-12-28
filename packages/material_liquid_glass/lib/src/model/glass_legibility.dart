// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'dart:math' as math;
import 'dart:ui';

import 'glass_appearance.dart';
import 'glass_style.dart';

/// Whether content on a piece of glass should be dark, and how much the glass
/// has to help.
class GlassReading {
  const GlassReading({required this.dark, required this.veil});

  final bool dark;
  final double veil;
}

/// Reads [behind], the colors behind each piece of glass with the piece's tint,
/// the way the glass shows them. Null if nothing is behind it.
///
/// [was] is whether its content is dark now, or null the first time. It changes
/// only if the other one is clearly better, so it doesn't flicker over grays.
GlassReading? readGlass({
  required List<(List<Color>, Color)> behind,
  required GlassStyle style,
  required GlassAppearance appearance,
  required bool? was,
}) {
  final seen = [
    for (final (colors, tint) in behind)
      for (final color in colors) _through(color, appearance, tint),
  ];
  if (seen.isEmpty) return null;
  final lights = [for (final color in seen) color.computeLuminance()]..sort();
  // Not the extremes: a few pixels don't make text hard to read.
  final low = lights[(lights.length * 0.1).floor()];
  final high =
      lights[math.min(lights.length - 1, (lights.length * 0.9).floor())];
  final white = style.lightContent.computeLuminance();
  final black = style.darkContent.computeLuminance();
  // The contrast over all of it. By the worst spot alone, a bright corner would
  // turn the content dark on a panel that is mostly dark.
  final most = math.exp(
    lights.fold(0.0, (sum, light) => sum + math.log(light + 0.05)) /
        lights.length,
  );
  final light = (white + 0.05) / most;
  final dark = most / (black + 0.05);
  final bool isDark = switch (style.content) {
    GlassContentMode.light => false,
    GlassContentMode.dark => true,
    _ => switch (was) {
      null => dark > light,
      true => light < dark * 1.25,
      false => dark > light * 1.25,
    },
  };
  return GlassReading(
    dark: isDark,
    veil: math.min(
      style.veil,
      isDark
          // The glass has to be at least this light under dark content.
          ? _veilToLighten(
              _encoded(low),
              _encoded(style.minimumContrast * (black + 0.05) - 0.05),
            )
          : _veilToDarken(
              _encoded(high),
              _encoded((white + 0.05) / style.minimumContrast - 0.05),
            ),
    ),
  );
}

double _veilToDarken(double from, double most) =>
    from <= most ? 0 : 1 - most / from;

double _veilToLighten(double from, double least) =>
    from >= least ? 0 : math.min(1, (least - from) / (1 - from));

/// The sRGB value of a gray with [luminance].
double _encoded(double luminance) {
  final l = luminance.clamp(0.0, 1.0);
  return l <= 0.0031308
      ? l * 12.92
      : 1.055 * math.pow(l, 1 / 2.4).toDouble() - 0.055;
}

/// What the shader does to a color where the glass is flat.
Color _through(Color color, GlassAppearance look, Color tint) {
  final gray = 0.2126 * color.r + 0.7152 * color.g + 0.0722 * color.b;
  double graded(double channel, double tinted) {
    final vivid = gray + (channel - gray) * look.saturation;
    final value = ((vivid - 0.5) * look.contrast + 0.5 + look.brightness).clamp(
      0.0,
      1.0,
    );
    return value + (tinted - value) * tint.a;
  }

  return Color.from(
    alpha: 1,
    red: graded(color.r, tint.r),
    green: graded(color.g, tint.g),
    blue: graded(color.b, tint.b),
  );
}
