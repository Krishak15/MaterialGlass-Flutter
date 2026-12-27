// Not part of the public API.
import 'dart:math' as math;

import 'package:flutter/rendering.dart';

/// How much higher a line of [style] gets with [textScaler]. Never below 0.
double textGrowth(TextStyle style, TextScaler textScaler) {
  final fontSize = style.fontSize!;
  return math.max(0, textScaler.scale(fontSize) - fontSize) * style.height!;
}

/// The height of glass that would like to be [grown] high for larger text.
///
/// It doesn't grow out of [room], such as an app bar. It never gets lower than
/// [base], its height at the normal text size.
double grownHeight(double base, double grown, BoxConstraints room) =>
    math.max(base, math.min(grown, room.maxHeight));
