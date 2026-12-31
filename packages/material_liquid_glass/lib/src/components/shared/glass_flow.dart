// Not part of the public API.
// ignore_for_file: public_member_api_docs
// What dialogs, sheets, toasts and tool panels share: one pane of glass that
// flows out of a place and lands in another.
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
import 'component_geometry.dart';
import 'glass_piece.dart';

/// Where a pane is, and what it may take up.
typedef FlowPlace = Rect Function(Size content, Rect room);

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
        config: scope.config,
        child: result,
      ),
    );
  };
}

/// The part of the screen that nothing covers, from the view: a `SafeArea`
/// above would hide the insets.
EdgeInsets screenInsets(BuildContext context) {
  final view = MediaQueryData.fromView(View.of(context));
  return EdgeInsets.fromLTRB(
    view.viewPadding.left,
    view.viewPadding.top,
    view.viewPadding.right,
    math.max(view.viewPadding.bottom, view.viewInsets.bottom),
  );
}

/// A pane of glass that flows out of [from] and lands in [place].
///
/// It fills its parent, and only the pane takes touches.
class GlassFlow extends StatefulWidget {
  const GlassFlow({
    super.key,
    required this.open,
    this.onClosed,
    required this.from,
    this.neck = false,
    required this.place,
    required this.room,
    this.insets = EdgeInsets.zero,
    this.anchor = Alignment.center,
    this.moves,
    required this.corner,
    required this.tint,
    required this.content,
    this.textStyle,
    required this.blurRadius,
    required this.appearance,
    this.stiffness = 280,
    this.damping = 0.7,
    this.travelMergeRadius = 60,
    required this.child,
  });

  final bool open;

  /// Called once it has gone back in.
  final VoidCallback? onClosed;

  /// Where it comes out of, and goes back to.
  final Rect Function(Rect room) from;

  /// Whether a drop stays behind in [from] and lets go of the pane on its way.
  final bool neck;

  final FlowPlace place;

  /// How large the content may be.
  final BoxConstraints Function(Rect room) room;

  /// The space at the edges that it keeps clear of.
  final EdgeInsets insets;

  /// The side that stays put while the pane unrolls.
  final Alignment anchor;

  /// Lays it out again, for a [place] that follows a finger.
  final Listenable? moves;

  final double corner;
  final Color tint;
  final Color content;
  final TextStyle? textStyle;
  final double blurRadius;
  final GlassAppearance appearance;
  final double stiffness;
  final double damping;
  final double travelMergeRadius;
  final Widget child;

  @override
  State<GlassFlow> createState() => GlassFlowState();
}

class GlassFlowState extends State<GlassFlow> with TickerProviderStateMixin {
  // It always starts closed, and flows out if it is open.
  late final SpringValue _progress = SpringValue.flowing(this);
  late final SpringValue _unroll = SpringValue.flowing(this);
  late final SpringValue _sharp = SpringValue.flowing(this);
  late Listenable _travel;
  bool _gone = false;

  /// How far it is on its way, for what fades along with it.
  SpringValue get progress => _progress;

  @override
  void initState() {
    super.initState();
    _listen();
    _progress.addListener(_check);
    _unroll.addListener(_check);
  }

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.open) _go();
  }

  void _listen() =>
      _travel = Listenable.merge([_progress, _unroll, widget.moves]);

  @override
  void didUpdateWidget(GlassFlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.moves, oldWidget.moves)) _listen();
    if (widget.open != oldWidget.open) _go();
  }

  void _go() {
    final open = widget.open;
    final target = open ? 1.0 : 0.0;
    if (open) _gone = false;
    void glide(SpringValue value, double damping, double pace) => glideTo(
      context,
      value,
      target,
      GlassSpring(
        damping: open ? damping : 1,
        stiffness: widget.stiffness * pace,
      ),
    );
    glide(_progress, widget.damping, 1);
    // The drop comes out first, and then opens up.
    glide(_unroll, widget.damping, open ? 0.7 : 1.5);
    glide(_sharp, 1, open ? 0.65 : 1.8);
    _check();
  }

  void _check() {
    if (widget.open || _gone) return;
    if (_progress.value.abs() > 0.004 || _unroll.value.abs() > 0.004) return;
    _gone = true;
    widget.onClosed?.call();
  }

  @override
  void dispose() {
    _progress.dispose();
    _unroll.dispose();
    _sharp.dispose();
    super.dispose();
  }

  /// The corner of the pane on its way, set in layout.
  double _corner = 0;

  double get _merge {
    if (!widget.neck) return 0;
    final t = unit(_progress.value);
    return widget.travelMergeRadius * 4 * t * (1 - t);
  }

  GlassShapeSpec _paneSpec() {
    final t = unit(_progress.value);
    return GlassShapeSpec(
      corners: GlassCorners.all(_corner),
      tint: widget.tint,
      // It is nothing before it comes out, and grows to its size on the way.
      scale: unit(t / 0.25),
      mergeRadius: _merge,
    );
  }

  /// The drop that stays behind. Gone at both ends.
  GlassShapeSpec _dropSpec() {
    final t = unit(_progress.value);
    return GlassShapeSpec(
      corners: const GlassCorners.all(1000),
      tint: widget.tint,
      scale: widget.neck ? unit(t / 0.1) * unit((0.75 - t) / 0.55) : 0,
      mergeRadius: _merge,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _progress,
      builder: (context, child) => GlassGroup(
        appearance: widget.appearance.copyWith(
          blurRadius: mix(
            widget.appearance.blurRadius,
            widget.blurRadius,
            unit(_progress.value),
          ),
        ),
        child: child!,
      ),
      child: GlassShapeInk(
        builder: (context, ink) => _FlowLayout(
          motion: _travel,
          progress: _progress,
          unroll: _unroll,
          widget: widget,
          onCorner: (corner) => _corner = corner,
          children: [
            GlassShape(spec: _dropSpec, listenable: _progress, ink: ink),
            GlassShape(spec: _paneSpec, listenable: _travel, ink: ink),
            _content(),
          ],
        ),
      ),
    );
  }

  Widget _content() => ListenableBuilder(
    listenable: _sharp,
    builder: (context, child) {
      final usable = widget.open && _sharp.value > 0.3;
      return IgnorePointer(
        ignoring: !usable,
        child: ExcludeSemantics(excluding: !usable, child: child),
      );
    },
    child: GlassContentFade(
      listenable: _sharp,
      opacity: () => unit((_sharp.value - 0.05) / 0.6),
      blur: () => 9 * unit(1 - _sharp.value),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.corner),
        child: GlassContentColor(
          color: () => widget.content,
          textStyle: widget.textStyle,
          iconSize: 24,
          wraps: true,
          // One pane of glass, with everything on it painted.
          child: GlassFlat(child: widget.child),
        ),
      ),
    ),
  );
}

class _FlowLayout extends MultiChildRenderObjectWidget {
  const _FlowLayout({
    required this.motion,
    required this.progress,
    required this.unroll,
    required this.widget,
    required this.onCorner,
    required super.children,
  });

  final Listenable motion;
  final SpringValue progress;
  final SpringValue unroll;
  final GlassFlow widget;
  final ValueSetter<double> onCorner;

  @override
  RenderGlassFlow createRenderObject(BuildContext context) =>
      RenderGlassFlow(this);

  @override
  void updateRenderObject(BuildContext context, RenderGlassFlow renderObject) =>
      renderObject.update(this);
}

class _FlowParentData extends ContainerBoxParentData<RenderBox> {}

/// Places the drop, the pane, and what is on it.
///
/// The content is laid out at its open size, and scaled along with the glass.
class RenderGlassFlow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FlowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FlowParentData>
    implements RenderGlassMover {
  RenderGlassFlow(this._host);

  _FlowLayout _host;

  void update(_FlowLayout host) {
    if (!identical(host.motion, _host.motion) && attached) {
      _host.motion.removeListener(markNeedsLayout);
      host.motion.addListener(markNeedsLayout);
    }
    _host = host;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FlowParentData) {
      child.parentData = _FlowParentData();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _host.motion.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _host.motion.removeListener(markNeedsLayout);
    super.detach();
  }

  RenderBox get _drop => firstChild!;
  RenderBox get _pane => childAfter(_drop)!;
  RenderBox get _content => lastChild!;

  static _FlowParentData _dataOf(RenderBox child) =>
      child.parentData! as _FlowParentData;

  Rect _open = Rect.zero;
  Rect _window = Rect.zero;
  double _scale = 1;
  double _corner = 0;
  double _inset = 0;

  /// Where the pane comes to rest.
  Rect get open => _open;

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
    final content = _content.size;
    final place = widget.place(content, room);
    // Whole pixels, so text at rest is sharp.
    final still = _host.progress.value == 1 && _host.unroll.value == 1;
    _open = still
        ? Offset(place.left.roundToDouble(), place.top.roundToDouble()) &
              place.size
        : place;
    final from = widget.from(room);
    final travel = _host.progress.value;
    final roll = _host.unroll.value;
    // The bounce goes on past the open size.
    final between = Rect.lerp(from, _open, travel)!;
    final height = math.max(0.0, mix(from.height, _open.height, roll));
    final at = (widget.anchor.y + 1) / 2;
    final hold = mix(between.top, between.bottom, at);
    final now = Rect.fromLTWH(
      between.left,
      hold - height * at,
      math.max(0, between.width),
      height,
    );
    // Round at first, and open at its own corner.
    _corner = mix(now.shortestSide / 2, widget.corner, unit(roll));
    _host.onCorner(_corner);
    _pane.layout(BoxConstraints.tight(now.size));
    _dataOf(_pane).offset = now.topLeft;
    _drop.layout(BoxConstraints.tight(from.size));
    _dataOf(_drop).offset = from.topLeft;

    // In from the edge of the glass, which is round and see-through there.
    _inset = 6 * (1 - unit(roll));
    _window = now.width > 2 * _inset && now.height > 2 * _inset
        ? now.deflate(_inset)
        : Rect.zero;
    final across = _open.width == 0 ? 1.0 : now.width / _open.width;
    final down = _open.height == 0 ? 1.0 : now.height / _open.height;
    final scale = math.max(0.05, (across + down) / 2);
    _scale = (scale - 1).abs() < 0.001 ? 1 : scale;
    _dataOf(_content).offset = Offset(
      now.center.dx - content.width * _scale / 2,
      mix(now.top, now.bottom - content.height * _scale, at),
    );
  }

  @override
  Rect? destinationOf(RenderObject child) =>
      identical(child, _pane) ? _open : null;

  Matrix4 get _contentScale => Matrix4.diagonal3Values(_scale, _scale, 1);

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final isContent = identical(child, _content);
    if (isContent && BackdropSample.isLookingAhead) {
      transform.translateByDouble(_open.left, _open.top, 0, 1);
      return;
    }
    super.applyPaintTransform(child, transform);
    if (isContent && _scale != 1) transform.multiply(_contentScale);
  }

  final LayerHandle<ClipRRectLayer> _clip = LayerHandle<ClipRRectLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  void _paintContent(PaintingContext context, Offset offset) {
    final place = offset + _dataOf(_content).offset;
    if (_scale == 1) {
      context.paintChild(_content, place);
      return;
    }
    context.pushTransform(
      needsCompositing,
      place,
      _contentScale,
      (context, offset) => context.paintChild(_content, offset),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    context
      ..paintChild(_drop, offset + _dataOf(_drop).offset)
      ..paintChild(_pane, offset + _dataOf(_pane).offset);
    if (_window.width >= _content.size.width * _scale - 0.5 &&
        _window.height >= _content.size.height * _scale - 0.5) {
      _clip.layer = null;
      _paintContent(context, offset);
      return;
    }
    _clip.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      _window,
      RRect.fromRectAndRadius(
        _window,
        Radius.circular(math.max(0, _corner - _inset)),
      ),
      _paintContent,
      oldLayer: _clip.layer,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      _window.contains(position) &&
      result.addWithPaintTransform(
        transform: Matrix4.translationValues(
          _dataOf(_content).offset.dx,
          _dataOf(_content).offset.dy,
          0,
        )..multiply(_contentScale),
        position: position,
        hitTest: (result, position) =>
            _content.hitTest(result, position: position),
      );
}
