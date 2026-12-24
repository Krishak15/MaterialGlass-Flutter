import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// A busy feed that scrolls by itself. The same time gives the same picture,
/// so every run draws the same thing.
class MovingFeed extends StatelessWidget {
  const MovingFeed({super.key, required this.seconds});

  final ValueNotifier<double> seconds;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.infinite, painter: _FeedPainter(seconds));
}

class _FeedPainter extends CustomPainter {
  _FeedPainter(this.seconds) : super(repaint: seconds);

  final ValueNotifier<double> seconds;

  static const double _tile = 148;
  static const double _speed = 420;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFF1EEF6),
    );
    final scrolled = seconds.value * _speed;
    final columns = math.max(2, (size.width / 180).floor());
    final width = size.width / columns;
    final firstRow = (scrolled / _tile).floor();
    final rows = (size.height / _tile).ceil() + 1;
    for (var row = firstRow; row < firstRow + rows; row++) {
      for (var column = 0; column < columns; column++) {
        final seed = row * columns + column;
        final rect = Rect.fromLTWH(
          column * width + 4,
          row * _tile - scrolled + 4,
          width - 8,
          _tile - 8,
        );
        _tileAt(canvas, rect, seed);
      }
    }
  }

  void _tileAt(Canvas canvas, Rect rect, int seed) {
    final hue = (seed * 47 % 360).toDouble();
    final top = HSVColor.fromAHSV(1, hue, 0.55, 0.95).toColor();
    final bottom =
        HSVColor.fromAHSV(1, (hue + 60) % 360, 0.8, 0.55).toColor();
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(14)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [top, bottom],
        ).createShader(rect),
    );
    final line = Paint()
      ..color = const Color(0xCCFFFFFF)
      ..strokeWidth = 3;
    for (var i = 0; i < 5; i++) {
      final y = rect.top + 22 + i * 22;
      canvas.drawLine(
        Offset(rect.left + 14, y),
        Offset(rect.right - 14 - (seed + i) % 4 * 18, y),
        line,
      );
    }
  }

  @override
  bool shouldRepaint(_FeedPainter oldDelegate) =>
      oldDelegate.seconds != seconds;
}

/// A regular grid of dots, which shows exactly how the glass bends it.
class DotGrid extends StatelessWidget {
  const DotGrid({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: Size.infinite, painter: _DotPainter());
}

class _DotPainter extends CustomPainter {
  const _DotPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFF7FBF1),
    );
    final dot = Paint()..color = const Color(0xFF2F6B2F);
    for (var y = 12.0; y < size.height; y += 24) {
      for (var x = 12.0; x < size.width; x += 24) {
        canvas.drawCircle(Offset(x, y), 2, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_DotPainter oldDelegate) => false;
}
