// Ported from GlassIconButton.kt.
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../model/glass_appearance.dart';
import '../model/glass_shape.dart';
import '../motion/glass_press.dart';
import '../motion/press_shape.dart';
import '../widgets/glass_group.dart';
import 'glass_sizes.dart';
import 'shared/component_geometry.dart';
import 'shared/glass_focus.dart';
import 'shared/glass_piece.dart';

/// A round glass button with an icon.
///
/// Pressed, it squares off a little and grows about its center. The growth is
/// drawn and not laid out, so nothing around it moves.
class GlassIconButton extends StatefulWidget {
  /// Creates an icon button.
  const GlassIconButton({
    super.key,
    required this.onPressed,
    required this.icon,
    required this.label,
    required this.containerColor,
    required this.contentColor,
    this.size = GlassButtonSize.medium,
    this.width = GlassIconButtonWidth.standard,
    this.tintAlpha = 0.75,
    this.appearance,
  });

  /// Called for each tap.
  ///
  /// Null turns it off.
  final VoidCallback? onPressed;

  /// The icon. It takes its color and size from the button.
  final Widget icon;

  /// What a screen reader says.
  final String label;

  /// Tints the glass. A clear color leaves it clear.
  final Color containerColor;

  /// The color of [icon].
  final Color contentColor;

  /// The height and the icon's size.
  final GlassButtonSize size;

  /// How wide the button is for its height.
  final GlassIconButtonWidth width;

  /// The strength of [containerColor], from 0 (clear) to 1 (solid).
  final double tintAlpha;

  /// The look of the glass. Suits [size] if not given.
  final GlassAppearance? appearance;

  @override
  State<GlassIconButton> createState() => _GlassIconButtonState();
}

class _GlassIconButtonState extends State<GlassIconButton>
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

  GlassShapeSpec _spec() {
    final height = widget.size.height;
    final scale = PressShape.scale(_press.press.value);
    // The glass scales its corners with its size. Undo that, to land on
    // exactly the pressed corner.
    final corner =
        mix(height / 2, PressShape.corner(height), _press.morph.value) / scale;
    return GlassShapeSpec(
      corners: GlassCorners.all(corner),
      tint: glassTint(widget.containerColor, widget.tintAlpha),
      scale: scale,
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    return GlassUsable(
      when: widget.onPressed != null,
      child: GlassGroup(
        appearance: widget.appearance ?? size.appearance,
        child: SizedBox(
          width: size.iconButtonWidth(widget.width),
          height: size.height,
          child: GlassPressable(
            press: _press,
            onTap: () => widget.onPressed?.call(),
            semantics: SemanticsProperties(button: true, label: widget.label),
            child: GlassShape(
              spec: _spec,
              listenable: _motion,
              child: Center(
                child: GlassContentFade(
                  listenable: _press.press,
                  opacity: () => 1,
                  scale: () => PressShape.scale(_press.press.value),
                  child: SizedBox.square(
                    dimension: size.iconButtonIconSize,
                    child: GlassContentColor(
                      color: () => widget.contentColor,
                      iconSize: size.iconButtonIconSize,
                      child: widget.icon,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
