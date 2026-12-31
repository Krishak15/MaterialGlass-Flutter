import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../model/glass_appearance.dart';
import '../motion/glass_press.dart';
import '../motion/glass_spring.dart';
import '../widgets/glass_group.dart';
import 'glass_sizes.dart';
import 'shared/component_geometry.dart';
import 'shared/glass_piece.dart';

/// The sizes and timing a [GlassMagnet] is built from.
abstract final class GlassMagnetDefaults {
  /// The space between the components.
  static const double spacing = 14;

  /// How far a neighbor comes closer, as a share of [spacing].
  static const double pull = 0.55;

  /// How far a component that is pressed or grows reaches to melt into its
  /// neighbors. It leaves a waist between two of them. Much more fills that up,
  /// and makes one lump of them.
  static const double meltRadius = 24;

  /// Pulls the neighbors in.
  static const GlassSpring attract = GlassSpring(damping: 0.62, stiffness: 260);

  /// Lets them go, with a bounce.
  static const GlassSpring release = GlassSpring(damping: 0.42, stiffness: 210);
}

/// Lines up glass components that pull at each other like magnets.
///
/// While one is pressed, or grows as a `GlassMorph` does when it opens, its
/// neighbors move toward it and melt into it. Let go, they pinch off and bounce
/// back to their places.
///
/// Usually each component is a surface of its own, which can't melt into another.
/// In here they all share one, which also makes a row of them cheaper to draw. It
/// can hold eight shapes, such as eight buttons. More still work, but don't melt.
///
/// Other widgets can be in it too, but only the glass components pull.
class GlassMagnet extends StatelessWidget {
  /// Creates a row of components, or a column with [direction].
  const GlassMagnet({
    super.key,
    this.direction = Axis.horizontal,
    this.spacing = GlassMagnetDefaults.spacing,
    this.pull = GlassMagnetDefaults.pull,
    this.meltRadius = GlassMagnetDefaults.meltRadius,
    this.appearance,
    required this.children,
  }) : assert(pull >= 0, 'It pulls or it does nothing.');

  /// How the components are lined up.
  final Axis direction;

  /// The space between them.
  final double spacing;

  /// How far a neighbor comes closer, as a share of [spacing]. 0 leaves it in its
  /// place.
  final double pull;

  /// How far a component reaches to melt into its neighbors. 0 keeps them apart.
  final double meltRadius;

  /// The look of the glass, which they all share. Suits components that are 56
  /// high if not given.
  final GlassAppearance? appearance;

  /// The components, such as `GlassIconButton`, `GlassButton`, `GlassSwitch` and
  /// `GlassMorph`.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return GlassGroup(
      evensMelt: true,
      appearance: appearance ?? GlassButtonSize.medium.appearance,
      child: GlassJoin(
        child: _MagnetLayout(
          direction: direction,
          spacing: spacing,
          pull: pull * spacing,
          meltRadius: meltRadius,
          textDirection: Directionality.of(context),
          children: [
            for (final child in children)
              _Magnetic(
                // So that one keeps its state wherever it moves, as in a row.
                key: child.key == null ? null : ValueKey(child.key),
                child: child,
              ),
          ],
        ),
      ),
    );
  }
}

/// One component in a [GlassMagnet], and how hard it pulls.
class _Magnetic extends StatefulWidget {
  const _Magnetic({super.key, required this.child});

  final Widget child;

  @override
  State<_Magnetic> createState() => _MagneticState();
}

class _MagneticState extends State<_Magnetic> with TickerProviderStateMixin {
  late final SpringValue _held = SpringValue(this);

  /// How round it is. Apart from [_held], whose bounce would show in corners.
  late final SpringValue _round = SpringValue(this);
  final Set<Object> _presses = {};

  // At once, as a press squares it off faster than its neighbors come.
  static const GlassSpring _roundsUp = GlassSpring(damping: 1, stiffness: 7000);
  static const GlassSpring _squares = GlassSpring(damping: 1, stiffness: 260);

  @override
  void initState() {
    super.initState();
    _held.addListener(_checkRelease);
  }

  void _press(Object press, {required bool down}) {
    down ? _presses.add(press) : _presses.remove(press);
    // A component that goes away lets go of its press, also after this has gone.
    if (!mounted) return;
    if (_still) {
      // Another finger may still hold it.
      final held = _presses.isNotEmpty;
      _held.jumpTo(held ? 1 : 0);
      _round.jumpTo(held ? 1 : 0);
    } else if (!down) {
      _checkRelease();
    } else if (_held.target != 1) {
      _held.animateTo(1, GlassMagnetDefaults.attract);
      _round.animateTo(1, _roundsUp);
    }
  }

  /// A quick tap still pulls most of the way, as with the press itself.
  void _checkRelease() {
    if (_presses.isNotEmpty ||
        _held.target == 0 ||
        _held.value <= GlassPress.releaseThreshold) {
      return;
    }
    _held.animateTo(0, GlassMagnetDefaults.release);
    _round.animateTo(0, _squares);
  }

  /// Whether the device asks for no motion. Looked up ahead, as a component that
  /// goes away lets go when nothing can be looked up anymore.
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  @override
  void dispose() {
    _held.dispose();
    _round.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _MagneticBox(
    held: _held,
    round: _round,
    child: GlassPressScope(onPress: _press, child: widget.child),
  );
}

class _MagneticBox extends SingleChildRenderObjectWidget {
  const _MagneticBox({
    required this.held,
    required this.round,
    required super.child,
  });

  // Those of a state, so they never change.
  final SpringValue held;
  final SpringValue round;

  @override
  _RenderMagnetic createRenderObject(BuildContext context) =>
      _RenderMagnetic(held, round);
}

class _RenderMagnetic extends RenderProxyBox {
  _RenderMagnetic(this.held, this.round);

  final SpringValue held;
  final SpringValue round;

  // It moves the others too.
  void _changed() => parent?.markNeedsPaint();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    held.addListener(_changed);
    round.addListener(_changed);
  }

  @override
  void detach() {
    held.removeListener(_changed);
    round.removeListener(_changed);
    super.detach();
  }
}

class _MagnetLayout extends MultiChildRenderObjectWidget {
  const _MagnetLayout({
    required this.direction,
    required this.spacing,
    required this.pull,
    required this.meltRadius,
    required this.textDirection,
    required super.children,
  });

  final Axis direction;
  final double spacing;
  final double pull;
  final double meltRadius;
  final TextDirection textDirection;

  @override
  _RenderMagnet createRenderObject(BuildContext context) => _RenderMagnet(this);

  @override
  void updateRenderObject(BuildContext context, _RenderMagnet renderObject) =>
      renderObject.update(this);
}

class _MagnetParentData extends ContainerBoxParentData<RenderBox> {
  /// Where its glass is along the row, from its own start. A component may keep
  /// more room than it fills, for when it opens.
  double start = 0;
  double end = 0;

  /// How long that was in the last frame.
  double? length;

  /// How fast that changes, from 0 to 1.
  double stir = 0;
  double before = 0;
}

class _RenderMagnet extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _MagnetParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _MagnetParentData>,
        DebugOverflowIndicatorMixin,
        RoomCheck
    implements RenderGlassMelter {
  _RenderMagnet(this._host);

  _MagnetLayout _host;
  Duration? _then;

  /// A component that grows by this much a second pulls with all its might.
  static const double _fast = 500;

  void update(_MagnetLayout host) {
    _host = host;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _MagnetParentData) {
      child.parentData = _MagnetParentData();
    }
  }

  bool get _across => _host.direction == Axis.horizontal;
  double _along(Size size) => _across ? size.width : size.height;
  double _over(Size size) => _across ? size.height : size.width;

  static _MagnetParentData _dataOf(RenderObject child) =>
      child.parentData! as _MagnetParentData;

  double _sum(double Function(RenderBox child) of) {
    var sum = math.max(0, childCount - 1) * _host.spacing;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      sum += of(child);
    }
    return sum;
  }

  double _most(double Function(RenderBox child) of) {
    var most = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      most = math.max(most, of(child));
    }
    return most;
  }

  @override
  double computeMinIntrinsicWidth(double height) => _across
      ? _sum(
          (child) => _taken(
            child,
            child.getMinIntrinsicWidth(height),
            BoxConstraints(maxHeight: height),
          ),
        )
      : _most((child) => child.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) => _across
      ? _sum(
          (child) => _taken(
            child,
            child.getMaxIntrinsicWidth(height),
            BoxConstraints(maxHeight: height),
          ),
        )
      : _most((child) => child.getMaxIntrinsicWidth(double.infinity));

  @override
  double computeMinIntrinsicHeight(double width) => _across
      ? _most((child) => child.getMinIntrinsicHeight(double.infinity))
      : _sum(
          (child) => _taken(
            child,
            child.getMinIntrinsicHeight(width),
            BoxConstraints(maxWidth: width),
          ),
        );

  @override
  double computeMaxIntrinsicHeight(double width) => _across
      ? _most((child) => child.getMaxIntrinsicHeight(double.infinity))
      : _sum(
          (child) => _taken(
            child,
            child.getMaxIntrinsicHeight(width),
            BoxConstraints(maxWidth: width),
          ),
        );

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final loose = _loose(constraints);
    final along = _sum(
      (child) => _taken(child, _along(child.getDryLayout(loose)), loose),
    );
    final over = _most((child) => _over(child.getDryLayout(loose)));
    return constraints.constrain(
      _across ? Size(along, over) : Size(over, along),
    );
  }

  /// As in a row: no limit along it.
  BoxConstraints _loose(BoxConstraints constraints) => _across
      ? BoxConstraints(maxHeight: constraints.maxHeight)
      : BoxConstraints(maxWidth: constraints.maxWidth);

  @override
  void performLayout() {
    final loose = _loose(constraints);
    final now = SchedulerBinding.instance.currentFrameTimeStamp;
    final time = _then == null ? 0.0 : (now - _then!).inMicroseconds / 1e6;
    if (time > 0 || _then == null) _then = now;
    var stirs = false;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      child.layout(loose, parentUsesSize: true);
      final data = _dataOf(child);
      _measure(child, data);
      final length = data.end - data.start;
      if (time > 0) {
        final speed = data.length == null || time > 0.1
            ? 0.0
            : unit((length - data.length!).abs() / time / _fast);
        // Something that jumps to its size has no speed to speak of.
        data
          ..stir = math.min(speed, data.before + 0.12)
          ..before = data.stir;
        data.length = length;
      } else {
        data.length ??= length;
      }
      if (data.stir > 0) stirs = true;
    }
    final along = _sum((child) => _dataOf(child).end - _dataOf(child).start);
    final over = _most((child) => _over(child.size));
    size = constraints.constrain(
      _across ? Size(along, over) : Size(over, along),
    );
    if (stirs) {
      // Until it is still, also if nothing else moves.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (attached) markNeedsLayout();
      });
      SchedulerBinding.instance.scheduleFrame();
    }

    final flipped = _across && _host.textDirection == TextDirection.rtl;
    var at = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = _dataOf(child);
      final length = data.end - data.start;
      final start = (flipped ? size.width - at - length : at) - data.start;
      final middle = (_over(size) - _over(child.size)) / 2;
      data.offset = _across ? Offset(start, middle) : Offset(middle, start);
      at += length + _host.spacing;
    }
  }

  /// Finds how much of [child] is taken. One that opens keeps room for that.
  void _measure(RenderBox child, _MagnetParentData data) {
    data
      ..start = 0
      ..end = _along(child.size);
    final kept = _openerIn(child)?.kept;
    if (kept == null) return;
    final (room, taken) = kept;
    // Only if there is nothing else in it.
    if (room != child.size) return;
    data
      ..start = _across ? taken.left : taken.top
      ..end = _across ? taken.right : taken.bottom;
  }

  /// How much of [child] would be taken in [constraints], where it would be as
  /// long as [length].
  double _taken(RenderBox child, double length, BoxConstraints constraints) {
    final kept = _openerIn(child)?.keptIn(constraints);
    if (kept == null || (_along(kept.$1) - length).abs() > 0.01) return length;
    return _along(kept.$2);
  }

  /// What lays out the pieces of [child], if it is glass that opens.
  RenderSpringLayout? _openerIn(RenderBox child) {
    for (final shape in _group?.shapes ?? const <RenderGlassShape>[]) {
      RenderObject? above = shape;
      RenderSpringLayout? opener;
      while (above != null && above != child && above != this) {
        if (above is RenderSpringLayout && above.settled != null) {
          opener = above;
        }
        above = above.parent;
      }
      if (above == child && opener != null) return opener;
    }
    return null;
  }

  RenderGlassGroup? get _group {
    RenderObject? above = parent;
    while (above != null && above is! RenderGlassGroup) {
      above = above.parent;
    }
    return above as RenderGlassGroup?;
  }

  /// How hard [child] pulls.
  double _pullOf(RenderObject child) =>
      math.max((child as _RenderMagnetic).held.value, _dataOf(child).stir);

  int _indexOf(RenderBox child) {
    var index = 0;
    var at = firstChild;
    while (at != null && at != child) {
      index++;
      at = childAfter(at);
    }
    return index;
  }

  /// How far [child] is out of its place.
  Offset _shiftOf(RenderBox child) {
    final own = _indexOf(child);
    var shift = 0.0;
    var index = 0;
    for (var other = firstChild; other != null; other = childAfter(other)) {
      if (index != own) {
        final far = (index - own).abs();
        shift +=
            _pullOf(other) *
            _host.pull *
            (index > own ? 1 : -1) /
            // The next one comes along a little.
            math.pow(far, 1.6);
      }
      index++;
    }
    if (_across && _host.textDirection == TextDirection.rtl) shift = -shift;
    return _across ? Offset(shift, 0) : Offset(0, shift);
  }

  @override
  double meltOf(RenderObject child) => _host.meltRadius * unit(_pullOf(child));

  // A pressed button squares off, and corners melt into lumps.
  @override
  double roundOf(RenderObject child) =>
      unit((child as _RenderMagnetic).round.value);

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final place = _dataOf(child).offset + _shiftOf(child);
    transform.translateByDouble(place.dx, place.dy, 0, 1);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      context.paintChild(
        child,
        offset + _dataOf(child).offset + _shiftOf(child),
      );
    }
    assert(() {
      // Not past the room of one that opens with a bounce.
      final along = _sum((child) {
        final data = _dataOf(child);
        return math.min(data.end - data.start, _along(child.size));
      });
      debugPaintNoRoom(
        context,
        offset,
        _across ? Size(along, 0) : Size(0, along),
        'This GlassMagnet has $childCount components, which need more room than '
        'it was given. Use fewer, smaller ones or less space between them.',
        fromRight: _across && _host.textDirection == TextDirection.rtl,
      );
      return true;
    }());
  }

  // Where they are at rest, so that a finger keeps what it holds. The room that
  // one keeps to open lies on its neighbors, whose touches it doesn't take.
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (var child = lastChild; child != null; child = childBefore(child)) {
      final data = _dataOf(child);
      final at = position - data.offset;
      final along = _across ? at.dx : at.dy;
      if (along < data.start || along > data.end) continue;
      if (result.addWithPaintOffset(
        offset: data.offset,
        position: position,
        hitTest: (result, position) =>
            child!.hitTest(result, position: position),
      )) {
        return true;
      }
    }
    return false;
  }
}
