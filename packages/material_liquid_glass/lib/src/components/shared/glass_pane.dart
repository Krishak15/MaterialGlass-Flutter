// Not part of the public API.
// ignore_for_file: public_member_api_docs
// What dialogs, sheets, toasts and tool panels share: one pane of glass that
// comes to a place and goes away again, as a whole.
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../engine/glass_backdrop_sampler.dart';
import '../../model/glass_appearance.dart';
import '../../model/glass_shape.dart';
import '../../motion/glass_motion.dart';
import '../../motion/glass_spring.dart';
import '../../widgets/glass_flat.dart';
import '../../widgets/glass_group.dart';
import '../../widgets/glass_ink.dart';
import '../../widgets/glass_scope.dart';
import '../glass_sizes.dart';
import 'component_geometry.dart';
import 'glass_piece.dart';

/// Where a pane is, and what it may take up.
typedef PanePlace = Rect Function(Size content, Rect room);

/// The look of a pane [height] high, with a soft shadow that lifts it off what is
/// behind it.
GlassAppearance paneAppearance(double height) => kGlassButtonAppearance
    .sizedFor(height)
    .copyWith(
      shadowColor: const Color(0x29000000),
      shadowBlur: 28,
      shadowOffset: const Offset(0, 8),
    );

/// What the glass around [context] looks like, for glass that is shown on
/// another part of the widget tree, such as a route.
Widget Function(Widget child) glassSurroundings(BuildContext context) {
  final scope = GlassScopeData.of(context);
  final style = GlassTheme.of(context);
  final motion = context.getInheritedWidgetOfExactType<GlassMotion>()?.speed;
  final direction = Directionality.of(context);
  return (child) {
    Widget result = GlassTheme(style: style, child: child);
    if (motion != null) result = GlassMotion(speed: motion, child: result);
    return Directionality(
      textDirection: direction,
      child: GlassScopeData(
        source: scope.source,
        backdropId: null,
        appearance: scope.appearance,
        // Real glass, also if it is asked for from a painted button.
        config: scope.real ?? scope.config,
        child: result,
      ),
    );
  };
}

/// The part of the screen that nothing covers. The notch is from the view, as a
/// `SafeArea` above would hide it. The keyboard comes and goes while it is open.
EdgeInsets screenInsets(BuildContext context) {
  final view = MediaQueryData.fromView(View.of(context));
  return EdgeInsets.fromLTRB(
    view.viewPadding.left,
    view.viewPadding.top,
    view.viewPadding.right,
    math.max(view.viewPadding.bottom, MediaQuery.viewInsetsOf(context).bottom),
  );
}

/// A pane of glass that comes to its [place] and goes away again.
///
/// The pane and what is on it move as one piece, in the shape it has at rest. It
/// fills its parent, and only the pane takes touches.
class GlassPane extends StatefulWidget {
  const GlassPane({
    super.key,
    required this.open,
    this.onClosed,
    required this.place,
    required this.room,
    this.insets = EdgeInsets.zero,
    this.away,
    this.awayScale = 1,
    this.appearsBy,
    this.bead,
    this.thrown,
    this.moves,
    required this.corner,
    required this.tint,
    required this.content,
    this.textStyle,
    required this.appearance,
    required this.blurRadius,
    required this.enter,
    required this.leave,
    required this.child,
  });

  final bool open;

  /// Called once it is gone.
  final VoidCallback? onClosed;

  final PanePlace place;

  /// How large the content may be.
  final BoxConstraints Function(Rect room) room;

  /// The space at the edges that it keeps clear of.
  final EdgeInsets insets;

  /// How far from [place] it is when it is away. Nowhere else if null.
  final Offset Function(Rect rest, Size screen)? away;

  /// How large it is when it is away.
  final double awayScale;

  /// For glass that doesn't come from outside the screen: it comes up from
  /// nothing, and all of it is there at this share of its way. 0 is right away.
  /// Read while painting.
  final ValueGetter<double>? appearsBy;

  /// If set, it travels at this width, and only widens once it is almost there.
  final double? bead;

  /// How fast a finger threw it away, in logical pixels a second. Null if it
  /// goes by itself.
  final ValueGetter<double?>? thrown;

  /// Lays it out again, for a [place] that follows a finger.
  final Listenable? moves;

  final double corner;
  final Color tint;
  final Color content;
  final TextStyle? textStyle;
  final GlassAppearance appearance;
  final double blurRadius;
  final GlassSpring enter;
  final GlassSpring leave;
  final Widget child;

  @override
  State<GlassPane> createState() => GlassPaneState();
}

class GlassPaneState extends State<GlassPane> with TickerProviderStateMixin {
  // It always starts away, and comes if it is open.
  late final SpringValue _travel = SpringValue.flowing(this);

  /// How far it has widened from its bead.
  late final SpringValue _unroll = SpringValue.flowing(this);
  late Listenable _layout;
  late final GlassPresence _presence = GlassPresence(_travel, _share);
  bool _gone = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _listen();
    _travel.addListener(_check);
    _unroll.addListener(_check);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.open) _go();
  }

  void _listen() => _layout = Listenable.merge([_unroll, widget.moves]);

  @override
  void didUpdateWidget(GlassPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.moves, oldWidget.moves)) _listen();
    if (widget.open != oldWidget.open) _go();
  }

  GlassSpring get _spring => widget.open ? widget.enter : widget.leave;

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  void _go() {
    if (widget.open) {
      _gone = false;
      glideTo(context, _travel, 1, _spring);
      if (_still) _unroll.jumpTo(1);
      return;
    }
    final thrown = widget.thrown?.call();
    if (widget.bead == null || thrown != null || _still) {
      _leave(thrown ?? 0);
    } else {
      _unroll.animateTo(0, _spring);
    }
    _check();
  }

  void _leave(double speed) {
    if (_still) {
      _travel.jumpTo(0);
      return;
    }
    final distance = _distance;
    _travel.animateTo(
      0,
      _spring,
      velocity: distance < 1 || speed == 0 ? null : -speed / distance,
    );
  }

  /// How far a bead has come when it starts to widen.
  static const double _near = 0.78;

  /// How far it still has to narrow when it leaves.
  static const double _narrow = 0.4;

  void _check() {
    if (widget.open) {
      if (widget.bead != null && _unroll.target != 1 && _travel.value > _near) {
        _unroll.animateTo(1, widget.enter);
      }
      return;
    }
    if (_gone) return;
    if (_travel.target != 0) {
      if (_unroll.value < _narrow) _leave(0);
      return;
    }
    if (_travel.value.abs() > 0.004) return;
    _gone = true;
    widget.onClosed?.call();
  }

  @override
  void dispose() {
    _travel.dispose();
    _unroll.dispose();
    super.dispose();
  }

  // From the last layout.
  double _distance = 0;
  double _corner = 0;

  double _share() {
    final by = widget.appearsBy?.call() ?? 0;
    return by <= 0 ? 1 : unit(_travel.value / by);
  }

  GlassShapeSpec _spec() =>
      GlassShapeSpec(corners: GlassCorners.all(_corner), tint: widget.tint);

  @override
  Widget build(BuildContext context) {
    return GlassGroup(
      appearance: widget.appearance.copyWith(blurRadius: widget.blurRadius),
      presence: widget.appearsBy == null ? null : _presence,
      child: GlassShapeInk(
        builder: (context, ink) => _PaneLayout(
          state: this,
          widget: widget,
          moves: _layout,
          direction: Directionality.of(context),
          children: [
            GlassShape(spec: _spec, listenable: _travel, ink: ink),
            _content(),
          ],
        ),
      ),
    );
  }

  Widget _content() {
    Widget content = ClipRRect(
      borderRadius: BorderRadius.circular(widget.corner),
      child: GlassContentColor(
        color: () => widget.content,
        textStyle: widget.textStyle,
        iconSize: 24,
        wraps: true,
        // One pane of glass, with everything on it painted.
        child: GlassFlat(
          child: PaneUnroll(unroll: _unroll, child: widget.child),
        ),
      ),
    );
    if (widget.appearsBy != null) {
      content = GlassContentFade(
        listenable: _travel,
        // The glass is there first, so the text never lies on nothing.
        opacity: () => unit((_share() - 0.35) / 0.65),
        child: content,
      );
    }
    return IgnorePointer(
      ignoring: !widget.open,
      child: ExcludeSemantics(excluding: !widget.open, child: content),
    );
  }
}

/// How far the pane around it has widened from its bead.
class PaneUnroll extends InheritedWidget {
  const PaneUnroll({super.key, required this.unroll, required super.child});

  final SpringValue unroll;

  static SpringValue of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PaneUnroll>()!.unroll;

  @override
  bool updateShouldNotify(PaneUnroll oldWidget) =>
      !identical(unroll, oldWidget.unroll);
}

class _PaneLayout extends MultiChildRenderObjectWidget {
  const _PaneLayout({
    required this.state,
    required this.widget,
    required this.moves,
    required this.direction,
    required super.children,
  });

  final GlassPaneState state;
  final GlassPane widget;
  final Listenable moves;
  final TextDirection direction;

  @override
  RenderGlassPane createRenderObject(BuildContext context) =>
      RenderGlassPane(this);

  @override
  void updateRenderObject(BuildContext context, RenderGlassPane renderObject) =>
      renderObject.update(this);
}

class _PaneParentData extends ContainerBoxParentData<RenderBox> {}

/// Places the glass, and what is on it, and moves both as one.
class RenderGlassPane extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PaneParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PaneParentData>
    implements RenderGlassMover {
  RenderGlassPane(this._host);

  _PaneLayout _host;

  void update(_PaneLayout host) {
    if (!identical(host.moves, _host.moves) && attached) {
      _host.moves.removeListener(markNeedsLayout);
      host.moves.addListener(markNeedsLayout);
    }
    _host = host;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PaneParentData) {
      child.parentData = _PaneParentData();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _host.moves.addListener(markNeedsLayout);
    _host.state._travel.addListener(_move);
  }

  @override
  void detach() {
    _host.moves.removeListener(markNeedsLayout);
    _host.state._travel.removeListener(_move);
    super.detach();
  }

  /// A screen reader finds things where they are, and nothing off the screen.
  void _move() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  RenderBox get _glass => firstChild!;
  RenderBox get _content => lastChild!;

  static _PaneParentData _dataOf(RenderBox child) =>
      child.parentData! as _PaneParentData;

  Rect _rest = Rect.zero;
  Rect _now = Rect.zero;
  double _corner = 0;
  Offset _away = Offset.zero;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    final widget = _host.widget;
    final insets = widget.insets;
    final room = Rect.fromLTRB(
      insets.left,
      insets.top,
      math.max(insets.left, size.width - insets.right),
      math.max(insets.top, size.height - insets.bottom),
    );
    _content.layout(widget.room(room), parentUsesSize: true);
    final place = widget.place(_content.size, room);
    // Whole pixels, so text at rest is sharp.
    _rest =
        Offset(place.left.roundToDouble(), place.top.roundToDouble()) &
        place.size;
    _away = widget.away?.call(_rest, size) ?? Offset.zero;
    final roll = _host.state._unroll.value;
    _now = switch (widget.bead) {
      final bead? => Rect.fromCenter(
        center: _rest.center,
        // The bounce goes on past the open width.
        width: math.max(
          math.min(bead, _rest.width),
          mix(math.min(bead, _rest.width), _rest.width, roll),
        ),
        height: _rest.height,
      ),
      null => _rest,
    };
    _corner = math.min(widget.corner, _now.shortestSide / 2);
    _host.state
      .._corner = _corner
      .._distance = _away.distance;
    _glass.layout(BoxConstraints.tight(_now.size));
    _dataOf(_glass).offset = _now.topLeft;
    // What comes first in the text is in the bead.
    _dataOf(_content).offset = Offset(
      _host.direction == TextDirection.ltr
          ? _now.left
          : _now.right - _rest.width,
      _rest.top,
    );
  }

  /// Where it is on its way, as a move and a scale about its middle.
  Matrix4? get _way {
    final travel = _host.state._travel.value;
    if (travel == 1) return null;
    final shift = _away * (1 - travel);
    final scale = math.max(0.01, mix(_host.widget.awayScale, 1, travel));
    final middle = _rest.center;
    return Matrix4.translationValues(
      middle.dx * (1 - scale) + shift.dx,
      middle.dy * (1 - scale) + shift.dy,
      0,
    )..scaleByDouble(scale, scale, 1, 1);
  }

  @override
  Rect? destinationOf(RenderObject child) =>
      identical(child, _glass) ? _rest : null;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (BackdropSample.isLookingAhead) {
      transform.translateByDouble(_rest.left, _rest.top, 0, 1);
      return;
    }
    if (_way case final way?) transform.multiply(way);
    super.applyPaintTransform(child, transform);
  }

  final LayerHandle<ClipRRectLayer> _clip = LayerHandle<ClipRRectLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  void _paintBoth(PaintingContext context, Offset offset) {
    context.paintChild(_glass, offset + _dataOf(_glass).offset);
    final at = offset + _dataOf(_content).offset;
    if (_now.width >= _rest.width) {
      _clip.layer = null;
      context.paintChild(_content, at);
      return;
    }
    _clip.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      _now,
      RRect.fromRectAndRadius(_now, Radius.circular(_corner)),
      (context, offset) =>
          context.paintChild(_content, offset + _dataOf(_content).offset),
      oldLayer: _clip.layer,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final way = _way;
    if (way == null) {
      _paintBoth(context, offset);
    } else {
      context.pushTransform(needsCompositing, offset, way, _paintBoth);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    bool both(BoxHitTestResult result, Offset position) =>
        _now.contains(position) &&
        result.addWithPaintOffset(
          offset: _dataOf(_content).offset,
          position: position,
          hitTest: (result, position) =>
              _content.hitTest(result, position: position),
        );
    final way = _way;
    return way == null
        ? both(result, position)
        : result.addWithPaintTransform(
            transform: way,
            position: position,
            hitTest: both,
          );
  }
}
