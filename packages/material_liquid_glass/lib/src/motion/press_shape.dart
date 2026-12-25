// Ported from PressShape.kt.
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

/// The press geometry every glass piece shares.
abstract final class PressShape {
  /// How much a fully pressed piece scales up.
  static const double scaleFactor = 1.12;

  /// How far a side [length] long grows when fully pressed.
  static double growth(double length) => length * (scaleFactor - 1);

  /// How much bigger a piece is at [press]. Undershoot is ignored.
  static double scale(double press) =>
      1 + math.max(0.0, press) * (scaleFactor - 1);

  static const List<(double, double)> _steps = [
    (32, 8),
    (40, 12),
    (56, 16),
    (64, 16),
    (96, 20),
    (136, 24),
  ];

  /// The corner a piece [height] tall presses into.
  static double corner(double height) {
    if (height <= _steps.first.$1) return _steps.first.$2;
    for (var i = 1; i < _steps.length; i++) {
      final (h1, c1) = _steps[i];
      if (height <= h1) {
        final (h0, c0) = _steps[i - 1];
        return lerpDouble(c0, c1, (height - h0) / (h1 - h0))!;
      }
    }
    return _steps.last.$2;
  }
}
