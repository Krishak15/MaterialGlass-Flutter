import 'package:flutter/widgets.dart';

/// Icons drawn by hand, so the sandbox needs no icon font. They take their
/// color and size from the glass they sit on.
enum Glyph {
  play,
  pause,
  replay,
  forward,
  home,
  person,
  search,
  chat,
  send,
  heart,
  back,
  more,
  music,
  mic,
  edit,
  share,
  palette,
  save,
}

class GlyphIcon extends StatelessWidget {
  const GlyphIcon(this.glyph, {super.key, this.size, this.color});

  final Glyph glyph;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return CustomPaint(
      size: Size.square(size ?? theme.size ?? 24),
      painter: _GlyphPainter(
        glyph,
        color ?? theme.color ?? const Color(0xFF000000),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color);

  final Glyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.shortestSide / 24);
    final fill = Paint()..color = color;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    /// A path through points given as x, y, x, y.
    Path points(List<double> xy, {bool close = false}) {
      final path = Path()..moveTo(xy[0], xy[1]);
      for (var i = 2; i < xy.length; i += 2) {
        path.lineTo(xy[i], xy[i + 1]);
      }
      if (close) path.close();
      return path;
    }

    Rect circle(double x, double y, double radius) =>
        Rect.fromCircle(center: Offset(x, y), radius: radius);

    switch (glyph) {
      case Glyph.play:
        canvas.drawPath(points([8, 5, 19, 12, 8, 19], close: true), fill);
      case Glyph.pause:
        canvas
          ..drawRect(const Rect.fromLTWH(6, 5, 4, 14), fill)
          ..drawRect(const Rect.fromLTWH(14, 5, 4, 14), fill);
      case Glyph.replay:
        canvas
          ..drawPath(points([12, 6, 3, 12, 12, 18], close: true), fill)
          ..drawPath(points([21, 6, 12, 12, 21, 18], close: true), fill);
      case Glyph.forward:
        canvas
          ..drawPath(points([3, 6, 12, 12, 3, 18], close: true), fill)
          ..drawPath(points([12, 6, 21, 12, 12, 18], close: true), fill);
      case Glyph.home:
        canvas.drawPath(
          points(
            [4, 11, 12, 4, 20, 11, 20, 20, 14, 20, 14, 14, 10, 14, 10, 20, 4, 20],
            close: true,
          ),
          fill,
        );
      case Glyph.person:
        canvas
          ..drawOval(circle(12, 8, 4), fill)
          ..drawRRect(
            RRect.fromLTRBAndCorners(
              4,
              14,
              20,
              20,
              topLeft: const Radius.circular(6),
              topRight: const Radius.circular(6),
            ),
            fill,
          );
      case Glyph.search:
        canvas
          ..drawOval(circle(10, 10, 6), line)
          ..drawPath(points([14.5, 14.5, 20, 20]), line);
      case Glyph.chat:
        canvas
          ..drawRRect(
            RRect.fromLTRBR(3, 4, 21, 17, const Radius.circular(4)),
            fill,
          )
          ..drawPath(points([6, 15, 6, 21, 12, 15], close: true), fill);
      case Glyph.send:
        canvas.drawPath(
          points([3, 4, 21, 12, 3, 20, 3, 14, 14, 12, 3, 10], close: true),
          fill,
        );
      case Glyph.heart:
        canvas.drawPath(
          Path()
            ..moveTo(12, 20)
            ..cubicTo(2, 13, 3, 5, 8, 5)
            ..cubicTo(10, 5, 11.5, 6.5, 12, 8)
            ..cubicTo(12.5, 6.5, 14, 5, 16, 5)
            ..cubicTo(21, 5, 22, 13, 12, 20)
            ..close(),
          line,
        );
      case Glyph.back:
        canvas
          ..drawPath(points([19, 12, 5, 12]), line)
          ..drawPath(points([11, 6, 5, 12, 11, 18]), line);
      case Glyph.more:
        canvas
          ..drawOval(circle(12, 5, 2), fill)
          ..drawOval(circle(12, 12, 2), fill)
          ..drawOval(circle(12, 19, 2), fill);
      case Glyph.music:
        canvas
          ..drawOval(circle(9, 17, 3.5), fill)
          ..drawPath(points([12, 17, 12, 5, 18, 5]), line);
      case Glyph.mic:
        canvas
          ..drawRRect(
            RRect.fromLTRBR(9, 3, 15, 14, const Radius.circular(3)),
            fill,
          )
          ..drawArc(circle(12, 11, 6), 0, 3.14159, false, line)
          ..drawPath(points([12, 17, 12, 21]), line);
      case Glyph.edit:
        canvas.drawPath(
          points([4, 20, 4, 16, 16, 4, 20, 8, 8, 20], close: true),
          fill,
        );
      case Glyph.share:
        canvas
          ..drawPath(points([18, 5, 6, 12, 18, 19]), line)
          ..drawOval(circle(18, 5, 3), fill)
          ..drawOval(circle(6, 12, 3), fill)
          ..drawOval(circle(18, 19, 3), fill);
      case Glyph.palette:
        canvas
          ..drawOval(circle(12, 12, 8), line)
          ..drawOval(circle(9, 9, 1.6), fill)
          ..drawOval(circle(15, 9, 1.6), fill)
          ..drawOval(circle(12, 15, 1.6), fill);
      case Glyph.save:
        canvas.drawPath(
          points([6, 3, 18, 3, 18, 21, 12, 16, 6, 21], close: true),
          fill,
        );
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter oldDelegate) =>
      oldDelegate.glyph != glyph || oldDelegate.color != color;
}
