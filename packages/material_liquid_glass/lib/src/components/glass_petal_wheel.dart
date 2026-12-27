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

/// One choice on a [GlassPetalWheel].
@immutable
class GlassPetal {
  /// Creates a choice.
  const GlassPetal({
    required this.icon,
    required this.label,
    this.selectedIcon,
  });

  /// The icon. It takes its color and size from the wheel.
  final Widget icon;

  /// The icon while it is chosen, such as a filled one. [icon] if not given.
  final Widget? selectedIcon;

  /// The name under the icon, and for a screen reader.
  final String label;
}

/// The colors of a [GlassPetalWheel].
@immutable
class GlassPetalWheelColors {
  /// Creates a set of colors.
  const GlassPetalWheelColors({
    required this.container,
    required this.content,
    required this.selectedContainer,
    required this.selectedContent,
    this.center = const Color(0xFFFFFFFF),
  });

  /// Tints the petals.
  final Color container;

  /// Their icons and names.
  final Color content;

  /// Tints the chosen petal.
  final Color selectedContainer;

  /// Its icon and name.
  final Color selectedContent;

  /// The dot in the middle and its glow. On clear and frosted glass it is light
  /// or dark instead, like the other content.
  final Color center;
}

/// The sizes and timing a [GlassPetalWheel] is built from.
abstract final class GlassPetalWheelDefaults {
  /// The most petals a wheel has.
  static const int maxPetals = 12;

  /// The least places around the wheel. With fewer, a petal is no petal.
  static const int minSlots = 5;

  /// The angle between two petals, in radians.
  static const double gap = 0.03;

  /// How far the sides of a petal bulge.
  static const double bulge = 0.12;

  /// How far petals reach to melt into each other on their way out.
  static const double travelMergeRadius = 44;

  /// Has a petal come out of the middle.
  static const GlassSpring openSpring = GlassSpring(
    damping: 0.72,
    stiffness: 170,
  );

  /// Takes the petals back.
  static const GlassSpring closeSpring = GlassSpring(
    damping: 1,
    stiffness: 260,
  );

  /// Turns the wheel after a throw, onto the nearest place.
  static const GlassSpring spinSpring = GlassSpring(
    damping: 0.86,
    stiffness: 60,
  );

  /// Lights up the chosen petal.
  static const GlassSpring selectSpring = GlassSpring(
    damping: 0.8,
    stiffness: 320,
  );

  /// The style of the names, without a color.
  static const TextStyle labelStyle = TextStyle(
    fontSize: 13,
    height: 18 / 13,
    letterSpacing: 0.2,
    fontWeight: FontWeight.w500,
    decoration: TextDecoration.none,
  );
}

/// How a petal fits in a wheel with a radius of 1.
@immutable
class PetalFit {
  const PetalFit._(this.halfSize, this.distance, this.corner);

  /// Fits petals in [slots] places, [gap] radians apart.
  factory PetalFit.of(int slots, double gap, double bulge) {
    final wedge = math.pi / slots - gap / 2;
    final corner = math.min(0.2, 0.426 * math.sin(math.pi / slots));
    // The round tip touches both sides of its wedge.
    final tip = 1.04 * corner / math.sin(wedge) - corner;
    // So do the round outer corners: widen the petal until they do.
    var low = corner;
    var high = 1.0;
    for (var i = 0; i < 30; i++) {
      final half = (low + high) / 2;
      final across = half - corner;
      final out = 1 - corner - math.max(bulge * half * 0.5, 0.01 * half);
      final far = math.sqrt(across * across + out * out);
      final angle =
          math.atan2(across, out) + math.asin(math.min(1, corner / far));
      if (angle > wedge) {
        high = half;
      } else {
        low = half;
      }
    }
    return PetalFit._(Size(low, (1 - tip) / 2), (1 + tip) / 2, corner);
  }

  /// Half the width and height of a petal.
  final Size halfSize;

  /// From the middle of the wheel to the middle of a petal.
  final double distance;

  /// The corner radius.
  final double corner;
}

/// Glass petals around a glowing dot, one of which is chosen.
///
/// The petals grow out of the middle and pinch off from one another. The chosen
/// one lights up from the inside. A pressed petal grows and its neighbors make
/// way. Turn the wheel with a finger: it goes on by itself and settles in place,
/// and what is on the petals stays upright.
class GlassPetalWheel extends StatefulWidget {
  /// Creates a wheel. The caller keeps [selectedIndex] and changes it in
  /// [onSelected].
  const GlassPetalWheel({
    super.key,
    required this.petals,
    required this.selectedIndex,
    required this.onSelected,
    required this.colors,
    this.size = 340,
    this.slots,
    this.startAngle = 0,
    this.open = true,
    this.spins = true,
    this.gap = GlassPetalWheelDefaults.gap,
    this.bulge = GlassPetalWheelDefaults.bulge,
    this.showLabels = true,
    this.iconSize = 26,
    this.labelStyle = GlassPetalWheelDefaults.labelStyle,
    this.center,
    this.tintAlpha = 0.6,
    this.appearance,
  });

  /// The choices, clockwise.
  final List<GlassPetal> petals;

  /// The place in [petals] of the chosen one, or null for none.
  final int? selectedIndex;

  /// Called when a petal is tapped.
  ///
  /// Null turns the wheel off.
  final ValueChanged<int>? onSelected;

  /// The colors of the glass, the content and the dot.
  final GlassPetalWheelColors colors;

  /// How wide and high the wheel is. It is smaller if there is less room.
  final double size;

  /// How many places there are around the wheel. More than there are [petals]
  /// leaves an opening. As many as there are petals if not given.
  final int? slots;

  /// Where the first petal is, in radians clockwise from the top.
  final double startAngle;

  /// Whether the petals are out. If not, only the dot is there.
  final bool open;

  /// Whether a finger can turn the wheel.
  final bool spins;

  /// The angle between two petals, in radians.
  final double gap;

  /// How far the sides of a petal bulge, from 0 (straight) to 1.
  final double bulge;

  /// Whether the names are under the icons. A screen reader says them anyway.
  final bool showLabels;

  /// The size of the icons, in a wheel 340 wide. It goes along with the wheel.
  final double iconSize;

  /// The style of the names, without a color, in a wheel 340 wide.
  final TextStyle labelStyle;

  /// What is in the middle, instead of a glowing dot.
  final Widget? center;

  /// The strength of the tints, from 0 (clear) to 1 (solid).
  final double tintAlpha;

  /// The look of the glass. The component's own default if not given.
  final GlassAppearance? appearance;

  @override
  State<GlassPetalWheel> createState() => _GlassPetalWheelState();
}

class _GlassPetalWheelState extends State<GlassPetalWheel>
    with TickerProviderStateMixin {
  final List<SpringValue> _out = [];
  final List<SpringValue> _chosen = [];
  final List<GlassPress> _presses = [];

  /// How far the wheel is turned, in radians.
  late final SpringValue _turn = SpringValue(this);
  late final SpringValue _glow = SpringValue(this, widget.open ? 1 : 0);
  late Listenable _motion;

  double _radius = 0;
  late PetalFit _fit;

  int get _count =>
      math.min(widget.petals.length, GlassPetalWheelDefaults.maxPetals);

  int get _slots => math.max(
    GlassPetalWheelDefaults.minSlots,
    math.max(_count, widget.slots ?? 0),
  );

  double get _step => 2 * math.pi / _slots;

  @override
  void initState() {
    super.initState();
    _addPetals(initial: true);
    // Comes out when it first shows.
    if (widget.open) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.open) _open(true);
      });
    }
  }

  @override
  void didUpdateWidget(GlassPetalWheel oldWidget) {
    super.didUpdateWidget(oldWidget);
    _addPetals();
    // What the finger is on may be gone.
    if (_pressed >= _count || !widget.open) _press(-1);
    if (widget.open != oldWidget.open) _open(widget.open);
    for (var i = 0; i < _chosen.length; i++) {
      final target = i == widget.selectedIndex ? 1.0 : 0.0;
      if (_chosen[i].target == target) continue;
      glideTo(
        context,
        _chosen[i],
        target,
        GlassPetalWheelDefaults.selectSpring,
      );
    }
  }

  /// A petal that is gone keeps its springs, for when it comes back.
  void _addPetals({bool initial = false}) {
    if (_out.length >= _count && !initial) return;
    while (_out.length < _count) {
      final index = _out.length;
      _out.add(SpringValue(this, !initial && widget.open ? 1 : 0));
      _chosen.add(SpringValue(this, index == widget.selectedIndex ? 1 : 0));
      _presses.add(GlassPress(this));
    }
    _motion = Listenable.merge([
      ..._out,
      ..._chosen,
      _turn,
      for (final press in _presses) press.listenable,
    ]);
  }

  void _open(bool open) {
    final spring = open
        ? GlassPetalWheelDefaults.openSpring
        : GlassPetalWheelDefaults.closeSpring;
    var stiffness = spring.stiffness;
    for (final out in _out) {
      glideTo(
        context,
        out,
        open ? 1 : 0,
        GlassSpring(damping: spring.damping, stiffness: stiffness),
      );
      // One after the other, around the wheel.
      stiffness *= 0.9;
    }
    glideTo(context, _glow, open ? 1 : 0, spring);
  }

  @override
  void dispose() {
    for (final value in [..._out, ..._chosen, _turn, _glow]) {
      value.dispose();
    }
    for (final press in _presses) {
      press.dispose();
    }
    super.dispose();
  }

  /// How far neighbors push a petal aside, in radians.
  double _pushed(int index) {
    var push = 0.0;
    for (final side in [1, -1]) {
      final other = (index + side) % _slots;
      if (other >= _count || other == index) continue;
      push -= side * _presses[other].shove.value;
    }
    return push * _step * 0.055;
  }

  double _angle(int index) =>
      widget.startAngle +
      index * _step +
      _turn.value +
      _pushed(index) -
      // They swirl out.
      (1 - _out[index].value) * 0.9;

  double _reach(int index) => _out[index].value;

  Offset _spot(int index, double distance) => Offset.fromDirection(
    _angle(index) - math.pi / 2,
    distance * _radius * _reach(index),
  );

  double _scale(int index) {
    final out = unit(_out[index].value);
    return PressShape.scale(_presses[index].press.value) *
        (1 - (1 - out) * (1 - out));
  }

  double _merge(int index) {
    final t = unit(_out[index].value);
    return GlassPetalWheelDefaults.travelMergeRadius *
        (_radius / 170) *
        4 *
        t *
        (1 - t) *
        t;
  }

  GlassShapeSpec _spec(int index) {
    final chosen = unit(_chosen[index].value);
    return GlassShapeSpec(
      form: GlassForm.petal,
      corners: GlassCorners.all(_fit.corner * _radius),
      bulge: widget.bulge,
      turn: _angle(index),
      tint: glassTint(
        Color.lerp(
          widget.colors.container,
          widget.colors.selectedContainer,
          chosen,
        )!,
        widget.tintAlpha,
      ),
      emphasis: chosen,
      // Tinted glass lights up too, just less.
      glow: 0.35 * chosen,
      scale: _scale(index),
      mergeRadius: _merge(index),
    );
  }

  PieceArrangement _arrange(BoxConstraints constraints, _) {
    final side = math.min(
      widget.size,
      math.min(constraints.maxWidth, constraints.maxHeight),
    );
    _radius = side / 2;
    final middle = Offset(_radius, _radius);
    final petal = _fit.halfSize * 2 * _radius;
    return PieceArrangement(Size.square(side), [
      Offset.zero & Size.square(side),
      for (var i = 0; i < _count; i++)
        Rect.fromCenter(
          center: middle + _spot(i, _fit.distance),
          width: petal.width,
          height: petal.height,
        ),
    ]);
  }

  int _petalAt(Offset finger) {
    final from = finger - Offset(_radius, _radius);
    final far = from.distance / _radius;
    if (far < 0.24 || far > 1.04) return -1;
    final angle = from.direction + math.pi / 2;
    for (var i = 0; i < _count; i++) {
      final away = _around(angle - _angle(i));
      if (away.abs() <= _step / 2) return i;
    }
    return -1;
  }

  /// [angle] from -π to π.
  static double _around(double angle) =>
      angle - 2 * math.pi * (angle / (2 * math.pi)).round();

  int _pressed = -1;

  void _press(int index) {
    if (index == _pressed) return;
    if (_pressed >= 0) _presses[_pressed].up();
    _pressed = index;
    if (index >= 0) _presses[index].down();
  }

  double _directionOf(Offset finger) =>
      (finger - Offset(_radius, _radius)).direction;

  void _spinStart(DragStartDetails details) {
    _press(-1);
    _turn.jumpTo(_turn.value);
  }

  void _spin(DragUpdateDetails details) {
    // Not from where it was last: that may have been another finger.
    final now = _directionOf(details.localPosition);
    final before = _directionOf(details.localPosition - details.delta);
    _turn.jumpTo(_turn.value + _around(now - before));
  }

  void _spinEnd(DragEndDetails details) {
    final arm = details.localPosition - Offset(_radius, _radius);
    final speed = details.velocity.pixelsPerSecond;
    final far = math.max(arm.distanceSquared, _radius * _radius * 0.1);
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final turning = still
        ? 0.0
        : ((arm.dx * speed.dy - arm.dy * speed.dx) / far).clamp(-14.0, 14.0);
    final aim = _turn.value + turning * 0.28;
    final target = (aim / _step).round() * _step;
    if (still) {
      _turn.jumpTo(target);
    } else {
      _turn.animateTo(
        target,
        GlassPetalWheelDefaults.spinSpring,
        velocity: turning,
      );
      HapticFeedback.selectionClick();
    }
  }

  void _select(int index) {
    HapticFeedback.selectionClick();
    widget.onSelected?.call(index);
  }

  @override
  Widget build(BuildContext context) {
    assert(() {
      if (widget.petals.length <= GlassPetalWheelDefaults.maxPetals) {
        return true;
      }
      throw FlutterError(
        'GlassPetalWheel has ${widget.petals.length} petals, but can show no '
        'more than ${GlassPetalWheelDefaults.maxPetals}.\n'
        'Release builds leave out the rest.',
      );
    }());
    _fit = PetalFit.of(_slots, widget.gap, widget.bulge);
    final spins = widget.spins;
    return GlassUsable(
      when: widget.onSelected != null,
      child: GlassGroup(
        appearance: widget.appearance ?? const GlassAppearance(blurRadius: 3),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapDown: (details) {
            if (widget.open) _press(_petalAt(details.localPosition));
          },
          onTapUp: (_) {
            final index = _pressed;
            _press(-1);
            if (index >= 0) _select(index);
          },
          onTapCancel: () => _press(-1),
          onPanStart: spins ? _spinStart : null,
          onPanUpdate: spins ? _spin : null,
          onPanEnd: spins ? _spinEnd : null,
          child: SpringLayout(
            motion: _motion,
            // Clockwise is clockwise in every language.
            mirror: false,
            arrange: _arrange,
            children: [_middle(), for (var i = 0; i < _count; i++) _petal(i)],
          ),
        ),
      ),
    );
  }

  Widget _middle() {
    return Center(
      child: ExcludeSemantics(
        excluding: widget.center == null,
        child:
            widget.center ??
            GlassContent(
              color: widget.colors.center,
              child: Builder(
                builder: (context) => CustomPaint(
                  size: Size.infinite,
                  painter: _DotPainter(_glow, IconTheme.of(context).color!),
                ),
              ),
            ),
      ),
    );
  }

  Widget _petal(int index) {
    final petal = widget.petals[index];
    final chosen = index == widget.selectedIndex;
    final colors = widget.colors;
    final usable = widget.onSelected != null && GlassEnabled.of(context);
    return Semantics(
      key: ValueKey(index),
      container: true,
      button: true,
      enabled: usable ? null : false,
      selected: chosen,
      inMutuallyExclusiveGroup: true,
      label: petal.label,
      hidden: !widget.open,
      onTap: widget.open && usable ? () => _select(index) : null,
      child: ExcludeSemantics(
        // Closed, the petals lie over the middle.
        child: IgnorePointer(
          ignoring: !widget.open,
          child: GlassShapeInk(
            builder: (context, ink) => GlassShape(
              spec: () => _spec(index),
              listenable: _motion,
              ink: ink,
              child: GlassFocusable(
                enabled: widget.open,
                onActivate: () {
                  _presses[index]
                    ..down()
                    ..up();
                  _select(index);
                },
                onHover: (inside) => _presses[index].hover(inside: inside),
                outset: -10,
                child: GlassSpill(
                  child: ListenableBuilder(
                    listenable: _motion,
                    builder: (context, child) {
                      final out = _out[index].value;
                      // A petal is widest past its middle.
                      final shift = Offset.fromDirection(
                        _angle(index) - math.pi / 2,
                        0.055 * _radius,
                      );
                      return Opacity(
                        opacity: unit((out - 0.45) / 0.4),
                        child: Transform.translate(
                          offset: shift,
                          child: Transform.scale(
                            scale: _scale(index) * _radius / 170,
                            child: child,
                          ),
                        ),
                      );
                    },
                    child: GlassContentColor(
                      listenable: _chosen[index],
                      color: () => Color.lerp(
                        colors.content,
                        colors.selectedContent,
                        unit(_chosen[index].value),
                      )!,
                      textStyle: widget.labelStyle,
                      iconSize: widget.iconSize,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 4,
                        children: [
                          SizedBox.square(
                            dimension: widget.iconSize,
                            child: chosen
                                ? petal.selectedIcon ?? petal.icon
                                : petal.icon,
                          ),
                          if (widget.showLabels)
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: _fit.halfSize.width * 2 * 170 * 0.86,
                              ),
                              child: Text(
                                petal.label,
                                overflow: TextOverflow.ellipsis,
                                textScaler: MediaQuery.textScalerOf(context)
                                    .clamp(maxScaleFactor: 1.4),
                              ),
                            ),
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

/// The glowing dot in the middle.
class _DotPainter extends CustomPainter {
  _DotPainter(this.glow, this.color) : super(repaint: glow);

  final SpringValue glow;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 2;
    final middle = size.center(Offset.zero);
    final on = 0.75 + 0.25 * glow.value;
    final halo = radius * 0.24 * on;
    // Light glows. A dark dot only has a soft edge.
    final shine = color.a * (0.3 + 0.7 * color.computeLuminance());
    canvas
      ..drawCircle(
        middle,
        halo,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: shine * 0.65),
              color.withValues(alpha: shine * 0.18),
              color.withValues(alpha: 0),
            ],
            stops: const [0.25, 0.6, 1],
          ).createShader(Rect.fromCircle(center: middle, radius: halo)),
      )
      ..drawCircle(middle, radius * 0.07 * on, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_DotPainter oldDelegate) => oldDelegate.color != color;
}
