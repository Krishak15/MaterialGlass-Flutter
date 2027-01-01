import 'package:flutter/foundation.dart';

import 'fonts/cursive.dart' as cursive_font;
import 'fonts/deco.dart' as deco_font;
import 'fonts/neon.dart' as neon_font;
import 'fonts/script.dart' as script_font;

/// A font for `GlassText`, whose letters are strokes and not outlines, so that a
/// glass tube can follow them.
///
/// Each is made from an open font, but isn't that font: only the line down the
/// middle of its strokes is kept. An app carries only the fonts it names.
///
/// The fonts have the letters, digits and signs of plain English, and some more
/// signs such as `°`, `€`, `£` and `©`. A letter with an accent loses it, and a
/// character the font hasn't leaves a space. See [supports].
@immutable
class GlassTextFont {
  const GlassTextFont._({
    required this.name,
    required this.chars,
    required this.metrics,
    required this.left,
    required this.right,
    required this.kernLeft,
    required this.kernRight,
    required this.kern,
    required this.forms,
    required this.glyphs,
    this.thickness = 1,
    this.spacing = 0,
  });

  /// Round handwriting whose letters join, based on Borel.
  static const GlassTextFont script = GlassTextFont._(
    name: 'script',
    chars: script_font.chars,
    metrics: script_font.metrics,
    left: script_font.left,
    right: script_font.right,
    kernLeft: script_font.kernLeft,
    kernRight: script_font.kernRight,
    kern: script_font.kern,
    forms: script_font.forms,
    glyphs: script_font.glyphs,
  );

  /// Thin school handwriting whose letters join, based on Playwrite IN.
  static const GlassTextFont cursive = GlassTextFont._(
    name: 'cursive',
    chars: cursive_font.chars,
    metrics: cursive_font.metrics,
    left: cursive_font.left,
    right: cursive_font.right,
    kernLeft: cursive_font.kernLeft,
    kernRight: cursive_font.kernRight,
    kern: cursive_font.kern,
    forms: cursive_font.forms,
    glyphs: cursive_font.glyphs,
    thickness: 1.35,
  );

  /// Plain separate letters like those of a neon sign, based on Tilt Neon.
  static const GlassTextFont neon = GlassTextFont._(
    name: 'neon',
    chars: neon_font.chars,
    metrics: neon_font.metrics,
    left: neon_font.left,
    right: neon_font.right,
    kernLeft: neon_font.kernLeft,
    kernRight: neon_font.kernRight,
    kern: neon_font.kern,
    forms: neon_font.forms,
    glyphs: neon_font.glyphs,
  );

  /// Fine separate letters with wide circles, as on a poster of the 1920s, based
  /// on Poiret One.
  static const GlassTextFont deco = GlassTextFont._(
    name: 'deco',
    chars: deco_font.chars,
    metrics: deco_font.metrics,
    left: deco_font.left,
    right: deco_font.right,
    kernLeft: deco_font.kernLeft,
    kernRight: deco_font.kernRight,
    kern: deco_font.kern,
    forms: deco_font.forms,
    glyphs: deco_font.glyphs,
    thickness: 2.2,
    spacing: 4,
  );

  /// What the font is called here.
  final String name;

  /// Every character the font has, in the order of [forms].
  @internal
  final String chars;

  /// The font size, the space, the stroke's radius, the highest and the lowest
  /// point of the letters, all in fifths of a unit, and how many groups [right]
  /// has.
  @internal
  final String metrics;

  /// The group each character is in when it stands on the left of another.
  @internal
  final String left;

  /// The group each character is in when it stands on the right of another.
  @internal
  final String right;

  /// The row of [kern] for each character on the left.
  @internal
  final String kernLeft;

  /// The column of [kern] for each character on the right.
  @internal
  final String kernRight;

  /// How much closer two characters stand.
  @internal
  final String kern;

  /// For each character, the glyphs it is made of, by what stands next to it.
  @internal
  final String forms;

  /// The strokes.
  @internal
  final String glyphs;

  /// How much thicker the tube is than the font's own strokes, so that a thin
  /// font still reads as a tube.
  @internal
  final double thickness;

  /// Room added between two characters, in units, as a thicker tube needs more.
  @internal
  final double spacing;

  /// Whether the font has every character of [text]. Spaces always count as had.
  ///
  /// It is false for a text with accents, which are left out, and for quotes and
  /// dashes that only have a plain stand-in.
  bool supports(String text) => text.runes.every(
    (rune) => isBlank(rune) || chars.contains(String.fromCharCode(rune)),
  );

  /// Whether a character is only room between others.
  @internal
  static bool isBlank(int rune) =>
      rune == 0x20 ||
      rune >= 0x09 && rune <= 0x0d ||
      rune == 0xa0 ||
      rune >= 0x2000 && rune <= 0x200a ||
      rune == 0x2028 ||
      rune == 0x2029 ||
      rune == 0x202f ||
      rune == 0x205f ||
      rune == 0x3000;

  @override
  String toString() => 'GlassTextFont.$name';
}
