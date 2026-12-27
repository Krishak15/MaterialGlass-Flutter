import 'package:flutter/widgets.dart';

/// Icons drawn by hand, so the sandbox needs no icon font. They take their
/// color and size from the glass they sit on.
///
/// One family: a thin line with round ends around a soft fill, which turns solid
/// for what is chosen.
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
  sparkle,
  book,
  people,
}

class GlyphIcon extends StatelessWidget {
  const GlyphIcon(
    this.glyph, {
    super.key,
    this.size,
    this.color,
    this.filled = false,
  });

  final Glyph glyph;
  final double? size;
  final Color? color;

  /// Solid, for what is chosen.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return CustomPaint(
      size: Size.square(size ?? theme.size ?? 24),
      painter: _GlyphPainter(
        glyph,
        color ?? theme.color ?? const Color(0xFF000000),
        filled: filled,
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color, {required this.filled});

  final Glyph glyph;
  final Color color;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.shortestSide / 24);
    final solid = Paint()..color = color;
    final soft = Paint()..color = color.withValues(alpha: color.a * 0.2);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    /// The main shape. [detail] is a line on it, cut out of a solid one.
    void body(Path path, {Path? detail}) {
      if (!filled) {
        canvas
          ..drawPath(path, soft)
          ..drawPath(path, line);
        if (detail != null) canvas.drawPath(detail, line);
        return;
      }
      if (detail != null) canvas.saveLayer(null, Paint());
      canvas
        ..drawPath(path, solid)
        ..drawPath(path, line);
      if (detail == null) return;
      canvas
        ..drawPath(
          detail,
          Paint()
            ..blendMode = BlendMode.clear
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.7
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        )
        ..restore();
    }

    /// A path through points given as x, y, x, y, with round corners.
    Path points(List<double> xy, {double round = 0, bool close = true}) {
      final all = [
        for (var i = 0; i < xy.length; i += 2) Offset(xy[i], xy[i + 1]),
      ];
      final path = Path();
      for (var i = 0; i < all.length; i++) {
        final at = all[i];
        if (!close && (i == 0 || i == all.length - 1) || round == 0) {
          i == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
          continue;
        }
        final before = all[(i - 1) % all.length] - at;
        final after = all[(i + 1) % all.length] - at;
        final from = at + before / before.distance * round;
        final to = at + after / after.distance * round;
        i == 0 ? path.moveTo(from.dx, from.dy) : path.lineTo(from.dx, from.dy);
        path.quadraticBezierTo(at.dx, at.dy, to.dx, to.dy);
      }
      if (close) path.close();
      return path;
    }

    Path oval(double x, double y, double rx, [double? ry]) => Path()
      ..addOval(
        Rect.fromCenter(
          center: Offset(x, y),
          width: rx * 2,
          height: (ry ?? rx) * 2,
        ),
      );

    /// A star with four points and sides that curve in.
    Path star(double x, double y, double radius) {
      final near = radius * 0.16;
      return Path()
        ..moveTo(x, y - radius)
        ..quadraticBezierTo(x + near, y - near, x + radius, y)
        ..quadraticBezierTo(x + near, y + near, x, y + radius)
        ..quadraticBezierTo(x - near, y + near, x - radius, y)
        ..quadraticBezierTo(x - near, y - near, x, y - radius)
        ..close();
    }

    switch (glyph) {
      // These four are solid in every set of icons.
      case Glyph.play:
        canvas.drawPath(points([7, 4, 20, 12, 7, 20], round: 2.2), solid);
      case Glyph.pause:
        canvas
          ..drawRRect(
            RRect.fromLTRBR(6, 4.5, 10, 19.5, const Radius.circular(1.6)),
            solid,
          )
          ..drawRRect(
            RRect.fromLTRBR(14, 4.5, 18, 19.5, const Radius.circular(1.6)),
            solid,
          );
      case Glyph.replay:
        canvas
          ..drawPath(points([12, 5.5, 2.5, 12, 12, 18.5], round: 1.8), solid)
          ..drawPath(points([21, 5.5, 11.5, 12, 21, 18.5], round: 1.8), solid);
      case Glyph.forward:
        canvas
          ..drawPath(points([3, 5.5, 12.5, 12, 3, 18.5], round: 1.8), solid)
          ..drawPath(points([12, 5.5, 21.5, 12, 12, 18.5], round: 1.8), solid);
      case Glyph.home:
        body(
          points([
            12,
            3.2,
            20.2,
            10,
            20.2,
            20.4,
            3.8,
            20.4,
            3.8,
            10,
          ], round: 2.4),
          detail: Path()
            ..moveTo(9.4, 16.4)
            ..quadraticBezierTo(12, 18, 14.6, 16.4),
        );
      case Glyph.person:
        body(oval(12, 7.9, 4));
        body(
          Path()
            ..moveTo(4.6, 18.6)
            ..cubicTo(5.2, 15.8, 8.2, 14.6, 12, 14.6)
            ..cubicTo(15.8, 14.6, 18.8, 15.8, 19.4, 18.6)
            ..cubicTo(19.6, 19.8, 18.8, 20.6, 17.6, 20.6)
            ..lineTo(6.4, 20.6)
            ..cubicTo(5.2, 20.6, 4.4, 19.8, 4.6, 18.6)
            ..close(),
        );
      case Glyph.people:
        // The one behind is only an outline.
        canvas
          ..drawPath(
            Path()
              ..moveTo(15.6, 4.9)
              ..cubicTo(17.6, 5, 19, 6.4, 19, 8.2)
              ..cubicTo(19, 10, 17.6, 11.4, 15.6, 11.5),
            line,
          )
          ..drawPath(
            Path()
              ..moveTo(18, 14.7)
              ..cubicTo(20.2, 15.2, 21.6, 16.7, 21.8, 18.9),
            line,
          );
        body(oval(9, 8.2, 3.5));
        body(
          Path()
            ..moveTo(2.4, 18.4)
            ..cubicTo(2.9, 15.9, 5.5, 14.7, 9, 14.7)
            ..cubicTo(12.5, 14.7, 15.1, 15.9, 15.6, 18.4)
            ..cubicTo(15.8, 19.5, 15.1, 20.2, 14, 20.2)
            ..lineTo(4, 20.2)
            ..cubicTo(2.9, 20.2, 2.2, 19.5, 2.4, 18.4)
            ..close(),
        );
      case Glyph.search:
        canvas
          ..drawPath(oval(10.6, 10.6, 6.8), soft)
          ..drawPath(oval(10.6, 10.6, 6.8), line)
          ..drawLine(const Offset(15.7, 15.7), const Offset(20.4, 20.4), line);
      case Glyph.chat:
        body(
          Path()
            ..moveTo(12, 3.6)
            ..cubicTo(17.2, 3.6, 21.2, 6.9, 21.2, 11.4)
            ..cubicTo(21.2, 15.9, 17.2, 19.2, 12, 19.2)
            ..cubicTo(10.9, 19.2, 9.9, 19.1, 8.9, 18.8)
            ..cubicTo(7.6, 19.9, 6, 20.6, 4.3, 20.7)
            ..cubicTo(5.1, 19.7, 5.5, 18.5, 5.5, 17.2)
            ..cubicTo(3.8, 15.8, 2.8, 13.8, 2.8, 11.4)
            ..cubicTo(2.8, 6.9, 6.8, 3.6, 12, 3.6)
            ..close(),
          detail: Path()
            ..moveTo(8.2, 9.9)
            ..lineTo(15.8, 9.9)
            ..moveTo(8.2, 13.3)
            ..lineTo(12.8, 13.3),
        );
      case Glyph.send:
        body(
          points([3.4, 4, 21.4, 12, 3.4, 20, 6, 12], round: 1.6),
          detail: Path()
            ..moveTo(6.4, 12)
            ..lineTo(12, 12),
        );
      case Glyph.heart:
        body(
          Path()
            ..moveTo(12, 20.3)
            ..cubicTo(8.6, 18.2, 2.9, 14.2, 2.9, 9)
            ..cubicTo(2.9, 6, 5.1, 3.9, 7.8, 3.9)
            ..cubicTo(9.6, 3.9, 11.1, 4.8, 12, 6.3)
            ..cubicTo(12.9, 4.8, 14.4, 3.9, 16.2, 3.9)
            ..cubicTo(18.9, 3.9, 21.1, 6, 21.1, 9)
            ..cubicTo(21.1, 14.2, 15.4, 18.2, 12, 20.3)
            ..close(),
          // A glint.
          detail: Path()
            ..moveTo(6.1, 9.4)
            ..cubicTo(6.1, 8, 6.9, 7.2, 8, 7.1),
        );
      case Glyph.back:
        canvas
          ..drawLine(const Offset(19.5, 12), const Offset(5, 12), line)
          ..drawPath(
            points([11, 5.8, 4.8, 12, 11, 18.2], round: 0.8, close: false),
            line,
          );
      case Glyph.more:
        for (final y in [5.2, 12.0, 18.8]) {
          canvas.drawPath(oval(12, y, 1.7), solid);
        }
      case Glyph.music:
        // Two notes under one beam.
        canvas.drawPath(
          Path()
            ..moveTo(9.2, 17.6)
            ..lineTo(9.2, 6.7)
            ..quadraticBezierTo(9.2, 5.6, 10.3, 5.4)
            ..lineTo(18.9, 3.7)
            ..quadraticBezierTo(20.2, 3.5, 20.2, 4.8)
            ..lineTo(20.2, 15.4),
          line,
        );
        canvas.drawPath(
          points([9.2, 5.6, 20.2, 3.4, 20.2, 7.7, 9.2, 9.9], round: 0.8),
          filled ? solid : soft,
        );
        canvas.drawLine(const Offset(9.2, 9.9), const Offset(20.2, 7.7), line);
        body(oval(6.3, 17.6, 2.9, 2.6));
        body(oval(17.3, 15.4, 2.9, 2.6));
      case Glyph.mic:
        body(
          Path()..addRRect(
            RRect.fromLTRBR(8.6, 2.9, 15.4, 14, const Radius.circular(3.4)),
          ),
        );
        canvas
          ..drawPath(
            Path()
              ..moveTo(5, 11.2)
              ..cubicTo(5, 15.2, 8.1, 17.7, 12, 17.7)
              ..cubicTo(15.9, 17.7, 19, 15.2, 19, 11.2),
            line,
          )
          ..drawLine(const Offset(12, 17.7), const Offset(12, 21), line)
          ..drawLine(const Offset(9, 21), const Offset(15, 21), line);
      case Glyph.edit:
        body(
          points([
            3.8,
            20.2,
            4.8,
            15.4,
            15.8,
            4.4,
            19.6,
            8.2,
            8.6,
            19.2,
          ], round: 1.1),
          detail: Path()
            ..moveTo(13.4, 6.8)
            ..lineTo(17.2, 10.6),
        );
      case Glyph.share:
        canvas.drawPath(
          Path()
            ..moveTo(8.6, 10.7)
            ..lineTo(15.4, 6.9)
            ..moveTo(8.6, 13.3)
            ..lineTo(15.4, 17.1),
          line,
        );
        body(oval(17.8, 5.6, 2.7));
        body(oval(6.2, 12, 2.7));
        body(oval(17.8, 18.4, 2.7));
      case Glyph.palette:
        body(
          Path()
            ..moveTo(12, 3.2)
            ..cubicTo(17, 3.2, 21, 6.7, 21, 11.2)
            ..cubicTo(21, 14, 18.9, 15.6, 16.4, 15.6)
            ..lineTo(14.8, 15.6)
            ..cubicTo(13.4, 15.6, 12.7, 17, 13.4, 18.2)
            ..cubicTo(14.1, 19.4, 13.3, 20.8, 12, 20.8)
            ..cubicTo(7, 20.8, 3, 16.9, 3, 12)
            ..cubicTo(3, 7.1, 7, 3.2, 12, 3.2)
            ..close(),
          detail: Path()
            ..moveTo(7.4, 12.4)
            ..lineTo(7.4, 12.41)
            ..moveTo(9.5, 8.1)
            ..lineTo(9.5, 8.11)
            ..moveTo(14.4, 7.8)
            ..lineTo(14.4, 7.81),
        );
      case Glyph.save:
        body(
          points([
            5.6,
            3.4,
            18.4,
            3.4,
            18.4,
            20.8,
            12,
            16.4,
            5.6,
            20.8,
          ], round: 1.8),
        );
      case Glyph.sparkle:
        body(star(10, 13.2, 8));
        canvas.drawPath(star(18.9, 5.3, 3.4), solid);
      case Glyph.book:
        body(
          Path()
            ..moveTo(12, 6.4)
            ..cubicTo(9.8, 4.7, 7.2, 4, 4.4, 4.1)
            ..quadraticBezierTo(2.9, 4.2, 2.9, 5.6)
            ..lineTo(2.9, 16.6)
            ..quadraticBezierTo(2.9, 18, 4.4, 18)
            ..cubicTo(7.2, 17.9, 9.8, 18.5, 12, 20.2)
            ..cubicTo(14.2, 18.5, 16.8, 17.9, 19.6, 18)
            ..quadraticBezierTo(21.1, 18, 21.1, 16.6)
            ..lineTo(21.1, 5.6)
            ..quadraticBezierTo(21.1, 4.2, 19.6, 4.1)
            ..cubicTo(16.8, 4, 14.2, 4.7, 12, 6.4)
            ..close(),
          detail: Path()
            ..moveTo(12, 6.8)
            ..lineTo(12, 19.6),
        );
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter oldDelegate) =>
      oldDelegate.glyph != glyph ||
      oldDelegate.color != color ||
      oldDelegate.filled != filled;
}
