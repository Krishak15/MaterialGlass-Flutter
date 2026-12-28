import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../model/glass_appearance.dart';
import '../model/glass_shape.dart';
import '../motion/glass_press.dart';
import '../motion/glass_spring.dart';
import '../widgets/glass_group.dart';
import '../widgets/glass_ink.dart';
import 'glass_floating_toolbar.dart';
import 'shared/component_geometry.dart';
import 'shared/glass_focus.dart';
import 'shared/glass_piece.dart';

/// The colors of a [GlassSwitch].
@immutable
class GlassSwitchColors {
  /// Creates a set of switch colors.
  const GlassSwitchColors({
    required this.track,
    required this.thumb,
    required this.checkedTrack,
    required this.checkedThumb,
  });

  /// Tints the track while off.
  final Color track;

  /// The solid thumb while off. Not glass.
  final Color thumb;

  /// Tints the track while on.
  final Color checkedTrack;

  /// The solid thumb while on. Not glass.
  final Color checkedThumb;
}

/// The sizes a [GlassSwitch] is built from, as in Material 3.
abstract final class GlassSwitchDefaults {
  /// The width of the track.
  static const double width = 52;

  /// The height of the track.
  static const double height = 32;

  /// The height that takes touches.
  static const double touchHeight = 48;

  /// The thumb's radius while off.
  static const double thumbRadius = 8;

  /// The thumb's radius while on.
  static const double checkedThumbRadius = 12;

  /// The thumb's radius under a finger.
  static const double pressedThumbRadius = 14;

  /// How much thinner the thumb gets at full stretch, from 0 to 1.
  static const double squeeze = 0.3;

  /// The look of the glass, if none is given.
  static final GlassAppearance appearance = const GlassAppearance().sizedFor(
    height,
  );
}

/// A glass track with a thumb that stretches from one end to the other.
///
/// The thumb's front edge moves faster than its back edge, so it pulls like a
/// drop and then catches up. Tap it, or drag across it.
class GlassSwitch extends StatefulWidget {
  /// Creates a switch. The caller keeps [value] and changes it in [onChanged].
  const GlassSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    required this.colors,
    this.tintAlpha = 0.75,
    this.appearance,
  });

  /// Whether the switch is on.
  final bool value;

  /// Called with the value the user asks for.
  ///
  /// Null turns it off.
  final ValueChanged<bool>? onChanged;

  /// What a screen reader says.
  final String label;

  /// The colors of the track and the thumb.
  final GlassSwitchColors colors;

  /// The strength of the track's tint, from 0 (clear) to 1 (solid).
  final double tintAlpha;

  /// The look of the glass. [GlassSwitchDefaults.appearance] if not given.
  final GlassAppearance? appearance;

  @override
  State<GlassSwitch> createState() => _GlassSwitchState();
}

class _GlassSwitchState extends State<GlassSwitch>
    with TickerProviderStateMixin {
  // The thumb's two edges, from 0 (off) to 1 (on).
  late final SpringValue _start = SpringValue(this, widget.value ? 1 : 0);
  late final SpringValue _end = SpringValue(this, widget.value ? 1 : 0);
  late final GlassPress _press = GlassPress(
    this,
    pressSpring: GlassStandardMotion.fastSpatial,
  );
  late final Listenable _motion = Listenable.merge([
    _start,
    _end,
    _press.press,
  ]);

  @override
  void didUpdateWidget(GlassSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value == widget.value) return;
    final on = widget.value;
    const front = GlassFloatingToolbarDefaults.selectionLeading;
    const back = GlassFloatingToolbarDefaults.selectionTrailing;
    glideTo(context, _start, on ? 1 : 0, on ? back : front);
    glideTo(context, _end, on ? 1 : 0, on ? front : back);
  }

  @override
  void dispose() {
    _start.dispose();
    _end.dispose();
    _press.dispose();
    super.dispose();
  }

  double get _on => unit((_start.value + _end.value) / 2);

  GlassInk? _ink;

  /// Whether the color of a switch that is on comes from the backdrop.
  bool get _takesColor => _ink?.style.takesColor ?? false;

  GlassShapeSpec _spec() {
    final colors = widget.colors;
    return GlassShapeSpec(
      corners: const GlassCorners.all(GlassSwitchDefaults.height / 2),
      tint: glassTint(
        Color.lerp(colors.track, colors.checkedTrack, _on)!,
        widget.tintAlpha,
      ),
      accent: _on,
      // Or a light thumb can't be seen on clear glass over something light. With a
      // color from the backdrop, more would look as if it were on.
      emphasis: (1 - _on) * (_takesColor ? 0.3 : 1),
    );
  }

  // What the drag last asked for. Several touches can land in one frame,
  // before the caller's answer is built.
  late bool _asked;

  void _drag(Offset finger) {
    final ltr = Directionality.of(context) == TextDirection.ltr;
    final right = finger.dx > GlassSwitchDefaults.width / 2;
    if ((right == ltr) == _asked) return;
    _asked = !_asked;
    widget.onChanged?.call(_asked);
  }

  @override
  Widget build(BuildContext context) {
    return GlassUsable(
      when: widget.onChanged != null,
      child: GlassGroup(
        appearance: widget.appearance ?? GlassSwitchDefaults.appearance,
        child: GestureDetector(
          excludeFromSemantics: true,
          onHorizontalDragStart: (details) {
            _asked = widget.value;
            _drag(details.localPosition);
          },
          onHorizontalDragUpdate: (details) => _drag(details.localPosition),
          child: GlassPressable(
            press: _press,
            onTap: () => widget.onChanged?.call(!widget.value),
            semantics: SemanticsProperties(
              toggled: widget.value,
              label: widget.label,
            ),
            child: SizedBox(
              width: GlassSwitchDefaults.width,
              height: GlassSwitchDefaults.touchHeight,
              child: Center(
                child: GlassShape(
                  spec: _spec,
                  listenable: _motion,
                  child: GlassInkBuilder(
                    builder: (context, _, _, solid) {
                      _ink = GlassInkScope.of(context);
                      final checked = widget.colors.checkedThumb;
                      return CustomPaint(
                        size: const Size(
                          GlassSwitchDefaults.width,
                          GlassSwitchDefaults.height,
                        ),
                        painter: _ThumbPainter(
                          this,
                          solid(widget.colors.thumb),
                          _takesColor
                              ? _ink!.content(checked, accent: 1)
                              : solid(checked),
                          Directionality.of(context) == TextDirection.rtl,
                        ),
                      );
                    },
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

class _ThumbPainter extends CustomPainter {
  _ThumbPainter(this.state, this.thumb, this.checkedThumb, this.flipped)
    : super(repaint: state._motion);

  final _GlassSwitchState state;
  final Color thumb;
  final Color checkedThumb;
  final bool flipped;

  @override
  void paint(Canvas canvas, Size size) {
    final start = state._start.value;
    final end = state._end.value;
    final radius = mix(
      mix(
        GlassSwitchDefaults.thumbRadius,
        GlassSwitchDefaults.checkedThumbRadius,
        state._on,
      ),
      GlassSwitchDefaults.pressedThumbRadius,
      unit(state._press.press.value),
    );
    final half = size.height / 2;
    final travel = size.width - size.height;
    final tall =
        radius * (1 - GlassSwitchDefaults.squeeze * unit((end - start).abs()));
    if (flipped) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    canvas.drawRRect(
      RRect.fromLTRBR(
        half + travel * math.min(start, end) - radius,
        half - tall,
        half + travel * math.max(start, end) + radius,
        half + tall,
        Radius.circular(tall),
      ),
      Paint()..color = Color.lerp(thumb, checkedThumb, state._on)!,
    );
  }

  @override
  bool shouldRepaint(_ThumbPainter oldDelegate) =>
      oldDelegate.thumb != thumb ||
      oldDelegate.checkedThumb != checkedThumb ||
      oldDelegate.flipped != flipped;
}
