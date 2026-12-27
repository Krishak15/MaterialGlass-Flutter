// Not part of the public API.
// ignore_for_file: public_member_api_docs
// Where the pieces of each component go. Ported from the layout blocks of
// GlassButtonGroup.kt, GlassSplitButton.kt, GlassFloatingToolbar.kt,
// GlassFabMenu.kt and GlassRadialMenu.kt.
//
// Pure math in logical pixels, left to right: no widgets, no springs. The
// layout widget mirrors the result for right-to-left.
import 'dart:math' as math;
import 'dart:ui';

import '../../motion/press_shape.dart';

/// The size of a component and where each of its pieces goes.
class PieceArrangement {
  const PieceArrangement(this.size, this.rects, {Size? needed})
    : needed = needed ?? size;

  final Size size;

  /// The room the pieces need once nothing is pressed.
  final Size needed;
  final List<Rect> rects;
}

double mix(double a, double b, double t) => a + (b - a) * t;

double unit(double value) => math.min(1.0, math.max(0.0, value));

/// A piece that can never have a negative size, whatever a spring does.
Rect _piece(double left, double top, double width, double height) =>
    Rect.fromLTWH(left, top, math.max(0.0, width), math.max(0.0, height));

/// How presses trade room between pieces in a line.
///
/// A pressed piece grows by its press. Each neighbor gives up its share of
/// that growth with the slower shove, and until that catches up the growth
/// eats into the gap between them. So the total never changes.
class PressTrade {
  const PressTrade(this.sizes, this.gaps);

  /// The trade between pieces with these presses, shoves and full growths.
  ///
  /// With [linked] false, piece 0 trades with nobody.
  static PressTrade resolve({
    required List<double> press,
    required List<double> shove,
    required List<double> growth,
    bool linked = true,
  }) {
    final n = press.length;
    bool joined(int k) => k >= 0 && k + 1 < n && (k > 0 || linked);
    // Only presses take room. Shoves may dip below zero: that is the
    // neighbors bouncing back.
    final p = [for (final value in press) math.max(0.0, value)];
    final share = <double>[];
    for (var i = 0; i < n; i++) {
      final neighbors = (joined(i - 1) ? 1 : 0) + (joined(i) ? 1 : 0);
      share.add(neighbors == 0 ? 0.0 : growth[i] / neighbors);
    }
    final sizes = <double>[];
    for (var i = 0; i < n; i++) {
      var change = p[i] * growth[i];
      if (joined(i - 1)) change -= shove[i - 1] * share[i - 1];
      if (joined(i)) change -= shove[i + 1] * share[i + 1];
      sizes.add(change);
    }
    final gaps = <double>[];
    for (var k = 0; k + 1 < n; k++) {
      gaps.add(
        joined(k)
            ? -(p[k] - shove[k]) * share[k] -
                  (p[k + 1] - shove[k + 1]) * share[k + 1]
            : 0.0,
      );
    }
    return PressTrade(sizes, gaps);
  }

  /// How much each piece's length changes.
  final List<double> sizes;

  /// How much the gap after each piece changes.
  final List<double> gaps;
}

abstract final class ComponentGeometry {
  /// A row of buttons that keeps its width while they are pressed.
  static PieceArrangement buttonGroup({
    required List<double> natural,
    required List<double> press,
    required double height,
    required double gap,
    double minWidth = 0,
  }) {
    final n = natural.length;
    final spacing = gap * math.max(0, n - 1);
    final needed = natural.fold(0.0, (sum, width) => sum + width);
    final room = minWidth - spacing;
    // A width wider than the content is shared equally. A button that needs
    // more than its share keeps it, and the others share what is left.
    var level = 0.0;
    if (room > needed) {
      var left = room;
      var sharing = n;
      for (final width in [...natural]..sort((a, b) => b.compareTo(a))) {
        if (width <= left / sharing) break;
        left -= width;
        sharing--;
      }
      if (sharing > 0) level = left / sharing;
    }
    final base = [for (final width in natural) math.max(level, width)];
    final widths = [for (final width in base) width];
    for (var i = 0; i < n && n > 1; i++) {
      final growth = math.max(0.0, press[i]) * PressShape.growth(base[i]);
      final hasPrevious = i > 0;
      final hasNext = i + 1 < n;
      final share = hasPrevious && hasNext ? growth / 2 : growth;
      if (hasPrevious) widths[i - 1] -= share;
      if (hasNext) widths[i + 1] -= share;
      widths[i] += growth;
    }
    final rects = <Rect>[];
    var x = 0.0;
    for (var i = 0; i < n; i++) {
      final h = height * PressShape.scale(press[i]);
      rects.add(_piece(x, (height - h) / 2, widths[i], h));
      x += math.max(0.0, widths[i]) + gap;
    }
    final width = n == 0 ? 0.0 : x - gap;
    return PieceArrangement(
      Size(math.max(width, minWidth), height),
      rects,
      needed: Size(needed + spacing, height),
    );
  }

  /// Two sides a gap apart. [collapse] folds the leading one away.
  static PieceArrangement splitButton({
    required double leadingNatural,
    required double trailingNatural,
    required double collapsedWidth,
    required List<double> press,
    required List<double> shove,
    required double height,
    required double gap,
    double collapse = 0,
  }) {
    final k = unit(collapse);
    final leadingRest = math.max(1.0, leadingNatural);
    final trailingRest = mix(math.max(1.0, trailingNatural), collapsedWidth, k);
    final trade = PressTrade.resolve(
      press: press,
      shove: shove,
      growth: [PressShape.growth(leadingRest), PressShape.growth(trailingRest)],
    );
    final leading = math.max(0.0, leadingRest + trade.sizes[0]);
    final trailing = math.max(0.0, trailingRest + trade.sizes[1]);
    // Folding, the leading side slides out past the start with its slot.
    final slot = leading * (1 - k);
    final gapSlot = gap * (1 - k);
    final leadingHeight = height * PressShape.scale(press[0]);
    final trailingHeight = height * PressShape.scale(press[1]);
    return PieceArrangement(
      Size(leadingRest * (1 - k) + gapSlot + trailingRest, height),
      [
        _piece(
          slot - leading,
          (height - leadingHeight) / 2,
          leading,
          leadingHeight,
        ),
        _piece(
          slot + gapSlot + trade.gaps[0],
          (height - trailingHeight) / 2,
          trailing,
          trailingHeight,
        ),
      ],
    );
  }

  /// The FAB first, then the pill, which is on top.
  static PieceArrangement toolbar({
    required double pillWidth,
    required double pillHeight,
    required double fabSize,
    required double gap,
    required double minHeight,
    required double expansion,
    required double press,
    required double shove,
    required bool recenter,
  }) {
    final p = math.max(0.0, press);
    final height = math.max(minHeight, fabSize);
    // The FAB grows about its center. The pill gives up that growth toward
    // it as the shove catches up, and gets narrower, never shorter.
    final half = PressShape.growth(fabSize) / 2;
    final right = pillWidth + expansion * (gap + fabSize);
    final side = fabSize + p * 2 * half;
    return PieceArrangement(
      Size(
        recenter ? math.max(right, pillWidth) : pillWidth + gap + fabSize,
        height,
      ),
      [
        _piece(right - fabSize - p * half, (height - side) / 2, side, side),
        _piece(
          0,
          (height - pillHeight) / 2,
          pillWidth - shove * half,
          pillHeight,
        ),
      ],
    );
  }

  static const double fabMenuItemHeight = 56;
  static const double fabMenuItemGap = 4;
  static const double fabMenuCloseGap = 8;
  static const double fabMenuCloseSize = 56;

  /// How much of its trip out an item makes as a circle.
  static const double fabMenuWidenDelay = 0.6;

  /// The items from the bottom up, then the FAB, which is on top.
  ///
  /// The size is the open stack's, so nothing around it moves.
  static PieceArrangement fabMenu({
    required double fabSize,
    required double progress,
    required List<double> natural,
    required List<double> expansions,
    required List<double> itemPress,
    required List<double> itemShove,
    required double fabPress,
    required double fabShove,
    required bool open,
    double itemHeight = fabMenuItemHeight,
  }) {
    final n = natural.length;
    final closing = mix(fabSize, fabMenuCloseSize, unit(progress));
    final growth = <double>[PressShape.growth(closing)];
    final press = <double>[fabPress];
    final shove = <double>[fabShove];
    final widths = <double>[];
    var widest = fabSize;
    for (var i = 0; i < n; i++) {
      growth.add(PressShape.growth(itemHeight));
      press.add(itemPress[i]);
      shove.add(itemShove[i]);
      widths.add(math.max(itemHeight, natural[i]));
      widest = math.max(widest, widths[i]);
    }
    final trade = PressTrade.resolve(
      press: press,
      shove: shove,
      growth: growth,
      linked: open,
    );
    final stack = n == 0
        ? 0.0
        : fabMenuCloseGap +
              itemHeight +
              (n - 1) * (itemHeight + fabMenuItemGap);

    final rects = <Rect>[];
    var floor = stack - trade.sizes[0];
    for (var i = 0; i < n; i++) {
      final gap = (i == 0 ? fabMenuCloseGap : fabMenuItemGap) + trade.gaps[i];
      final height = math.max(0.0, itemHeight + trade.sizes[i + 1]);
      final rest = floor - gap - height;
      floor = rest;
      // From behind the close button to its slot. Past 1 flings it higher.
      final top = mix(stack, rest, math.max(0.0, expansions[i]));
      // A circle at first, then it unrolls. It never gets wider than its
      // content, however far the spring overshoots.
      final widen = unit(
        (expansions[i] - fabMenuWidenDelay) / (1 - fabMenuWidenDelay),
      );
      final width =
          mix(itemHeight, widths[i], widen) * PressShape.scale(itemPress[i]);
      rects.add(_piece(widest - width, top, width, height));
    }

    // Its bottom and trailing edges stay put.
    final side = math.max(0.0, mix(fabSize, fabMenuCloseSize, progress));
    final width = side * PressShape.scale(fabPress);
    rects.add(
      _piece(
        widest - width,
        stack - trade.sizes[0],
        width,
        side + trade.sizes[0],
      ),
    );
    return PieceArrangement(
      Size(widest, stack + fabSize),
      rects,
      needed: Size(widest, stack + (open ? fabMenuCloseSize : fabSize)),
    );
  }
}

/// Where a radial menu's items rest, and what they turn around.
class RadialArc {
  const RadialArc(this.centers, this.pivot, this.direction);

  static const double itemSize = 56;
  static const double anchorSize = 44;
  static const double radius = 88;
  static const double edgeMargin = 12;

  /// Degrees between neighbors.
  static const double angleStep = 42;

  /// Degrees the fan turns toward the middle at either side of the screen.
  static const double edgeTilt = 55;

  static const double selectRadius = 40;
  static const double releaseRadius = 58;
  static const double selectedScale = 1.2;

  /// Degrees a selected item turns its neighbor away.
  static const double shoveAngle = 6;
  static const double shoveSquish = 0.1;

  /// Fans [count] items out above [anchor], or below it when there is no room
  /// above, and keeps them clear of the sides.
  static RadialArc around({
    required Offset anchor,
    required int count,
    required double width,
    required double topLimit,
    double height = double.infinity,
  }) {
    if (count == 0) return RadialArc(const [], anchor, 1);
    final across = width <= 0 ? 0.5 : unit(anchor.dx / width);
    final tilt = (0.5 - across) * 2 * edgeTilt;
    final up = anchor.dy - (radius + itemSize / 2 + edgeMargin) >= topLimit;
    final middle = up ? -90 + tilt : 90 - tilt;
    final direction = up ? 1.0 : -1.0;
    List<Offset> fan(double middle) => [
      for (var i = 0; i < count; i++)
        anchor +
            Offset.fromDirection(
              (middle + direction * (i - (count - 1) / 2) * angleStep) *
                  math.pi /
                  180,
              radius,
            ),
    ];
    const margin = edgeMargin + itemSize / 2;
    bool fits(Offset spot) =>
        spot.dy >= topLimit + margin && spot.dy <= height - margin;
    var spots = fan(middle);
    // How far to move them all to be clear of the edges.
    Offset shiftOf(List<Offset> spots) {
      double shift(Iterable<double> at, double low, double high) {
        final least = at.reduce(math.min);
        final most = at.reduce(math.max);
        if (least < low) return low - least;
        // Never past the other edge.
        if (most > high) return math.max(high - most, low - least);
        return 0;
      }

      return Offset(
        shift(spots.map((spot) => spot.dx), margin, width - margin),
        shift(spots.map((spot) => spot.dy), topLimit + margin, height - margin),
      );
    }

    if (!spots.every(fits)) {
      // Near a corner: turn the fan to where it needs to move the least, and
      // no further than that takes.
      var least = double.infinity;
      for (var turn = 0; turn <= 180 && least > 0; turn += 3) {
        for (final sign in [1, -1]) {
          final turned = fan(middle + sign * turn);
          final shift = shiftOf(turned);
          final far = shift.dx.abs() + shift.dy.abs();
          if (far >= least - 0.5) continue;
          least = far;
          spots = turned;
        }
      }
    }
    final shift = shiftOf(spots);
    return RadialArc(
      [for (final spot in spots) spot + shift],
      anchor + shift,
      direction,
    );
  }

  /// The item a finger at [finger] selects, or -1.
  ///
  /// The [current] one holds on until the finger is well clear of it.
  int pick(Offset finger, int current) {
    double away(int i) {
      final x = finger.dx - centers[i].dx;
      final y = finger.dy - centers[i].dy;
      return math.sqrt(x * x + y * y);
    }

    var chosen = current;
    if (chosen >= centers.length) chosen = -1;
    if (chosen >= 0 && away(chosen) > releaseRadius) chosen = -1;
    var best = -1;
    var nearest = selectRadius;
    for (var i = 0; i < centers.length; i++) {
      if (away(i) < nearest) {
        best = i;
        nearest = away(i);
      }
    }
    if (best >= 0 && (chosen < 0 || nearest < away(chosen))) chosen = best;
    return chosen;
  }

  /// Item [index] while its neighbors push it and it travels from [anchor].
  Rect place({
    required int index,
    required Offset anchor,
    required double expansion,
    required double selection,
    required List<double> shoves,
  }) {
    var turn = 0.0;
    var squish = 0.0;
    for (var k = 0; k < centers.length; k++) {
      final apart = index - k;
      final distance = apart < 0 ? -apart : apart;
      if (distance == 0 || distance > 2) continue;
      final push = shoves[k] * (distance == 1 ? 1.0 : 0.5);
      turn += apart < 0 ? -push : push;
      squish += push;
    }
    final angle = direction * turn * shoveAngle * math.pi / 180;
    final x = centers[index].dx - pivot.dx;
    final y = centers[index].dy - pivot.dy;
    final restX = pivot.dx + x * math.cos(angle) - y * math.sin(angle);
    final restY = pivot.dy + x * math.sin(angle) + y * math.cos(angle);
    final side =
        itemSize *
        mix(1, selectedScale, math.max(0.0, selection)) *
        math.min(1.2, math.max(0.5, 1 - shoveSquish * squish));
    return _piece(
      mix(anchor.dx, restX, expansion) - side / 2,
      mix(anchor.dy, restY, expansion) - side / 2,
      side,
      side,
    );
  }

  final List<Offset> centers;
  final Offset pivot;

  /// 1 when the items run clockwise from left to right, -1 below the finger.
  final double direction;
}
