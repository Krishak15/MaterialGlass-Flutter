import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../model/glass_appearance.dart';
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
class GlassMagnet extends StatefulWidget {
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
  State<GlassMagnet> createState() => _GlassMagnetState();
}

class _GlassMagnetState extends State<GlassMagnet>
    with TickerProviderStateMixin {
  final List<SpringValue> _held = [];

  /// How round each is. Apart from [_held], whose bounce would show in corners.
  final List<SpringValue> _round = [];
  late Listenable _motion;

  @override
  void initState() {
    super.initState();
    _match();
  }

  @override
  void didUpdateWidget(GlassMagnet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.children.length != _held.length) _match();
  }

  void _match() {
    while (_held.length > widget.children.length) {
      _held.removeLast().dispose();
      _round.removeLast().dispose();
    }
    while (_held.length < widget.children.length) {
      _held.add(SpringValue(this));
      _round.add(SpringValue(this));
    }
    _motion = Listenable.merge([..._held, ..._round]);
  }

  @override
  void dispose() {
    for (final value in [..._held, ..._round]) {
      value.dispose();
    }
    super.dispose();
  }

  // At once, as a press squares it off faster than its neighbors come.
  static const GlassSpring _roundsUp = GlassSpring(damping: 1, stiffness: 7000);
  static const GlassSpring _squares = GlassSpring(damping: 1, stiffness: 260);

  void _press(int index, {required bool down}) {
    if (index >= _held.length) return;
    glideTo(
      context,
      _held[index],
      down ? 1 : 0,
      down ? GlassMagnetDefaults.attract : GlassMagnetDefaults.release,
    );
    glideTo(context, _round[index], down ? 1 : 0, down ? _roundsUp : _squares);
  }

  @override
  Widget build(BuildContext context) {
    return GlassGroup(
      appearance: widget.appearance ?? GlassButtonSize.medium.appearance,
      child: GlassJoin(
        child: _MagnetLayout(
          motion: _motion,
          held: _held,
          round: _round,
          direction: widget.direction,
          spacing: widget.spacing,
          pull: widget.pull * widget.spacing,
          meltRadius: widget.meltRadius,
          textDirection: Directionality.of(context),
          children: [
            for (final (i, child) in widget.children.indexed)
              Listener(
                onPointerDown: (_) => _press(i, down: true),
                onPointerUp: (_) => _press(i, down: false),
                onPointerCancel: (_) => _press(i, down: false),
                child: child,
              ),
          ],
        ),
      ),
    );
  }
}

class _MagnetLayout extends MultiChildRenderObjectWidget {
  const _MagnetLayout({
    required this.motion,
    required this.held,
    required this.round,
    required this.direction,
    required this.spacing,
    required this.pull,
    required this.meltRadius,
    required this.textDirection,
    required super.children,
  });

  final Listenable motion;
  final List<SpringValue> held;
  final List<SpringValue> round;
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
        RenderBoxContainerDefaultsMixin<RenderBox, _MagnetParentData>
    implements RenderGlassMelter {
  _RenderMagnet(this._host);

  _MagnetLayout _host;
  Duration? _then;

  /// A component that grows by this much a second pulls with all its might.
  static const double _fast = 500;

  void update(_MagnetLayout host) {
    if (!identical(host.motion, _host.motion) && attached) {
      _host.motion.removeListener(markNeedsPaint);
      host.motion.addListener(markNeedsPaint);
    }
    _host = host;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _MagnetParentData) {
      child.parentData = _MagnetParentData();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _host.motion.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _host.motion.removeListener(markNeedsPaint);
    super.detach();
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
      ? _sum((child) => child.getMinIntrinsicWidth(height))
      : _most((child) => child.getMinIntrinsicWidth(double.infinity));

  @override
  double computeMaxIntrinsicWidth(double height) => _across
      ? _sum((child) => child.getMaxIntrinsicWidth(height))
      : _most((child) => child.getMaxIntrinsicWidth(double.infinity));

  @override
  double computeMinIntrinsicHeight(double width) => _across
      ? _most((child) => child.getMinIntrinsicHeight(double.infinity))
      : _sum((child) => child.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) => _across
      ? _most((child) => child.getMaxIntrinsicHeight(double.infinity))
      : _sum((child) => child.getMaxIntrinsicHeight(width));

  Size _arranged(Size Function(RenderBox child) sizeOf) {
    final along = _sum((child) => _along(sizeOf(child)));
    final over = _most((child) => _over(sizeOf(child)));
    return _across ? Size(along, over) : Size(over, along);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final loose = _loose(constraints);
    return constraints.constrain(
      _arranged((child) => child.getDryLayout(loose)),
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

  /// Finds the glass in [child]. One without glass is as long as it is.
  void _measure(RenderBox child, _MagnetParentData data) {
    Rect? glass;
    for (final shape in _group?.shapes ?? const <RenderGlassShape>[]) {
      RenderObject? above = shape;
      while (above != null && above != child && above != this) {
        above = above.parent;
      }
      if (above != child) continue;
      final box = MatrixUtils.transformRect(
        shape.getTransformTo(child),
        Offset.zero & shape.laidOut,
      );
      glass = glass?.expandToInclude(box) ?? box;
    }
    data
      ..start = glass == null ? 0 : (_across ? glass.left : glass.top)
      ..end = glass == null
          ? _along(child.size)
          : (_across ? glass.right : glass.bottom);
  }

  RenderGlassGroup? get _group {
    RenderObject? above = parent;
    while (above != null && above is! RenderGlassGroup) {
      above = above.parent;
    }
    return above as RenderGlassGroup?;
  }

  /// How hard the component at [index] pulls.
  double _pullOf(int index, RenderBox child) => math.max(
    index < _host.held.length ? _host.held[index].value : 0,
    _dataOf(child).stir,
  );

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
            _pullOf(index, other) *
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
  double meltOf(RenderObject child) =>
      _host.meltRadius * unit(_pullOf(_indexOf(child as RenderBox), child));

  // A pressed button squares off, and corners melt into lumps.
  @override
  double roundOf(RenderObject child) {
    final index = _indexOf(child as RenderBox);
    return index < _host.round.length ? unit(_host.round[index].value) : 0;
  }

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
  }

  // Where they are at rest, so that a finger keeps what it holds.
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
