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

/// A glass pill with a label, and an icon if you give it one.
///
/// Pressed, it squares off a little and grows about its center. The growth is
/// drawn and not laid out, so nothing around it moves. For an icon alone, use
/// `GlassIconButton`.
class GlassButton extends StatefulWidget {
  /// Creates a button as wide as its content, or as wide as it is told to be.
  const GlassButton({
    super.key,
    required this.onPressed,
    required this.child,
    required this.containerColor,
    required this.contentColor,
    this.icon,
    this.size = GlassButtonSize.medium,
    this.tintAlpha = 0.75,
    this.appearance,
  });

  /// Called for each tap.
  ///
  /// Null turns it off.
  final VoidCallback? onPressed;

  /// The label, usually a [Text]. It takes its color and style from the
  /// button.
  final Widget child;

  /// Tints the glass. A clear color leaves it clear.
  final Color containerColor;

  /// The color of [child] and [icon].
  final Color contentColor;

  /// Goes before [child].
  final Widget? icon;

  /// The height, padding and label size.
  final GlassButtonSize size;

  /// The strength of [containerColor], from 0 (clear) to 1 (solid).
  final double tintAlpha;

  /// The look of the glass. Suits [size] if not given.
  final GlassAppearance? appearance;

  @override
  State<GlassButton> createState() => _GlassButtonState();
}

class _GlassButtonState extends State<GlassButton>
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

  // The height of the glass, from the last build.
  late double _height;

  GlassShapeSpec _spec() {
    final height = _height;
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
    _height = size.heightFor(MediaQuery.textScalerOf(context));
    final icon = widget.icon;
    return GlassUsable(
      when: widget.onPressed != null,
      child: GlassGroup(
        appearance:
            widget.appearance ?? kGlassButtonAppearance.sizedFor(_height),
        child: SizedBox(
          height: _height,
          child: GlassPressable(
            press: _press,
            onTap: () => widget.onPressed?.call(),
            semantics: const SemanticsProperties(button: true),
            child: GlassShape(
              spec: _spec,
              listenable: _motion,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: size.leadingStartPadding,
                ),
                child: Center(
                  widthFactor: 1,
                  child: GlassContentFade(
                    listenable: _press.press,
                    opacity: () => 1,
                    scale: () => PressShape.scale(_press.press.value),
                    child: GlassContentColor(
                      listenable: _press.press,
                      color: () => widget.contentColor,
                      textStyle: size.labelStyle,
                      iconSize: size.leadingIconSize,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: size.iconLabelSpacing,
                        children: [
                          ?icon,
                          Flexible(child: widget.child),
                        ],
                      ),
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
