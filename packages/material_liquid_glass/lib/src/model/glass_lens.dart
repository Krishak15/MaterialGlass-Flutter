import 'package:flutter/foundation.dart';

/// The look of the lens that lies on a glass bar, as that of a
/// `GlassNavigationBar`.
///
/// The lens is clear in the middle. Near its edge it bends the bar and what is on
/// the bar apart from each other: the bar passes around the rim, and the icons and
/// names curl inward. The colors split along the rim.
///
/// Each value is how strong a part of it is. 1 is the look of the original, and 0
/// leaves that part out.
@immutable
class GlassLensAppearance {
  /// Creates a look. The defaults are those of unzoid's liquid-glass.
  const GlassLensAppearance({
    this.refraction = 1,
    this.dispersion = 1,
    this.outline = 1,
    this.shadow = 1,
  }) : assert(refraction >= 0 && dispersion >= 0),
       assert(outline >= 0 && shadow >= 0);

  /// How far the edge bends what is behind it.
  final double refraction;

  /// How far the colors split along the edge.
  final double dispersion;

  /// How dark the thin line around the lens is.
  final double outline;

  /// How dark the shadow just past the edge is.
  final double shadow;

  /// This look with some of its values changed.
  GlassLensAppearance copyWith({
    double? refraction,
    double? dispersion,
    double? outline,
    double? shadow,
  }) => GlassLensAppearance(
    refraction: refraction ?? this.refraction,
    dispersion: dispersion ?? this.dispersion,
    outline: outline ?? this.outline,
    shadow: shadow ?? this.shadow,
  );

  @override
  bool operator ==(Object other) =>
      other is GlassLensAppearance &&
      other.refraction == refraction &&
      other.dispersion == dispersion &&
      other.outline == outline &&
      other.shadow == shadow;

  @override
  int get hashCode => Object.hash(refraction, dispersion, outline, shadow);
}

/// The lens as it is in one frame. Not part of the public API.
@immutable
class GlassLensOptics {
  /// Creates the state of a lens.
  const GlassLensOptics({
    required this.appearance,
    required this.lift,
    required this.expansion,
    required this.magnification,
  });

  /// The look at full strength.
  final GlassLensAppearance appearance;

  /// How far it has risen, from 0 to 1.
  final double lift;

  /// How far it has grown, about from 0 to 1.
  final double expansion;

  /// How much larger things look in it now.
  final double magnification;

  @override
  bool operator ==(Object other) =>
      other is GlassLensOptics &&
      other.appearance == appearance &&
      other.lift == lift &&
      other.expansion == expansion &&
      other.magnification == magnification;

  @override
  int get hashCode => Object.hash(appearance, lift, expansion, magnification);
}
