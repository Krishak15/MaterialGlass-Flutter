import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'glass_appearance.dart';

/// Where the color of text and icons on the glass comes from.
enum GlassContentMode {
  /// The colors given to the component. For tinted glass, where the tint decides
  /// what can be read.
  themed,

  /// Light or dark, whichever is easier to read over what is behind the glass
  /// right now. It fades over when that changes.
  adaptive,

  /// Always [GlassStyle.lightContent].
  light,

  /// Always [GlassStyle.darkContent].
  dark,
}

/// What the glass is made of: tinted with the colors of a Material theme, or
/// clear.
///
/// Give it to a `GlassScope` for a whole screen, or to a `GlassTheme` for part
/// of one. Every component works with every style.
///
/// ```dart
/// GlassScope(
///   style: const GlassStyle.clear(),
///   backdrop: photo,
///   child: controls,
/// )
/// ```
@immutable
class GlassStyle {
  /// Creates a style from scratch. Start from [GlassStyle.tinted],
  /// [GlassStyle.clear] or [GlassStyle.frosted] instead where you can.
  const GlassStyle({
    this.appearance,
    this.tint = const Color(0x00000000),
    this.tintStrength = 1,
    this.selectedTint,
    this.selectedGlow = 0,
    this.markStrength,
    this.content = GlassContentMode.themed,
    this.lightContent = const Color(0xFFFFFFFF),
    this.darkContent = const Color(0xFF000000),
    this.veil = 0,
    this.minimumContrast = 4.5,
    this.backdropTint = 0,
    this.backdropAccent = false,
  }) : assert(tintStrength >= 0 && tintStrength <= 1),
       assert(backdropTint >= 0 && backdropTint <= 1),
       assert(veil >= 0 && veil <= 1);

  /// Glass in the colors each component is given. This is the default.
  const GlassStyle.tinted() : this();

  /// Real clear glass: it takes no color of its own, bends and splits the light
  /// at its edge, and hardly blurs.
  ///
  /// Text and icons turn light or dark with what is behind them. Over a busy
  /// picture neither may read well. A [veil] above 0 then lets the glass darken
  /// or lighten, by no more than that.
  const GlassStyle.clear({
    GlassAppearance appearance = clearAppearance,
    Color tint = const Color(0x0DFFFFFF),
    double tintStrength = 0,
    Color? selectedTint = const Color(0x4DFFFFFF),
    double selectedGlow = 0.6,
    double? markStrength = 0.22,
    GlassContentMode content = GlassContentMode.adaptive,
    Color lightContent = const Color(0xFFFFFFFF),
    Color darkContent = const Color(0xFF000000),
    double veil = 0,
    double minimumContrast = 4.5,
    bool backdropAccent = false,
  }) : this(
         appearance: appearance,
         tint: tint,
         tintStrength: tintStrength,
         selectedTint: selectedTint,
         selectedGlow: selectedGlow,
         markStrength: markStrength,
         content: content,
         lightContent: lightContent,
         darkContent: darkContent,
         veil: veil,
         minimumContrast: minimumContrast,
         backdropAccent: backdropAccent,
       );

  /// Clear glass with a strong blur and richer colors. Easier to read on than
  /// [GlassStyle.clear], such as over text or a busy picture.
  const GlassStyle.frosted({
    GlassAppearance appearance = frostedAppearance,
    Color tint = const Color(0x24FFFFFF),
    double tintStrength = 0,
    Color? selectedTint = const Color(0x66FFFFFF),
    double selectedGlow = 0.5,
    double? markStrength = 0.18,
    GlassContentMode content = GlassContentMode.adaptive,
    Color lightContent = const Color(0xFFFFFFFF),
    Color darkContent = const Color(0xFF000000),
    double veil = 0.35,
    double minimumContrast = 4.5,
    bool backdropAccent = false,
  }) : this(
         appearance: appearance,
         tint: tint,
         tintStrength: tintStrength,
         selectedTint: selectedTint,
         selectedGlow: selectedGlow,
         markStrength: markStrength,
         content: content,
         lightContent: lightContent,
         darkContent: darkContent,
         veil: veil,
         minimumContrast: minimumContrast,
         backdropAccent: backdropAccent,
       );

  /// Glass that takes its color from what is behind it, such as a photo, in place
  /// of the colors each component is given.
  ///
  /// It is a soft shade of that color, and marks and chosen pieces are a strong
  /// one. Both fade over when what is behind changes. [backdropTint] is how much
  /// the glass is tinted.
  const GlassStyle.ambient({
    double backdropTint = 0.6,
    GlassAppearance appearance = ambientAppearance,
    Color tint = const Color(0x00000000),
    double tintStrength = 0,
    double selectedGlow = 0.3,
    GlassContentMode content = GlassContentMode.adaptive,
    Color lightContent = const Color(0xFFFFFFFF),
    Color darkContent = const Color(0xFF000000),
    double veil = 0.35,
    double minimumContrast = 4.5,
  }) : this(
         appearance: appearance,
         tint: tint,
         tintStrength: tintStrength,
         selectedGlow: selectedGlow,
         content: content,
         lightContent: lightContent,
         darkContent: darkContent,
         veil: veil,
         minimumContrast: minimumContrast,
         backdropTint: backdropTint,
       );

  /// The look of [GlassStyle.clear].
  static const GlassAppearance clearAppearance = GlassAppearance(
    bevelWidth: 24,
    extrusion: 11,
    strength: 130,
    aberration: 26,
    blurRadius: 1,
    rimStrength: 0.9,
    rimSharpness: 3,
    rimFloor: 0.22,
    rimFalloff: 1.6,
    saturation: 1.1,
    shadowColor: Color(0x24000000),
    shadowBlur: 14,
  );

  /// The look of [GlassStyle.frosted].
  static const GlassAppearance frostedAppearance = GlassAppearance(
    bevelWidth: 22,
    extrusion: 8,
    strength: 110,
    aberration: 10,
    blurRadius: 12,
    rimStrength: 0.8,
    rimSharpness: 3,
    rimFloor: 0.25,
    rimFalloff: 1.6,
    saturation: 1.35,
    shadowColor: Color(0x24000000),
    shadowBlur: 14,
  );

  /// The look of [GlassStyle.ambient].
  static const GlassAppearance ambientAppearance = GlassAppearance(
    bevelWidth: 22,
    extrusion: 9,
    strength: 115,
    aberration: 14,
    blurRadius: 5,
    rimStrength: 0.8,
    rimSharpness: 3,
    rimFloor: 0.22,
    rimFalloff: 1.6,
    saturation: 1.2,
    shadowColor: Color(0x24000000),
    shadowBlur: 14,
  );

  /// The look of the glass, instead of the ones components bring. Null keeps
  /// theirs.
  ///
  /// It is meant for glass about 96 high. Thinner pieces get a thinner bevel, as
  /// it has to fit in them.
  final GlassAppearance? appearance;

  /// A color for all of the glass, under a component's own tint.
  final Color tint;

  /// How much of a component's own tint is left, from 0 to 1.
  final double tintStrength;

  /// Tints a piece that is selected, on or playing. Null keeps the component's
  /// own tint. Over something light it gets a little darker, to stand out.
  final Color? selectedTint;

  /// How strongly the edge of a selected piece glows from the inside.
  final double selectedGlow;

  /// How strong the mark under a selected item is, such as in a segmented
  /// button. It is [lightContent] over something dark, and half as strong and
  /// [darkContent] over something light.
  ///
  /// From 0.5 it is meant to be solid: it stays as strong in both, and the
  /// content on it takes the opposite color. Null keeps the component's own.
  final double? markStrength;

  /// Where the color of text and icons comes from.
  final GlassContentMode content;

  /// Text and icons over something dark.
  final Color lightContent;

  /// Text and icons over something light.
  final Color darkContent;

  /// The most the glass darkens or lightens to make its content readable, from 0
  /// (never) to 1. It takes only what [minimumContrast] needs.
  final double veil;

  /// The contrast to reach between the content and the glass. 4.5 is what WCAG
  /// asks for text, and 3 for large text and icons.
  final double minimumContrast;

  /// How strongly the glass is tinted with the color of what is behind it, from 0
  /// (not at all) to 1 (solid). Above 0, marks and chosen pieces take a strong
  /// shade of that color too, whatever [selectedTint] and [markStrength] say.
  final double backdropTint;

  /// Whether marks, chosen pieces and whatever is on take a strong shade of the
  /// color behind them, whatever [selectedTint] and [markStrength] say. The rest
  /// of the glass stays as it is, such as clear.
  ///
  /// With a [backdropTint] they always do.
  final bool backdropAccent;

  /// Whether any color comes from the backdrop.
  bool get takesColor => backdropTint > 0 || backdropAccent;

  /// Whether what is behind the glass has to be measured.
  bool get measures =>
      content == GlassContentMode.adaptive || veil > 0 || takesColor;

  /// Returns this style with the given values replaced.
  GlassStyle copyWith({
    GlassAppearance? appearance,
    Color? tint,
    double? tintStrength,
    Color? selectedTint,
    double? selectedGlow,
    double? markStrength,
    GlassContentMode? content,
    Color? lightContent,
    Color? darkContent,
    double? veil,
    double? minimumContrast,
    double? backdropTint,
    bool? backdropAccent,
  }) {
    return GlassStyle(
      appearance: appearance ?? this.appearance,
      tint: tint ?? this.tint,
      tintStrength: tintStrength ?? this.tintStrength,
      selectedTint: selectedTint ?? this.selectedTint,
      selectedGlow: selectedGlow ?? this.selectedGlow,
      markStrength: markStrength ?? this.markStrength,
      content: content ?? this.content,
      lightContent: lightContent ?? this.lightContent,
      darkContent: darkContent ?? this.darkContent,
      veil: veil ?? this.veil,
      minimumContrast: minimumContrast ?? this.minimumContrast,
      backdropTint: backdropTint ?? this.backdropTint,
      backdropAccent: backdropAccent ?? this.backdropAccent,
    );
  }

  /// The look for a component that brings [own], which is sized for its height.
  GlassAppearance appearanceFor(GlassAppearance own) {
    final look = appearance;
    if (look == null) return own;
    // 20 is the bevel of glass 96 high.
    final fit = math.min(1.0, own.bevelWidth / 20);
    return look.copyWith(
      bevelWidth: look.bevelWidth * fit,
      extrusion: look.extrusion * fit,
      strength: look.strength * (0.5 + 0.5 * fit),
      aberration: look.aberration * (0.5 + 0.5 * fit),
      glowWidth: look.glowWidth * (0.4 + 0.6 * fit),
      // A panel with text on it asks for more blur than glass usually has.
      blurRadius: look.blurRadius + math.max(0, own.blurRadius - 2) * 0.5,
    );
  }

  /// The tint of a piece that a component would give [own].
  ///
  /// [emphasis] and [accent] are those of its `GlassShapeSpec`.
  Color tintFor(Color own, {double emphasis = 0, double accent = 0}) {
    if (this == const GlassStyle.tinted()) return own;
    final rest = layerColors(tint, own.withValues(alpha: own.a * tintStrength));
    final selected = selectedTint;
    final picked = emphasis <= 0
        ? rest
        : Color.lerp(rest, selected ?? own, math.min(1, emphasis))!;
    return accent <= 0 ? picked : Color.lerp(picked, own, math.min(1, accent))!;
  }

  @override
  bool operator ==(Object other) =>
      other is GlassStyle &&
      other.appearance == appearance &&
      other.tint == tint &&
      other.tintStrength == tintStrength &&
      other.selectedTint == selectedTint &&
      other.selectedGlow == selectedGlow &&
      other.markStrength == markStrength &&
      other.content == content &&
      other.lightContent == lightContent &&
      other.darkContent == darkContent &&
      other.veil == veil &&
      other.minimumContrast == minimumContrast &&
      other.backdropTint == backdropTint &&
      other.backdropAccent == backdropAccent;

  @override
  int get hashCode => Object.hash(
    appearance,
    tint,
    tintStrength,
    selectedTint,
    selectedGlow,
    markStrength,
    content,
    lightContent,
    darkContent,
    veil,
    minimumContrast,
    backdropTint,
    backdropAccent,
  );
}

/// [over] painted on [under], as one color.
Color layerColors(Color under, Color over) {
  if (over.a <= 0) return under;
  if (under.a <= 0) return over;
  final alpha = 1 - (1 - under.a) * (1 - over.a);
  double mix(double below, double above) =>
      (below * under.a * (1 - over.a) + above * over.a) / alpha;
  return Color.from(
    alpha: alpha,
    red: mix(under.r, over.r),
    green: mix(under.g, over.g),
    blue: mix(under.b, over.b),
  );
}
