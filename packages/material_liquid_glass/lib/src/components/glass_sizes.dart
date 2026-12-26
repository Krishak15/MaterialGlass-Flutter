// Ported from the size enums in GlassSplitButton.kt, GlassIconButton.kt and
// GlassFabMenu.kt.
import 'package:flutter/painting.dart';

import '../model/glass_appearance.dart';
import 'shared/text_growth.dart';

/// Sizes shared by the icon button, the button group and the split button.
enum GlassButtonSize {
  /// 32 high.
  extraSmall(32, 12, 10, 13, 20, 22, 4, 6, 20),

  /// 40 high.
  small(40, 16, 12, 13, 20, 22, 8, 6, 24),

  /// 56 high. The default for most components.
  medium(56, 24, 24, 15, 24, 26, 8, 8, 24),

  /// 96 high.
  large(96, 48, 48, 29, 32, 38, 12, 12, 32),

  /// 136 high.
  extraLarge(136, 64, 64, 43, 40, 50, 16, 16, 40);

  const GlassButtonSize(
    this.height,
    this.leadingStartPadding,
    this.leadingEndPadding,
    this.trailingPadding,
    this.leadingIconSize,
    this.trailingIconSize,
    this.iconLabelSpacing,
    this.innerCorner,
    this.iconButtonIconSize,
  );

  /// The height of the glass, at the normal text size.
  final double height;

  /// The space before the content.
  final double leadingStartPadding;

  /// The space after the content of a split button's leading side.
  final double leadingEndPadding;

  /// The space at both ends of a split button's trailing side.
  final double trailingPadding;

  /// The size of an icon beside a label.
  final double leadingIconSize;

  /// The size of the icon on a split button's trailing side.
  final double trailingIconSize;

  /// The space between an icon and its label.
  final double iconLabelSpacing;

  /// The corner between two pieces of one control.
  final double innerCorner;

  /// The size of the icon in an icon button.
  final double iconButtonIconSize;

  /// The height of glass with a label on it, for how large the user wants text.
  ///
  /// It grows as much as a line of [labelStyle] does, so the space above and
  /// below the text stays. It never gets lower than [height].
  double heightFor(TextScaler textScaler) =>
      height + textGrowth(labelStyle, textScaler);

  /// Material 3's icon button width at this size.
  double iconButtonWidth(GlassIconButtonWidth width) => switch (width) {
    GlassIconButtonWidth.standard => height,
    GlassIconButtonWidth.narrow => switch (this) {
      GlassButtonSize.extraSmall => 28,
      GlassButtonSize.small => 32,
      GlassButtonSize.medium => 48,
      GlassButtonSize.large => 64,
      GlassButtonSize.extraLarge => 104,
    },
    GlassIconButtonWidth.wide => switch (this) {
      GlassButtonSize.extraSmall => 40,
      GlassButtonSize.small => 52,
      GlassButtonSize.medium => 72,
      GlassButtonSize.large => 128,
      GlassButtonSize.extraLarge => 184,
    },
  };

  /// Material 3's label style at this size, without a color.
  TextStyle get labelStyle => switch (this) {
    GlassButtonSize.extraSmall || GlassButtonSize.small => const TextStyle(
      fontSize: 14,
      height: 20 / 14,
      letterSpacing: 0.1,
      fontWeight: FontWeight.w500,
    ),
    GlassButtonSize.medium => kGlassItemLabelStyle,
    GlassButtonSize.large => const TextStyle(
      fontSize: 24,
      height: 32 / 24,
      fontWeight: FontWeight.w400,
    ),
    GlassButtonSize.extraLarge => const TextStyle(
      fontSize: 32,
      height: 40 / 32,
      fontWeight: FontWeight.w400,
    ),
  };

  /// The glass for this size: softer than the default, with a bevel that
  /// suits the height.
  GlassAppearance get appearance => kGlassButtonAppearance.sizedFor(height);
}

/// Material 3's title medium, for labels on 56 high glass.
const TextStyle kGlassItemLabelStyle = TextStyle(
  fontSize: 16,
  height: 24 / 16,
  letterSpacing: 0.15,
  fontWeight: FontWeight.w500,
);

/// The look the buttons start from, before it is sized for their height.
const GlassAppearance kGlassButtonAppearance = GlassAppearance(
  bevelWidth: 12,
  extrusion: 4,
  strength: 80,
  aberration: 16,
);

/// How wide an icon button is: a circle at [standard], a pill otherwise.
enum GlassIconButtonWidth {
  /// Narrower than it is high.
  narrow,

  /// As wide as it is high.
  standard,

  /// Wider than it is high.
  wide,
}

/// The closed size of a floating action button.
enum GlassFabSize {
  /// 56 wide and high.
  baseline(56, 16, 24),

  /// 80 wide and high.
  medium(80, 20, 28),

  /// 96 wide and high.
  large(96, 28, 36);

  const GlassFabSize(this.containerSize, this.corner, this.iconSize);

  /// The width and height.
  final double containerSize;

  /// The corner radius at rest.
  final double corner;

  /// The size of the icon.
  final double iconSize;
}
