import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../model/glass_appearance.dart';
import '../model/glass_shape.dart';
import '../motion/glass_press.dart';
import '../motion/glass_spring.dart';
import '../motion/press_shape.dart';
import '../widgets/glass_group.dart';
import '../widgets/glass_ink.dart';
import 'shared/component_geometry.dart';
import 'shared/glass_focus.dart';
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

  /// The most the slider stretches when it is pulled past an end. It paints
  /// this far outside its box, so leave some room on both sides.
  static const double maxStretch = 12;

  /// The most the handle trails behind while it moves fast.
  static const double maxTrail = 10;

  /// How much flatter the pieces get at full stretch, from 0 to 1.
  static const double squeeze = 0.2;

  /// The speed a finger has to leave with to throw the handle, in logical
  /// pixels per second. Anything slower stays where it was let go.
  static const double throwVelocity = 300;

  /// How far a throw carries, in seconds at the speed it starts with.
  static const double throwReach = 0.1;

  /// Carries a thrown handle, and brings a stretched slider back.
  static const GlassSpring settleSpring = GlassSpring(
    damping: 1,
    stiffness: 400,
  );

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
  ///
  /// [stretch] is how far it is pulled past its end, or past its start if
  /// negative. [trail] is how far the handle reaches back while it moves
  /// toward the end, or forward if negative.
  static List<Rect> pieces(
    double width,
    double fraction, {
    double stretch = 0,
    double trail = 0,
  }) {
    final flat = 1 - squeeze * unit(stretch.abs() / maxStretch);
    final travel = math.max(0.0, width - handleWidth);
    final left = unit(fraction) * travel + stretch;
    final start = left - math.max(0, trail);
    final end = left + handleWidth - math.min(0, trail);
    Rect piece(double from, double to, double tall) {
      return Rect.fromLTWH(
        from,
        (height - tall) / 2,
        math.max(0, to - from),
        tall,
      );
    }

    // Shorter than it is tall, a track is a drop that shrinks to nothing.
    Rect track(double from, double to) =>
        piece(from, to, math.min(trackHeight * flat, math.max(0, to - from)));
    return [
      track(0, start - gap),
      track(end + gap, width),
      piece(
        start,
        end,
        handleHeight * flat * (1 - squeeze * unit(trail.abs() / maxTrail)),
      ),
    ];
  }

  /// [distance] with ever less give, up to [most]. It starts at about half.
  static double _give(double distance, double most) {
    final soft = most * (1 - math.exp(-distance.abs() / (1.8 * most)));
    return distance < 0 ? -soft : soft;
  }
}

/// A glass track cut in two by a glass handle.
///
/// While held, the handle melts into the track on both sides. Let go, and the
/// three pieces pinch off again. Tap anywhere on it, or drag.
///
/// It keeps the speed of a finger: a flick throws the handle on, and pulling
/// past an end stretches the slider until it springs back.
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

  /// Called with each new value during a drag and the throw after it, and once
  /// for a tap.
  ///
  /// Null turns it off.
  final ValueChanged<double>? onChanged;

  /// What a screen reader says.
  final String label;

  /// The colors of the track and the handle.
  final GlassSliderColors colors;

  /// The value at the start.
  final double min;

  /// The value at the end.
  final double max;

  /// Called with the last value when a tap or a drag ends, after any throw. For
  /// work that is too slow to do on every change, such as seeking.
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
  /// Where the handle shows, as a part of the range.
  late final SpringValue _spot = SpringValue(this, _fraction)
    ..addListener(_chase);

  /// Runs after [_spot]. The faster that goes, the further behind this is.
  late final SpringValue _tail = SpringValue(this, _fraction);

  /// How far the handle is from [_goal]. One value for the whole gesture, so
  /// a drag, a throw and the way back from a stretch flow into each other.
  late final SpringValue _off;

  /// How far the handle is pulled past an end, before any give.
  final ValueNotifier<double> _past = ValueNotifier(0);

  late final GlassPress _press = GlassPress(this);
  late final Listenable _motion = Listenable.merge([
    _spot,
    _tail,
    _past,
    _press.listenable,
  ]);

  /// Where the finger wants the handle, or where a throw lands. Like all
  /// distances here, from the start and without the handle's width.
  double _goal = 0;
  double _width = GlassSliderDefaults.unboundedWidth;
  bool _held = false;

  /// Whether a drag or a throw is still choosing the value.
  bool _driving = false;
  double _touch = 0;
  double _last = 0;

  double get _travel => math.max(1, _width - GlassSliderDefaults.handleWidth);

  bool get _still => MediaQuery.disableAnimationsOf(context);

  double get _fraction {
    final fraction = (widget.value - widget.min) / (widget.max - widget.min);
    return fraction.isNaN ? 0 : unit(fraction);
  }

  double _valueAt(double fraction) =>
      mix(widget.min, widget.max, unit(fraction));

  @override
  void initState() {
    super.initState();
    _off = SpringValue.ofFinger(this)..addListener(_follow);
  }

  @override
  void didUpdateWidget(GlassSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    final fraction = _fraction;
    if (fraction == _spot.target) return;
    // In a drag or a throw it follows exactly. A tap or the caller glides it.
    if (_driving) {
      _spot.jumpTo(fraction);
    } else {
      glideTo(context, _spot, fraction, GlassStandardMotion.fastSpatial);
    }
  }

  @override
  void dispose() {
    _spot.dispose();
    _tail.dispose();
    _off.dispose();
    _past.dispose();
    _press.dispose();
    super.dispose();
  }

  void _chase() =>
      glideTo(context, _tail, _spot.value, GlassStandardMotion.fastSpatial);

  /// Where a touch would put the handle.
  double _place(Offset finger) {
    final x = Directionality.of(context) == TextDirection.ltr
        ? finger.dx
        : _width - finger.dx;
    return x - GlassSliderDefaults.handleWidth / 2;
  }

  void _ask(double spot) {
    final next = _valueAt(spot / _travel);
    if (next == _last) return;
    _last = next;
    if (next == widget.min || next == widget.max) {
      HapticFeedback.selectionClick();
    }
    widget.onChanged?.call(next);
  }

  /// Turns the place of the finger or the throw into a value and a stretch.
  void _follow() {
    final at = _goal + _off.value;
    final spot = at.clamp(0.0, _travel);
    _past.value = _still ? 0 : at - spot;
    if (!_driving) return;
    if (_held) return _ask(spot);
    final beyond = _goal != _goal.clamp(0.0, _travel);
    if (beyond && at != spot) {
      // It ran into the end. The speed it has left goes into the stretch.
      final speed = _off.velocity;
      _goal = spot;
      _off
        ..jumpTo(at - spot)
        ..animateTo(0, GlassSliderDefaults.settleSpring, velocity: speed);
      return;
    }
    // Let go. The rest of the way to the goal is too short to see, or is
    // only a stretch going back.
    if (beyond || (spot - _goal).abs() >= 0.5) return _ask(spot);
    _driving = false;
    _ask(_goal);
    widget.onChangeEnd?.call(_last);
  }

  void _touchDown(DragDownDetails details) {
    // A touch stops a throw where it is.
    if (_driving) {
      _goal = (_goal + _off.value).clamp(0.0, _travel);
      _off.jumpTo(0);
    }
    _touch = _place(details.localPosition);
  }

  void _dragStart(DragStartDetails details) {
    final handle = _spot.value * _travel;
    // Anywhere on the slider's height is wide enough for a finger.
    final grabbed =
        (_touch - handle).abs() <= GlassSliderDefaults.handleHeight / 2;
    _held = _driving = true;
    _last = widget.value;
    _press.down();
    _goal = _place(details.localPosition);
    // From where it is, it catches up with the finger: with the spot it was
    // grabbed by, or else with its middle.
    _off.jumpTo(handle + _past.value - _goal);
    glideTo(
      context,
      _off,
      grabbed ? handle - _touch : 0,
      GlassStandardMotion.fastSpatial,
    );
  }

  void _dragUpdate(DragUpdateDetails details) {
    _goal = _place(details.localPosition);
    _follow();
  }

  void _dragEnd(double velocity) {
    if (!_held) return;
    const far = 5 * GlassSliderDefaults.maxStretch;
    final thrown = velocity.abs() >= GlassSliderDefaults.throwVelocity;
    final speed = _still || !thrown ? 0.0 : velocity;
    // A finger can be far past the end, where pulling adds nothing any more.
    final at = (_goal + _off.value).clamp(-far, _travel + far);
    _press.up();
    _held = false;
    // It may aim past the end, so that it doesn't brake before it.
    _goal += _off.target + speed * GlassSliderDefaults.throwReach;
    if (_still) {
      _goal = _goal.clamp(0.0, _travel);
      return _off.jumpTo(0);
    }
    _off.jumpTo(at - _goal);
    _off.animateTo(0, GlassSliderDefaults.settleSpring, velocity: speed);
  }

  void _tap(Offset finger) {
    _press.up();
    _last = widget.value;
    _ask(_place(finger));
    widget.onChangeEnd?.call(_last);
  }

  void _step(double direction) {
    final value = _valueAt(
      _fraction + direction * GlassSliderDefaults.semanticStep,
    );
    widget.onChanged?.call(value);
    widget.onChangeEnd?.call(value);
  }

  KeyEventResult _onKey(KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final ltr = Directionality.of(context) == TextDirection.ltr;
    final value = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp => 1.0,
      LogicalKeyboardKey.arrowDown => -1.0,
      LogicalKeyboardKey.arrowRight => ltr ? 1.0 : -1.0,
      LogicalKeyboardKey.arrowLeft => ltr ? -1.0 : 1.0,
      LogicalKeyboardKey.home => double.negativeInfinity,
      LogicalKeyboardKey.end => double.infinity,
      _ => null,
    };
    if (value == null) return KeyEventResult.ignored;
    _step(value);
    return KeyEventResult.handled;
  }

  String _percent(double fraction) => '${(unit(fraction) * 100).round()}%';

  List<Rect> get _pieces => GlassSliderDefaults.pieces(
    _width,
    _spot.value,
    stretch: GlassSliderDefaults._give(
      _past.value,
      GlassSliderDefaults.maxStretch,
    ),
    // A quarter of the way it lags behind, so that only speed shows.
    trail: GlassSliderDefaults._give(
      (_spot.value - _tail.value) * _travel / 4,
      GlassSliderDefaults.maxTrail,
    ),
  );

  /// The width of the shorter side of the track.
  double get _shorter {
    final [before, after, _] = _pieces;
    return math.min(before.width, after.width);
  }

  GlassShapeSpec _spec(
    Color color,
    GlassCorners corners, {
    double scale = 1,
    double emphasis = 0,
    double accent = 0,
  }) {
    return GlassShapeSpec(
      corners: corners,
      emphasis: emphasis,
      accent: accent,
      tint: glassTint(color, widget.tintAlpha),
      scale: scale,
      // Less where one side of the track runs out, so its last drop is
      // swallowed bit by bit.
      mergeRadius:
          GlassSliderDefaults.heldMergeRadius *
          // Not from a mouse that is only over it.
          unit(
            (_press.press.value - GlassPress.hovered) /
                (1 - GlassPress.hovered),
          ) *
          unit(_shorter / GlassSliderDefaults.trackHeight),
    );
  }

  @override
  Widget build(BuildContext context) {
    assert(() {
      if (!widget.value.isNaN) return true;
      throw FlutterError(
        'GlassSlider.value is not a number.\n'
        'This often comes from dividing zero by zero, such as a position in '
        'a song whose length is not known yet.',
      );
    }());
    const step = GlassSliderDefaults.semanticStep;
    const outer = GlassSliderDefaults.trackHeight / 2;
    const inner = GlassSliderDefaults.innerCorner;
    final colors = widget.colors;
    final usable = widget.onChanged != null && GlassEnabled.of(context);
    return Semantics(
      container: true,
      slider: true,
      enabled: usable ? null : false,
      label: widget.label,
      value: _percent(_fraction),
      increasedValue: _percent(_fraction + step),
      decreasedValue: _percent(_fraction - step),
      onIncrease: usable ? () => _step(1) : null,
      onDecrease: usable ? () => _step(-1) : null,
      child: GlassUsable(
        when: usable,
        child: GlassFocusable(
          onActivate: null,
          onKeyEvent: _onKey,
          onHover: (inside) => _press.hover(inside: inside),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTapDown: (_) => _press.down(),
            onTapUp: (details) => _tap(details.localPosition),
            onTapCancel: () {
              // A drag that takes over from the tap keeps the press.
              if (!_held) _press.up();
            },
            onHorizontalDragDown: _touchDown,
            onHorizontalDragStart: _dragStart,
            onHorizontalDragUpdate: _dragUpdate,
            onHorizontalDragEnd: (details) => _dragEnd(
              Directionality.of(context) == TextDirection.ltr
                  ? details.velocity.pixelsPerSecond.dx
                  : -details.velocity.pixelsPerSecond.dx,
            ),
            onHorizontalDragCancel: () => _dragEnd(0),
            child: GlassGroup(
              appearance: widget.appearance ?? GlassSliderDefaults.appearance,
              child: SpringLayout(
                motion: _motion,
                arrange: (constraints, _) {
                  _width = constraints.hasBoundedWidth
                      ? constraints.maxWidth
                      : GlassSliderDefaults.unboundedWidth;
                  return PieceArrangement(
                    Size(_width, GlassSliderDefaults.height),
                    _pieces,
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
                      accent: 1,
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
                      const GlassCorners.all(
                        GlassSliderDefaults.handleWidth / 2,
                      ),
                      scale: PressShape.scale(_press.press.value),
                      emphasis: 1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
