import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../model/glass_appearance.dart';
import '../model/glass_shape.dart';
import '../motion/glass_press.dart';
import '../motion/glass_spring.dart';
import '../motion/press_shape.dart';
import '../widgets/glass_group.dart';
import 'shared/component_geometry.dart';
import 'shared/glass_piece.dart';

/// The colors of a [GlassSlider]. Each one tints glass.
@immutable
class GlassSliderColors {
  /// Creates a set of slider colors.
  const GlassSliderColors({
    required this.active,
    required this.inactive,
    required this.handle,
  });

  /// Tints the track before the handle.
  final Color active;

  /// Tints the track after the handle.
  final Color inactive;

  /// Tints the handle.
  final Color handle;
}

/// The sizes a [GlassSlider] is built from.
abstract final class GlassSliderDefaults {
  /// The height of the whole slider, all of which takes touches.
  static const double height = 48;

  /// The height of the track.
  static const double trackHeight = 24;

  /// The width of the handle.
  static const double handleWidth = 16;

  /// The height of the handle.
  static const double handleHeight = 44;

  /// The space between the handle and the track on either side.
  static const double gap = 6;

  /// The track's corners next to the handle.
  static const double innerCorner = 6;

  /// How far the pieces melt into each other while the handle is held.
  static const double heldMergeRadius = 28;

  /// The width where the parent sets no limit.
  static const double unboundedWidth = 240;

  /// The part of the range a screen reader's step moves.
  static const double semanticStep = 0.1;

  /// The look of the glass, if none is given.
  static final GlassAppearance appearance = const GlassAppearance().sizedFor(
    trackHeight,
  );

  /// The pieces of a slider [width] wide at [fraction] of its range: the
  /// track before the handle, the track after it, and the handle.
  static List<Rect> pieces(double width, double fraction) {
    const top = (height - trackHeight) / 2;
    final travel = math.max(0.0, width - handleWidth);
    final left = unit(fraction) * travel;
    final after = left + handleWidth + gap;
    return [
      Rect.fromLTWH(0, top, math.max(0, left - gap), trackHeight),
      Rect.fromLTWH(after, top, math.max(0, width - after), trackHeight),
      Rect.fromLTWH(
        left,
        (height - handleHeight) / 2,
        handleWidth,
        handleHeight,
      ),
    ];
  }
}

/// A glass track cut in two by a glass handle.
///
/// While held, the handle melts into the track on both sides. Let go, and the
/// three pieces pinch off again. Tap anywhere on it, or drag.
///
/// It is as wide as its parent allows.
class GlassSlider extends StatefulWidget {
  /// Creates a slider. The caller keeps [value] and changes it in [onChanged].
  const GlassSlider({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    required this.colors,
    this.min = 0,
    this.max = 1,
    this.onChangeEnd,
    this.tintAlpha = 0.75,
    this.appearance,
  }) : assert(min < max, 'min has to be less than max.');

  /// The current value. Anything outside [min] and [max] shows at the nearer
  /// end.
  final double value;

  /// Called with each new value during a drag, and once for a tap.
  final ValueChanged<double> onChanged;

  /// What a screen reader says.
  final String label;

  /// The colors of the track and the handle.
  final GlassSliderColors colors;

  /// The value at the start.
  final double min;

  /// The value at the end.
  final double max;

  /// Called with the last value when a tap or a drag ends. For work that is
  /// too slow to do on every change, such as seeking.
  final ValueChanged<double>? onChangeEnd;

  /// The strength of the tints, from 0 (clear) to 1 (solid).
  final double tintAlpha;

  /// The look of the glass. [GlassSliderDefaults.appearance] if not given.
  final GlassAppearance? appearance;

  @override
  State<GlassSlider> createState() => _GlassSliderState();
}

class _GlassSliderState extends State<GlassSlider>
    with TickerProviderStateMixin {
  late final SpringValue _spot = SpringValue(this, _fraction);
  late final GlassPress _press = GlassPress(this);
  late final Listenable _motion = Listenable.merge([_spot, _press.listenable]);
  bool _dragging = false;
  double _last = 0;

  double get _fraction =>
      unit((widget.value - widget.min) / (widget.max - widget.min));

  double _valueAt(double fraction) =>
      mix(widget.min, widget.max, unit(fraction));

  @override
  void didUpdateWidget(GlassSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    final fraction = _fraction;
    if (fraction == _spot.target) return;
    // Under a finger it follows exactly. A tap or the caller glides it.
    if (_dragging) {
      _spot.jumpTo(fraction);
    } else {
      glideTo(context, _spot, fraction, GlassStandardMotion.fastSpatial);
    }
  }

  @override
  void dispose() {
    _spot.dispose();
    _press.dispose();
    super.dispose();
  }

  void _moveTo(Offset finger) {
    final width = context.size!.width;
    const handle = GlassSliderDefaults.handleWidth;
    final x = Directionality.of(context) == TextDirection.ltr
        ? finger.dx
        : width - finger.dx;
    _last = _valueAt((x - handle / 2) / math.max(1, width - handle));
    widget.onChanged(_last);
  }

  void _release() {
    _press.up();
    _dragging = false;
    widget.onChangeEnd?.call(_last);
  }

  void _step(double direction) {
    final value = _valueAt(
      _fraction + direction * GlassSliderDefaults.semanticStep,
    );
    widget.onChanged(value);
    widget.onChangeEnd?.call(value);
  }

  String _percent(double fraction) => '${(unit(fraction) * 100).round()}%';

  GlassShapeSpec _spec(Color color, GlassCorners corners, {double scale = 1}) {
    return GlassShapeSpec(
      corners: corners,
      tint: glassTint(color, widget.tintAlpha),
      scale: scale,
      mergeRadius:
          GlassSliderDefaults.heldMergeRadius * unit(_press.press.value),
    );
  }

  @override
  Widget build(BuildContext context) {
    const step = GlassSliderDefaults.semanticStep;
    const outer = GlassSliderDefaults.trackHeight / 2;
    const inner = GlassSliderDefaults.innerCorner;
    final colors = widget.colors;
    return Semantics(
      container: true,
      slider: true,
      label: widget.label,
      value: _percent(_fraction),
      increasedValue: _percent(_fraction + step),
      decreasedValue: _percent(_fraction - step),
      onIncrease: () => _step(1),
      onDecrease: () => _step(-1),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: (_) => _press.down(),
        onTapUp: (details) {
          _moveTo(details.localPosition);
          _release();
        },
        onTapCancel: () {
          // A drag that takes over from the tap keeps the press.
          if (!_dragging) _press.up();
        },
        onHorizontalDragStart: (details) {
          _dragging = true;
          _press.down();
          _moveTo(details.localPosition);
        },
        onHorizontalDragUpdate: (details) => _moveTo(details.localPosition),
        onHorizontalDragEnd: (_) => _release(),
        onHorizontalDragCancel: () {
          if (_dragging) _release();
        },
        child: GlassGroup(
          appearance: widget.appearance ?? GlassSliderDefaults.appearance,
          child: SpringLayout(
            motion: _motion,
            arrange: (constraints, _) {
              final width = constraints.hasBoundedWidth
                  ? constraints.maxWidth
                  : GlassSliderDefaults.unboundedWidth;
              return PieceArrangement(
                Size(width, GlassSliderDefaults.height),
                GlassSliderDefaults.pieces(width, _spot.value),
              );
            },
            children: [
              GlassShape(
                listenable: _motion,
                spec: () => _spec(
                  colors.active,
                  const GlassCorners(
                    topStart: outer,
                    bottomStart: outer,
                    topEnd: inner,
                    bottomEnd: inner,
                  ),
                ),
              ),
              GlassShape(
                listenable: _motion,
                spec: () => _spec(
                  colors.inactive,
                  const GlassCorners(
                    topStart: inner,
                    bottomStart: inner,
                    topEnd: outer,
                    bottomEnd: outer,
                  ),
                ),
              ),
              GlassShape(
                listenable: _motion,
                spec: () => _spec(
                  colors.handle,
                  const GlassCorners.all(GlassSliderDefaults.handleWidth / 2),
                  scale: PressShape.scale(_press.press.value),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
