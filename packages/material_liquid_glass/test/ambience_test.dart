import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';
import 'package:material_liquid_glass/src/model/glass_ambience.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05;
  final y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  test('takes the hue of what is behind, light or dark like it', () {
    final sea = GlassAmbience.of(const [Color(0xFF0E3B4A), Color(0xFF12495A)]);
    expect(sea.light, isFalse);
    expect(HSLColor.fromColor(sea.soft).hue, closeTo(196, 12));
    final sand = GlassAmbience.of(const [Color(0xFFE8C39E)]);
    expect(sand.light, isTrue);
    expect(HSLColor.fromColor(sand.soft).hue, closeTo(30, 12));
  });

  test('a gray backdrop gives gray glass', () {
    final gray = GlassAmbience.of(const [Color(0xFF909090)]);
    expect(gray.soft.r, closeTo(gray.soft.b, 0.01));
  });

  test('what is on a mark can be read, whatever the color', () {
    for (var hue = 0.0; hue < 360; hue += 15) {
      for (final value in [0.15, 0.4, 0.7, 1.0]) {
        final color = HSVColor.fromAHSV(1, hue, 0.8, value).toColor();
        final ambience = GlassAmbience.of([color]);
        expect(
          _contrast(ambience.accent, ambience.onAccent),
          greaterThan(4.5),
          reason: '$color',
        );
      }
    }
  });

  test('stays as it was over a middling gray', () {
    const middle = [Color(0xFF868686)];
    final light = GlassAmbience.of(const [Color(0xFFFFFFFF)]);
    final dark = GlassAmbience.of(const [Color(0xFF000000)]);
    expect(GlassAmbience.of(middle, was: light).light, isTrue);
    expect(GlassAmbience.of(middle, was: dark).light, isFalse);
  });

  test('is measured, and part of the style', () {
    const style = GlassStyle.ambient();
    expect(style.measures, isTrue);
    expect(style.copyWith(backdropTint: 0.2), isNot(style));
    expect(style.copyWith(), style);
  });
}
