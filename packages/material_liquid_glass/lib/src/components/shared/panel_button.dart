// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../motion/glass_press.dart';
import '../../motion/press_shape.dart';
import '../glass_sizes.dart';
import 'component_geometry.dart';
import 'glass_piece.dart';
import 'text_growth.dart';

/// A painted button for a pane of glass, so that the pane stays the only thing
/// that bends what is behind it.
class PanelButton extends StatefulWidget {
  const PanelButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.fill,
    this.content,
    this.autofocus = false,
  });

  final String label;
  final VoidCallback onPressed;

  /// A color of its own. If not given, it is a little of that of the text.
  final Color? fill;
  final Color? content;
  final bool autofocus;

  static const TextStyle style = kGlassItemLabelStyle;
  static const double minHeight = 48;
  static const double padding = 16;

  static double heightFor(TextScaler scaler) =>
      minHeight + textGrowth(style, scaler);

  @override
  State<PanelButton> createState() => _PanelButtonState();
}

class _PanelButtonState extends State<PanelButton>
    with TickerProviderStateMixin {
  late final GlassPress _press = GlassPress(
    this,
    pressSpring: GlassStandardMotion.slowSpatial,
    shoveSpring: GlassStandardMotion.shove,
    morphSpring: GlassStandardMotion.fastSpatial,
  );
  late final Listenable _motion = _press.listenable;

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = Text(
      widget.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
    );
    return SizedBox(
      height: PanelButton.heightFor(MediaQuery.textScalerOf(context)),
      child: GlassPressable(
        press: _press,
        onTap: widget.onPressed,
        semantics: const SemanticsProperties(button: true),
        child: GlassInkBuilder(
          builder: (context, _, content, _) => CustomPaint(
            painter: _ButtonPainter(
              _press,
              _motion,
              widget.fill,
              content(DefaultTextStyle.of(context).style.color!),
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PanelButton.padding,
                ),
                child: switch (widget.content) {
                  final color? => GlassContentColor(
                    color: () => color,
                    own: true,
                    textStyle: PanelButton.style,
                    child: label,
                  ),
                  null => DefaultTextStyle.merge(
                    style: PanelButton.style,
                    child: label,
                  ),
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ButtonPainter extends CustomPainter {
  _ButtonPainter(this.press, Listenable motion, this.fill, this.content)
    : super(repaint: motion);

  final GlassPress press;
  final Color? fill;
  final Color content;

  @override
  void paint(Canvas canvas, Size size) {
    final pressed = unit(press.press.value);
    final box = RRect.fromRectAndRadius(
      // Full width in its row, so it squares off and lights up, but doesn't
      // grow.
      Offset.zero & size,
      Radius.circular(
        mix(size.height / 2, PressShape.corner(size.height), press.morph.value),
      ),
    );
    canvas.drawRRect(
      box,
      Paint()
        ..color = fill == null
            ? content.withValues(alpha: 0.1 + 0.12 * pressed)
            : Color.lerp(fill, const Color(0xFFFFFFFF), 0.14 * pressed)!,
    );
    canvas.drawRRect(
      box.deflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0x2EFFFFFF),
    );
  }

  @override
  bool shouldRepaint(_ButtonPainter oldDelegate) =>
      oldDelegate.fill != fill || oldDelegate.content != content;
}
