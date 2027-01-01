import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';

/// The colors of one accent family.
@immutable
class RoleColors {
  const RoleColors({
    required this.accent,
    required this.onAccent,
    required this.container,
    required this.onContainer,
  });

  final Color accent;
  final Color onAccent;
  final Color container;
  final Color onContainer;
}

enum ColorRole {
  primary('Primary'),
  secondary('Secondary'),
  tertiary('Tertiary');

  const ColorRole(this.label);
  final String label;
}

/// A color scheme in the manner of Material 3, made from one hue.
///
/// It stands in for the Material adapter until that is built, so the sandbox
/// needs no version of the Material library.
@immutable
class SandboxPalette {
  factory SandboxPalette({required double hue, required bool dark}) {
    RoleColors role(double hue, double chroma) => RoleColors(
      accent: _tone(dark ? 80 : 40, chroma, hue),
      onAccent: _tone(dark ? 20 : 100, chroma, hue),
      container: _tone(dark ? 30 : 90, chroma, hue),
      onContainer: _tone(dark ? 90 : 10, chroma, hue),
    );
    return SandboxPalette._(
      dark: dark,
      roles: {
        ColorRole.primary: role(hue, 0.13),
        ColorRole.secondary: role(hue, 0.05),
        ColorRole.tertiary: role((hue + 60) % 360, 0.09),
      },
      surface: _tone(dark ? 6 : 98, 0.008, hue),
      surfaceHigh: _tone(dark ? 17 : 92, 0.012, hue),
      surfaceLow: _tone(dark ? 10 : 96, 0.01, hue),
      onSurface: _tone(dark ? 90 : 10, 0.01, hue),
      onSurfaceVariant: _tone(dark ? 80 : 30, 0.02, hue),
      outline: _tone(dark ? 30 : 80, 0.02, hue),
    );
  }

  const SandboxPalette._({
    required this.dark,
    required this._roles,
    required this.surface,
    required this.surfaceHigh,
    required this.surfaceLow,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.outline,
  });

  final bool dark;
  final Map<ColorRole, RoleColors> _roles;
  final Color surface;
  final Color surfaceHigh;
  final Color surfaceLow;
  final Color onSurface;
  final Color onSurfaceVariant;
  final Color outline;

  RoleColors role(ColorRole role) => _roles[role]!;
  RoleColors get primary => role(ColorRole.primary);

  /// The color with this tone (0 black, 100 white) and hue, with its chroma
  /// cut down until the screen can show it. The math is OKLCH.
  static Color _tone(double tone, double chroma, double hue) {
    if (tone >= 100) return const Color(0xFFFFFFFF);
    final lightness = (tone + 16) / 116;
    final angle = hue * math.pi / 180;
    var c = chroma;
    while (true) {
      final rgb = _linear(lightness, c * math.cos(angle), c * math.sin(angle));
      final fits = rgb.every((value) => value >= -0.0005 && value <= 1.0005);
      if (fits || c <= 0) {
        return Color.from(
          alpha: 1,
          red: _encode(rgb[0]),
          green: _encode(rgb[1]),
          blue: _encode(rgb[2]),
        );
      }
      c = math.max(0.0, c - 0.002);
    }
  }

  static List<double> _linear(double lightness, double a, double b) {
    double cube(double value) => value * value * value;
    final l = cube(lightness + 0.3963377774 * a + 0.2158037573 * b);
    final m = cube(lightness - 0.1055613458 * a - 0.0638541728 * b);
    final s = cube(lightness - 0.0894841775 * a - 1.2914855480 * b);
    return [
      4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
      -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
      -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s,
    ];
  }

  static double _encode(double value) {
    final v = math.min(1.0, math.max(0.0, value));
    return v <= 0.0031308
        ? 12.92 * v
        : 1.055 * math.pow(v, 1 / 2.4).toDouble() - 0.055;
  }
}

/// What the glass is made of.
enum GlassMaterial {
  tinted('Material tint', GlassStyle.tinted()),
  clear('Clear', GlassStyle.clear()),
  frosted('Frosted', GlassStyle.frosted()),
  ambient('From the backdrop', GlassStyle.ambient());

  const GlassMaterial(this.label, this.style);
  final String label;
  final GlassStyle style;
}

/// Calm pictures from light to dark.
enum SandboxPhoto {
  clouds('Clouds'),
  dunes('Dunes'),
  beach('Beach'),
  peaks('Peaks'),
  lake('Lake'),
  waves('Waves'),
  night('Night'),
  ridge('Ridge'),
  stars('Stars');

  const SandboxPhoto(this.label);
  final String label;

  String get asset => 'assets/photos/$name.webp';
  String get small => 'assets/photos/small/$name.webp';
}

/// What every sandbox page shares.
class SandboxSettings extends ChangeNotifier {
  SandboxSettings._();

  static final SandboxSettings instance = SandboxSettings._();

  /// Hues, in degrees. The first is that of Material 3's own purple, 0xFF6750A4.
  static const List<double> seeds = [294, 142, 255, 20, 75, 200];
  static const List<String> seedNames = [
    'Purple', 'Green', 'Blue', 'Red', 'Orange', 'Teal', //
  ];

  int get seed => _seed;
  int _seed = 0;
  set seed(int value) {
    _seed = value % seeds.length;
    notifyListeners();
  }

  bool get dark => _dark;
  bool _dark = false;
  set dark(bool value) {
    _dark = value;
    notifyListeners();
  }

  /// Null until one is chosen. Until then each page shows the one it is best in.
  GlassMaterial? get material => _material;
  GlassMaterial? _material;
  set material(GlassMaterial? value) {
    _material = value;
    notifyListeners();
  }

  /// Whether clear and frosted glass take the color of what is chosen from the
  /// backdrop, and not from the theme.
  bool get backdropAccent => _backdropAccent;
  bool _backdropAccent = true;
  set backdropAccent(bool value) {
    _backdropAccent = value;
    notifyListeners();
  }

  /// Null until one is chosen. Until then each page shows the one it is best on.
  SandboxPhoto? get photo => _photo;
  SandboxPhoto? _photo;
  set photo(SandboxPhoto? value) {
    _photo = value;
    notifyListeners();
  }

  /// How fast the glass moves on every page. Null is as each component likes it.
  double? get speed => _speed;
  double? _speed;
  set speed(double? value) {
    _speed = value;
    notifyListeners();
  }

  SandboxPalette get palette => SandboxPalette(hue: seeds[_seed], dark: _dark);
}

/// Hands the palette to everything on a page.
class SandboxTheme extends InheritedWidget {
  const SandboxTheme({super.key, required this.palette, required super.child});

  final SandboxPalette palette;

  static SandboxPalette of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SandboxTheme>()!.palette;

  @override
  bool updateShouldNotify(SandboxTheme oldWidget) =>
      !identical(palette, oldWidget.palette);
}
