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
  });

  /// Tints the petals.
  final Color container;

  /// Their icons and names.
  final Color content;

  /// Tints the chosen petal, on clear glass too.
  final Color selectedContainer;

  /// Its icon and name.
  final Color selectedContent;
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

  /// The most they do. With more it is no petal any more.
  static const double maxBulge = 0.4;

  /// How round the corners of a petal are.
  static const double roundness = 0.9;

  /// The largest hole in the middle.
  static const double maxHole = 0.45;

  /// How strong the tint of the chosen petal is.
  static const double selectedTintAlpha = 0.85;

  /// How large the chosen petal is.
  static const double selectedScale = 1.05;

  /// How far the chosen petal moves out, as a part of the wheel's radius.
  static const double selectedLift = 0.05;

  /// How strongly the chosen petal tugs at its neighbors.
  static const double pull = 0.5;

  /// How far the chosen petal reaches to touch its neighbors on its way.
  static const double selectMergeRadius = 10;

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

  /// Lifts and tints the chosen petal. It goes a little too far, and back.
  static const GlassSpring selectSpring = GlassSpring(
    damping: 0.5,
    stiffness: 260,
  );

  /// Lets the one that was chosen go.
  static const GlassSpring releaseSpring = GlassSpring(
    damping: 0.85,
    stiffness: 260,
  );

  /// Has a petal that was tugged at swing back.
  static const GlassSpring pullSpring = GlassSpring(
    damping: 0.36,
    stiffness: 210,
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

/// The outline of the petals of a [GlassPetalWheel].
enum GlassPetalShape {
  /// A triangle with round corners that points to the middle.
  petal,

  /// A circle.
  round,
}

/// How a petal fits in a wheel with a radius of 1.
@immutable
class PetalFit {
  const PetalFit._(this.halfSize, this.distance, this.corner);

  /// Fits petals in [slots] places, [gap] radians apart. They never lie over
  /// each other, whatever the settings.
  factory PetalFit.of(
    int slots,
    double gap,
    double bulge, {
    double roundness = GlassPetalWheelDefaults.roundness,
    double hole = 0,
    GlassPetalShape shape = GlassPetalShape.petal,
  }) {
    final wedge = math.max(0.05, math.pi / slots - gap / 2);
    if (shape == GlassPetalShape.round) {
      final sine = math.sin(wedge);
      final radius = math.min(sine / (1 + sine), (1 - hole) / 2);
      return PetalFit._(Size.square(radius), 1 - radius, radius);
    }
    final corner =
        math.min(0.2, 0.426 * math.sin(math.pi / slots)) *
        (0.3 + 0.75 * roundness);
    var half = corner;
    var tip = 0.0;
    // How far a side bulges depends on how long it is, and the other way round.
    var sag = 0.0;
    for (var round = 0; round < 5; round++) {
      // The round tip touches both sides of its wedge.
      tip = math.max(hole, 1.04 * (corner + sag) / math.sin(wedge) - corner);
      final long = (1 - tip) / 2;
      double top(double half) =>
          GlassShapeData.petalTop(Size(half, long), corner, bulge);
      // So do the round outer corners: widen the petal until they do.
      var low = corner;
      var high = 1.0;
      for (var i = 0; i < 30; i++) {
        final middle = (low + high) / 2;
        final across = middle - corner;
        final out = 1 - corner - top(middle);
        final far = math.sqrt(across * across + out * out);
        final angle =
            math.atan2(across, out) +
            math.asin(math.min(1, (corner + sag) / far));
        if (angle > wedge) {
          high = middle;
        } else {
          low = middle;
        }
      }
      half = low;
      final across = half - corner;
      final along = 2 * (long - corner) - top(half);
      final side = math.sqrt(across * across + along * along) / 2;
      sag = math.max(bulge * 0.35, 0.01) * side;
    }
    return PetalFit._(Size(half, (1 - tip) / 2), (1 + tip) / 2, corner);
  }

  /// Half the width and height of a petal.
  final Size halfSize;

  /// From the middle of the wheel to the middle of a petal.
  final double distance;

  /// The corner radius.
  final double corner;
}

/// Glass petals in a circle, one of which is chosen.
///
/// The petals grow out of the middle and pinch off from one another. A pressed
/// petal grows and its neighbors make way. The chosen one takes its tint, moves
/// out and tugs at its neighbors, which swing back. Turn the wheel with a finger: it goes on by itself and settles in place,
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
    this.shape = GlassPetalShape.petal,
    this.roundness = GlassPetalWheelDefaults.roundness,
    this.bulge = GlassPetalWheelDefaults.bulge,
    this.hole = 0,
    this.pull = GlassPetalWheelDefaults.pull,
    this.selectedLift = GlassPetalWheelDefaults.selectedLift,
    this.selectedScale = GlassPetalWheelDefaults.selectedScale,
    this.selectedTintAlpha = GlassPetalWheelDefaults.selectedTintAlpha,
    this.selectSpring = GlassPetalWheelDefaults.selectSpring,
    this.showLabels = false,
    this.iconSize = 28,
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

  /// The colors of the glass and the content.
  final GlassPetalWheelColors colors;

  /// How wide and high the wheel is. It is smaller if there is less room.
  final double size;

  /// How many places there are around the wheel. More than there are [petals]
  /// leaves an opening. As many as there are petals if not given.
  final int? slots;

  /// Where the first petal is, in radians clockwise from the top.
  final double startAngle;

  /// Whether the petals are out. If not, only the [center] is there.
  final bool open;

  /// Whether a finger can turn the wheel.
  final bool spins;

  /// The angle between two petals, in radians.
  final double gap;

  /// The outline of the petals.
  final GlassPetalShape shape;

  /// How round the corners of a [GlassPetalShape.petal] are, from 0 to 1.
  final double roundness;

  /// How far the sides of a [GlassPetalShape.petal] bulge, from 0 (straight) to
  /// [GlassPetalWheelDefaults.maxBulge]. More counts as that.
  final double bulge;

  /// The radius of the free room in the middle, as a part of the wheel's, up to
  /// [GlassPetalWheelDefaults.maxHole]. The tips of the petals leave some
  /// anyway.
  final double hole;

  /// How strongly the chosen petal tugs at its neighbors, from 0 (not at all) to
  /// 1.
  final double pull;

  /// How far the chosen petal moves out, as a part of the wheel's radius.
  final double selectedLift;

  /// How large the chosen petal is. 1 is as large as the others.
  final double selectedScale;

  /// The strength of the chosen petal's tint, from 0 (clear) to 1 (solid).
  final double selectedTintAlpha;

  /// Moves and tints the petal that is chosen. Less damping bounces more.
  final GlassSpring selectSpring;

  /// Whether the names are under the icons. A screen reader says them anyway.
  final bool showLabels;

  /// The size of the icons, in a wheel 340 wide. It goes along with the wheel.
  final double iconSize;

  /// The style of the names, without a color, in a wheel 340 wide.
  final TextStyle labelStyle;

  /// What is in the middle. Nothing if not given.
  final Widget? center;

  /// The strength of the other petals' tint, from 0 (clear) to 1 (solid).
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

  /// How far a petal is tugged around the wheel, in radians.
  final List<SpringValue> _sway = [];

  /// How far the wheel is turned, in radians.
  late final SpringValue _turn = SpringValue(this);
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
        target == 1
            ? widget.selectSpring
            : GlassPetalWheelDefaults.releaseSpring,
      );
      if (target == 1) _tug(i);
    }
  }

  /// Gives the petals around [chosen] a jerk toward it, less the farther away.
  void _tug(int chosen) {
    final pull = widget.pull.clamp(0.0, 1.0);
    if (pull == 0 || chosen >= _count) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    for (var i = 0; i < _count; i++) {
      var away = (i - chosen) % _slots;
      if (away > _slots / 2) away -= _slots;
      if (away == 0 || away.abs() > 3 || away.abs() == _slots / 2) continue;
      _sway[i].animateTo(
        0,
        GlassPetalWheelDefaults.pullSpring,
        velocity:
            -away.sign * 3.2 * _step * pull * math.pow(0.4, away.abs() - 1),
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
      _sway.add(SpringValue(this));
    }
    _motion = Listenable.merge([
      ..._out,
      ..._chosen,
      ..._sway,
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
  }

  @override
  void dispose() {
    for (final value in [..._out, ..._chosen, ..._sway, _turn]) {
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
      _pushed(index) +
      _sway[index].value -
      // They swirl out.
      (1 - _out[index].value) * 0.9;

  /// How far a petal is from the middle, as a part of the radius.
  double _reach(int index) =>
      (_fit.distance +
          widget.selectedLift * _chosen[index].value +
          // A tug takes it along outward a little.
          0.2 * _sway[index].value.abs()) *
      _out[index].value;

  Offset _spot(int index) => Offset.fromDirection(
    _angle(index) - math.pi / 2,
    _radius * _reach(index),
  );

  double _scale(int index) {
    final out = unit(_out[index].value);
    return PressShape.scale(_presses[index].press.value) *
        mix(1, widget.selectedScale, _chosen[index].value) *
        (1 - (1 - out) * (1 - out));
  }

  double _merge(int index) {
    final t = unit(_out[index].value);
    final opening =
        GlassPetalWheelDefaults.travelMergeRadius * 4 * t * (1 - t) * t;
    return math.max(opening, _touch) * (_radius / 170);
  }

  /// How far the petals reach for the chosen one on its way.
  double get _touch {
    final chosen = widget.selectedIndex;
    if (widget.pull <= 0 || chosen == null || chosen >= _count) return 0;
    if (chosen < 0) return 0;
    final t = unit(_chosen[chosen].value);
    return GlassPetalWheelDefaults.selectMergeRadius * 4 * t * (1 - t);
  }

  GlassShapeSpec _spec(int index) {
    final chosen = unit(_chosen[index].value);
    return GlassShapeSpec(
      form: widget.shape == GlassPetalShape.petal
          ? GlassForm.petal
          : GlassForm.box,
      corners: GlassCorners.all(_fit.corner * _radius),
      bulge: _bulge,
      turn: _angle(index),
      tint: glassTint(
        Color.lerp(
          widget.colors.container,
          widget.colors.selectedContainer,
          chosen,
        )!,
        mix(widget.tintAlpha, widget.selectedTintAlpha, chosen),
      ),
      accent: chosen,
      glow: 0.4 * chosen,
      scale: _scale(index),
      mergeRadius: _merge(index),
    );
  }

  double get _bulge =>
      widget.bulge.clamp(0.0, GlassPetalWheelDefaults.maxBulge);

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
          center: middle + _spot(i),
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
    _fit = PetalFit.of(
      _slots,
      widget.gap,
      _bulge,
      roundness: widget.roundness.clamp(0.0, 1.0),
      hole: widget.hole.clamp(0.0, GlassPetalWheelDefaults.maxHole),
      shape: widget.shape,
    );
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
            children: [
              Center(child: widget.center),
              for (var i = 0; i < _count; i++) _petal(i),
            ],
          ),
        ),
      ),
    );
  }

  /// One icon turns into the other as the petal is chosen, with a little hop.
  Widget _icon(GlassPetal petal, SpringValue chosen) {
    final other = petal.selectedIcon;
    return ListenableBuilder(
      listenable: chosen,
      builder: (context, _) {
        final t = unit(chosen.value);
        return Transform.scale(
          scale: 1 + 0.1 * chosen.value,
          child: other == null
              ? petal.icon
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    if (t < 1) Opacity(opacity: 1 - t, child: petal.icon),
                    if (t > 0) Opacity(opacity: t, child: other),
                  ],
                ),
        );
      },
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
                        // A circle is as wide everywhere.
                        widget.shape == GlassPetalShape.petal
                            ? 0.05 * _radius
                            : 0,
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
                      accent: () => unit(_chosen[index].value),
                      textStyle: widget.labelStyle,
                      iconSize: widget.iconSize,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 4,
                        children: [
                          SizedBox.square(
                            dimension: widget.iconSize,
                            child: _icon(petal, _chosen[index]),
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
