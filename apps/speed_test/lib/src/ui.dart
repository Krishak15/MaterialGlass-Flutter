import 'package:flutter/widgets.dart';

const Color kInk = Color(0xFF1B1B1F);
const Color kPaper = Color(0xFFF6F5FA);
const Color kAccent = Color(0xFF3F6FD8);

const TextStyle kBody = TextStyle(
  color: kInk,
  fontSize: 15,
  height: 1.4,
  decoration: TextDecoration.none,
  fontWeight: FontWeight.w400,
);

class PlainButton extends StatelessWidget {
  const PlainButton(this.label, {super.key, required this.onTap, this.on = true});

  final String label;
  final VoidCallback onTap;
  final bool on;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: on ? kAccent : const Color(0xFFDDE1EE),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: kBody.copyWith(
              color: on ? const Color(0xFFFFFFFF) : kInk,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

enum Glyph { play, pause, replay, forward }

/// Icons drawn by hand, so the test needs no icon font.
class GlyphIcon extends StatelessWidget {
  const GlyphIcon(this.glyph, {super.key, this.size = 32});

  final Glyph glyph;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _GlyphPainter(glyph));
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph);

  final Glyph glyph;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = kInk;
    canvas.scale(size.width / 24);
    void triangle(double x, double direction) {
      canvas.drawPath(
        Path()
          ..moveTo(x, 5)
          ..lineTo(x + 9 * direction, 12)
          ..lineTo(x, 19)
          ..close(),
        paint,
      );
    }

    switch (glyph) {
      case Glyph.play:
        canvas.drawPath(
          Path()
            ..moveTo(7, 4)
            ..lineTo(20, 12)
            ..lineTo(7, 20)
            ..close(),
          paint,
        );
      case Glyph.pause:
        canvas
          ..drawRect(const Rect.fromLTWH(6, 5, 4, 14), paint)
          ..drawRect(const Rect.fromLTWH(14, 5, 4, 14), paint);
      case Glyph.replay:
        triangle(12, -1);
        triangle(21, -1);
      case Glyph.forward:
        triangle(3, 1);
        triangle(12, 1);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter oldDelegate) => oldDelegate.glyph != glyph;
}
