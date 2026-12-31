// Not part of the public API.
// ignore_for_file: public_member_api_docs
// What the glass components share: laying pieces out from springs, presses,
// and the color of what sits on the glass.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../model/glass_shape.dart';
import '../../model/glass_style.dart';
import '../../motion/glass_press.dart';
import '../../motion/glass_spring.dart';
import '../../widgets/glass_group.dart';
import '../../widgets/glass_ink.dart';
import 'component_geometry.dart';
import 'glass_focus.dart';

/// Material 3's standard motion scheme: the same timing as the expressive
/// one, with almost no overshoot. For controls that stay put.
abstract final class GlassStandardMotion {
  static const fastSpatial = GlassSpring(damping: 0.9, stiffness: 1400);
  static const slowSpatial = GlassSpring(damping: 0.9, stiffness: 300);

  /// Neighbors giving way without a bounce.
  static const shove = GlassSpring(damping: 0.9, stiffness: 150);
}

/// [color] as a glass tint. Clear stays clear.
Color glassTint(Color color, double tintAlpha) =>
    color.withValues(alpha: color.a * tintAlpha);

GlassCorners lerpCorners(GlassCorners a, GlassCorners b, double t) {
  return GlassCorners(
    topStart: mix(a.topStart, b.topStart, t),
    topEnd: mix(a.topEnd, b.topEnd, t),
    bottomEnd: mix(a.bottomEnd, b.bottomEnd, t),
    bottomStart: mix(a.bottomStart, b.bottomStart, t),
  );
}

/// Moves [value] to [target], at once when the phone asks for less motion.
void glideTo(
  BuildContext context,
  SpringValue value,
  double target,
  GlassSpring spring,
) {
  if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
    value.jumpTo(target);
  } else {
    value.animateTo(target, spring);
  }
}

/// Whether [value] is about where it is going. Room is checked only then, as a
/// parent may grow along with what is in it.
bool arrived(SpringValue value) => (value.value - value.target).abs() < 0.01;

/// Places the pieces. [naturalWidth] gives the width a child would like.
typedef PieceArranger = PieceArrangement Function(
  BoxConstraints constraints,
  double Function(int index) naturalWidth,
);

/// Lays its children out from springs, without rebuilding any widget.
class SpringLayout extends MultiChildRenderObjectWidget {
  const SpringLayout({
    super.key,
    required this.motion,
    required this.arrange,
    this.settled,
    this.onPlaced,
    this.mirror = true,
    this.keepLast = false,
    this.needs,
    this.overflowHint = '',
    required super.children,
  });

  /// Lays out again whenever this changes.
  final Listenable motion;

  final PieceArranger arrange;

  /// Where the pieces go once the springs are done, for glass that opens. Its
  /// colors are those for there.
  final PieceArranger? settled;

  /// Told where each child landed, after mirroring.
  final ValueChanged<List<Rect>>? onPlaced;

  /// Whether right-to-left flips the pieces.
  final bool mirror;

  /// Whether pieces that are too tall for the room move up until the bottom of
  /// the last one fits, and run off the top.
  final bool keepLast;

  /// The room it needs. In debug builds, having less shows Flutter's overflow
  /// stripes and an error. A side of 0 isn't checked, and nothing is if null.
  ///
  /// Springs overshoot, so this shouldn't follow them past their targets.
  final Size Function(PieceArrangement arranged, BoxConstraints constraints)?
  needs;

  /// What to do about too little room.
  final String overflowHint;

  bool _flipped(BuildContext context) =>
      mirror && Directionality.of(context) == TextDirection.rtl;

  @override
  RenderSpringLayout createRenderObject(BuildContext context) =>
      RenderSpringLayout(motion, arrange, onPlaced, _flipped(context))
        ..settled = settled
        ..keepLast = keepLast
        ..needs = needs
        ..overflowHint = overflowHint;

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSpringLayout renderObject,
  ) {
    renderObject
      ..settled = settled
      ..keepLast = keepLast
      ..needs = needs
      ..overflowHint = overflowHint
      ..update(motion, arrange, onPlaced, _flipped(context));
  }
}

class SpringLayoutParentData extends ContainerBoxParentData<RenderBox> {
  /// Where it comes to rest.
  Rect? rest;
}

class RenderSpringLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, SpringLayoutParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, SpringLayoutParentData>,
        DebugOverflowIndicatorMixin,
        RoomCheck
    implements RenderGlassMover {
  RenderSpringLayout(
    this._motion,
    this._arrange,
    this._onPlaced,
    this._flipped,
  );

  Listenable _motion;
  PieceArranger _arrange;
  ValueChanged<List<Rect>>? _onPlaced;
  bool _flipped;

  // Set along with [update], which lays out again.
  PieceArranger? settled;
  bool keepLast = false;
  Size Function(PieceArrangement arranged, BoxConstraints constraints)? needs;
  String overflowHint = '';
  Size? _needed;

  /// The room that glass which opens keeps for that, and where in it the pieces
  /// are now. A parent further up may read it while it lays out.
  (Size, Rect)? kept;

  void update(
    Listenable motion,
    PieceArranger arrange,
    ValueChanged<List<Rect>>? onPlaced,
    bool flipped,
  ) {
    if (!identical(motion, _motion)) {
      if (attached) _motion.removeListener(markNeedsLayout);
      _motion = motion;
      if (attached) _motion.addListener(markNeedsLayout);
    }
    _arrange = arrange;
    _onPlaced = onPlaced;
    _flipped = flipped;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! SpringLayoutParentData) {
      child.parentData = SpringLayoutParentData();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _motion.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _motion.removeListener(markNeedsLayout);
    super.detach();
  }

  PieceArrangement _arrangement(
    BoxConstraints constraints, [
    PieceArranger? arrange,
  ]) {
    final children = getChildrenAsList();
    return (arrange ?? _arrange)(
      constraints,
      (index) => children[index].getMaxIntrinsicWidth(double.infinity),
    );
  }

  Size _naturalSize() => _arrangement(const BoxConstraints()).size;

  @override
  double computeMinIntrinsicWidth(double height) => _naturalSize().width;

  @override
  double computeMaxIntrinsicWidth(double height) => _naturalSize().width;

  @override
  double computeMinIntrinsicHeight(double width) => _naturalSize().height;

  @override
  double computeMaxIntrinsicHeight(double width) => _naturalSize().height;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(_arrangement(constraints).size);

  @override
  void performLayout() {
    final arrangement = _arrangement(constraints);
    size = constraints.constrain(arrangement.size);
    assert(() {
      _needed = needs?.call(arrangement, constraints);
      return true;
    }());
    final places = _places(arrangement.rects);
    final rest = switch (settled) {
      final settled? => _places(_arrangement(constraints, settled).rects),
      null => null,
    };
    final placed = <Rect>[];
    var child = firstChild;
    for (final (i, place) in places.indexed) {
      if (child == null) break;
      final data = child.parentData! as SpringLayoutParentData;
      child.layout(BoxConstraints.tight(place.size));
      data
        ..offset = place.topLeft
        ..rest = rest?[i];
      placed.add(place);
      child = data.nextSibling;
    }
    assert(child == null, 'Every child needs a place.');
    kept = _keeps(constraints) && placed.isNotEmpty
        ? (size, placed.reduce((a, b) => a.expandToInclude(b)))
        : null;
    _onPlaced?.call(placed);
  }

  // In a box of a fixed size, nobody further up would hear of a change.
  bool _keeps(BoxConstraints constraints) =>
      settled != null && !constraints.isTight;

  /// What [kept] would be in [constraints], but not where in it the pieces are.
  (Size, Size)? keptIn(BoxConstraints constraints) {
    if (!_keeps(constraints)) return null;
    final arrangement = _arrangement(constraints);
    if (arrangement.rects.isEmpty) return null;
    return (
      constraints.constrain(arrangement.size),
      arrangement.rects.reduce((a, b) => a.expandToInclude(b)).size,
    );
  }

  /// Where [rects] are in [size].
  List<Rect> _places(List<Rect> rects) {
    final lift = keepLast
        ? math.max(0.0, rects.last.bottom - constraints.maxHeight)
        : 0.0;
    return [
      for (final rect in rects)
        (_flipped
                // From the end of the room and not of the pieces: the start
                // stays on screen with too little room, and in place with too
                // much.
                ? Offset(size.width - rect.right, rect.top - lift)
                : rect.topLeft.translate(0, -lift)) &
            rect.size,
    ];
  }

  @override
  Rect? destinationOf(RenderObject child) =>
      (child.parentData! as SpringLayoutParentData).rest;

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
    assert(() {
      if (_needed case final needed?) {
        debugPaintNoRoom(
          context,
          offset,
          needed,
          overflowHint,
          fromBottom: keepLast,
          fromRight: _flipped,
        );
      }
      return true;
    }());
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// Shows a developer that a component has too little room.
///
/// The components don't shrink or scroll, so without this the rest would run
/// off the screen without a word.
mixin RoomCheck on RenderBox, DebugOverflowIndicatorMixin {
  /// Paints Flutter's overflow stripes, and reports an error once, if
  /// [needed] is more than the constraints give. Only call it from an assert.
  void debugPaintNoRoom(
    PaintingContext context,
    Offset offset,
    Size needed,
    String hint, {
    bool fromBottom = false,
    bool fromRight = false,
  }) {
    // Nothing to see, so nothing is missing. Row does the same.
    if (size.isEmpty) return;
    const slack = 0.01;
    final room = Size(
      math.min(needed.width, constraints.maxWidth),
      math.min(needed.height, constraints.maxHeight),
    );
    final short = needed - room as Offset;
    if (short.dx <= slack && short.dy <= slack) return;
    // Stripes need an area to go in, also when only one side is checked.
    final area = Size(
      needed.width == 0 ? size.width : room.width,
      needed.height == 0 ? size.height : room.height,
    );
    paintOverflowIndicator(
      context,
      offset,
      Offset.zero & area,
      Offset(fromRight ? -short.dx : 0, fromBottom ? -short.dy : 0) &
          Size(area.width + short.dx, area.height + short.dy),
      overflowHints: [ErrorDescription(hint)],
    );
  }
}

/// Checks that [child] gets the width its content would like.
class WidthCheck extends SingleChildRenderObjectWidget {
  const WidthCheck({super.key, required this.hint, super.child});

  /// What to do about too little width.
  final String hint;

  @override
  RenderWidthCheck createRenderObject(BuildContext context) =>
      RenderWidthCheck(hint);

  @override
  void updateRenderObject(BuildContext context, RenderWidthCheck renderObject) {
    renderObject.hint = hint;
  }
}

class RenderWidthCheck extends RenderProxyBox
    with DebugOverflowIndicatorMixin, RoomCheck {
  RenderWidthCheck(this.hint);

  String hint;
  double _needed = 0;

  @override
  void performLayout() {
    super.performLayout();
    assert(() {
      _needed = child?.getMaxIntrinsicWidth(double.infinity) ?? 0;
      return true;
    }());
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    assert(() {
      debugPaintNoRoom(context, offset, Size(_needed, 0), hint);
      return true;
    }());
  }
}

/// Turns taps into presses. No ripple: the glass itself shows the press.
class GlassPressable extends StatefulWidget {
  const GlassPressable({
    super.key,
    required this.press,
    required this.onTap,
    required this.semantics,
    this.enabled = true,
    this.focusNode,
    this.ringCorner,
    required this.child,
  });

  final GlassPress press;
  final VoidCallback onTap;
  final SemanticsProperties semantics;

  /// Disabled pieces let touches through and are hidden from screen readers.
  final bool enabled;

  final FocusNode? focusNode;

  /// The corner of the ring that shows the focus. Round if not given.
  final double? ringCorner;

  final Widget child;

  @override
  State<GlassPressable> createState() => _GlassPressableState();
}

class _GlassPressableState extends State<GlassPressable> {
  @override
  void didUpdateWidget(GlassPressable oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Turned off under a finger: don't leave it pressed.
    if (oldWidget.enabled && !widget.enabled) _letGo();
  }

  bool _usable = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final usable = GlassEnabled.of(context);
    if (_usable && !usable) _letGo();
    _usable = usable;
  }

  void _letGo() => widget.press
    ..hover(inside: false)
    ..up();

  void _activate() {
    widget.press
      ..down()
      ..up();
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !widget.enabled,
      child: ExcludeSemantics(
        excluding: !widget.enabled,
        child: MergeSemantics(
          child: Semantics.fromProperties(
            properties: widget.semantics,
            child: Semantics(
              enabled: _usable ? null : false,
              child: GlassFocusable(
                enabled: widget.enabled,
                focusNode: widget.focusNode,
                corner: widget.ringCorner,
                onActivate: _activate,
                onHover: (inside) => widget.press.hover(inside: inside),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (_) {
                    if (widget.enabled) widget.press.down();
                  },
                  onTapUp: (_) => widget.press.up(),
                  onTapCancel: () => widget.press.up(),
                  onTap: () {
                    if (widget.enabled) widget.onTap();
                  },
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Gives icons and text on the glass a color that can move with a spring.
class GlassContentColor extends StatelessWidget {
  const GlassContentColor({
    super.key,
    this.listenable,
    required this.color,
    this.textStyle,
    this.iconSize,
    this.overflow,
    this.marked,
    this.accent,
    this.own = false,
    this.wraps = false,
    required this.child,
  });

  final Listenable? listenable;
  final ValueGetter<Color> color;

  /// How far it is on a mark, from 0 to 1.
  final ValueGetter<double>? marked;

  /// How far its glass has a tint of its own that [color] goes with.
  final ValueGetter<double>? accent;

  /// Whether [color] is what it takes on any glass.
  final bool own;

  /// Whether text may take more than one line.
  final bool wraps;

  /// What text does with too little width. It is cut off if not given.
  final TextOverflow? overflow;
  final TextStyle? textStyle;
  final double? iconSize;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ink = GlassInkScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([listenable, ink]),
      builder: (context, child) {
        final current = ink == null || own
            ? color()
            : ink.content(
                color(),
                marked: marked?.call() ?? 0,
                accent: accent?.call() ?? 0,
              );
        return IconTheme.merge(
          data: IconThemeData(color: current, size: iconSize),
          child: DefaultTextStyle.merge(
            style: (textStyle ?? const TextStyle()).copyWith(color: current),
            maxLines: wraps ? null : 1,
            softWrap: wraps,
            overflow: overflow,
            child: child!,
          ),
        );
      },
      child: child,
    );
  }
}

/// Colors icons that bring their own color, but only where the glass decides.
class GlassContentTint extends StatelessWidget {
  const GlassContentTint({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final style = GlassInkScope.of(context)?.style;
    if (style == null || style.content == GlassContentMode.themed) {
      return child;
    }
    return GlassContentColor(color: () => style.lightContent, child: child);
  }
}

/// Gives what paints on the glass the colors that suit it.
class GlassInkBuilder extends StatelessWidget {
  const GlassInkBuilder({super.key, required this.builder});

  /// `mark` turns the color of a mark under a selected item into the one to
  /// paint, `content` does so for text and lines, and `solid` for something like
  /// the thumb of a switch.
  final Widget Function(
    BuildContext context,
    Color Function(Color own) mark,
    Color Function(Color own) content,
    Color Function(Color own) solid,
  )
  builder;

  static Color _own(Color color) => color;

  @override
  Widget build(BuildContext context) {
    final ink = GlassInkScope.of(context);
    if (ink == null) return builder(context, _own, _own, _own);
    return ListenableBuilder(
      listenable: ink,
      builder: (context, _) =>
          builder(context, ink.mark, ink.content, ink.solid),
    );
  }
}

/// Fades, shrinks and blurs what sits on the glass, along with the glass.
///
/// It is a layer of its own only while it is see-through or blurred. Layers cost browsers a
/// lot.
class GlassContentFade extends SingleChildRenderObjectWidget {
  const GlassContentFade({
    super.key,
    required this.listenable,
    required this.opacity,
    this.scale,
    this.blur,
    required Widget super.child,
  });

  final Listenable listenable;

  /// Read while painting, as is [scale].
  final ValueGetter<double> opacity;
  final ValueGetter<double>? scale;

  /// The sigma of a blur, in logical pixels.
  final ValueGetter<double>? blur;

  @override
  RenderGlassContentFade createRenderObject(BuildContext context) =>
      RenderGlassContentFade(listenable, opacity, scale, blur);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderGlassContentFade renderObject,
  ) => renderObject.update(listenable, opacity, scale, blur);
}

class RenderGlassContentFade extends RenderProxyBox {
  RenderGlassContentFade(
    this._listenable,
    this._readOpacity,
    this._readScale, [
    this._readBlur,
  ]);

  Listenable _listenable;
  ValueGetter<double> _readOpacity;
  ValueGetter<double>? _readScale;
  ValueGetter<double>? _readBlur;
  late double _opacity = unit(_readOpacity());
  late double _scale = _readScale?.call() ?? 1;
  late double _blur = _blurNow();

  /// Too little to see is none, so the layer can go.
  double _blurNow() {
    final blur = _readBlur?.call() ?? 0;
    return blur < 0.1 ? 0 : blur;
  }

  void update(
    Listenable listenable,
    ValueGetter<double> opacity,
    ValueGetter<double>? scale, [
    ValueGetter<double>? blur,
  ]) {
    if (!identical(listenable, _listenable)) {
      if (attached) _listenable.removeListener(_read);
      _listenable = listenable;
      if (attached) _listenable.addListener(_read);
    }
    _readOpacity = opacity;
    _readScale = scale;
    _readBlur = blur;
    _read();
  }

  void _read() {
    final opacity = unit(_readOpacity());
    final scale = _readScale?.call() ?? 1;
    final blur = _blurNow();
    if (opacity == _opacity && scale == _scale && blur == _blur) return;
    final layered = alwaysNeedsCompositing;
    final hidden = _opacity == 0;
    _opacity = opacity;
    _scale = scale;
    _blur = blur;
    if (layered != alwaysNeedsCompositing) markNeedsCompositingBitsUpdate();
    if (hidden != (opacity == 0)) markNeedsSemanticsUpdate();
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _listenable.addListener(_read);
    _read();
  }

  @override
  void detach() {
    _listenable.removeListener(_read);
    super.detach();
  }

  @override
  bool get alwaysNeedsCompositing =>
      child != null && _opacity > 0 && (_opacity < 1 || _blur > 0);

  Matrix4 get _transform {
    final center = size.center(Offset.zero);
    return Matrix4.translationValues(
      center.dx * (1 - _scale),
      center.dy * (1 - _scale),
      0,
    )..scaleByDouble(_scale, _scale, 1, 1);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null || _opacity == 0) return;
    if (_opacity == 1) {
      _paintBlurred(context, offset);
    } else {
      context.pushOpacity(offset, (_opacity * 255).round(), _paintBlurred);
    }
  }

  void _paintBlurred(PaintingContext context, Offset offset) {
    if (_blur == 0) {
      _paintScaled(context, offset);
      return;
    }
    context.pushLayer(
      ImageFilterLayer(
        imageFilter: ui.ImageFilter.blur(
          sigmaX: _blur,
          sigmaY: _blur,
          tileMode: TileMode.decal,
        ),
      ),
      _paintScaled,
      offset,
    );
  }

  void _paintScaled(PaintingContext context, Offset offset) {
    if (_scale == 1) {
      super.paint(context, offset);
    } else {
      context.pushTransform(needsCompositing, offset, _transform, super.paint);
    }
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_scale != 1) transform.multiply(_transform);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(
        transform: _scale == 1 ? null : _transform,
        position: position,
        hitTest: (result, position) =>
            super.hitTestChildren(result, position: position),
      );

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_opacity > 0) super.visitChildrenForSemantics(visitor);
  }
}

/// Lets content keep its own width and spill evenly past a squeezed piece,
/// instead of being crushed.
class GlassSpill extends StatelessWidget {
  const GlassSpill({
    super.key,
    this.alignment = Alignment.center,
    required this.child,
  });

  final AlignmentGeometry alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return OverflowBox(
      alignment: alignment,
      minWidth: 0,
      maxWidth: double.infinity,
      minHeight: 0,
      maxHeight: double.infinity,
      child: child,
    );
  }
}

/// Like [GlassSpill], but its content gets no wider than [room].
class GlassRoomSpill extends SingleChildRenderObjectWidget {
  const GlassRoomSpill({
    super.key,
    this.alignment = Alignment.center,
    required this.room,
    super.child,
  });

  final AlignmentGeometry alignment;

  /// Read in layout.
  final ValueGetter<double> room;

  @override
  RenderGlassRoomSpill createRenderObject(BuildContext context) =>
      RenderGlassRoomSpill(room, alignment, Directionality.of(context));

  @override
  void updateRenderObject(
    BuildContext context,
    RenderGlassRoomSpill renderObject,
  ) {
    renderObject
      ..room = room
      ..alignment = alignment
      ..textDirection = Directionality.of(context);
  }
}

class RenderGlassRoomSpill extends RenderAligningShiftedBox {
  RenderGlassRoomSpill(
    this.room,
    AlignmentGeometry alignment,
    TextDirection textDirection,
  ) : super(alignment: alignment, textDirection: textDirection, child: null);

  ValueGetter<double> room;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    final child = this.child;
    if (child == null) return;
    child.layout(BoxConstraints(maxWidth: room()), parentUsesSize: true);
    alignChild();
  }
}

/// A chevron that points down, and up when [progress] is 1.
class GlassChevronIcon extends StatelessWidget {
  const GlassChevronIcon({super.key, this.progress = 0});

  final double progress;

  @override
  Widget build(BuildContext context) => _StrokeIcon(
    turns: progress / 2,
    path: Path()
      ..moveTo(6.7, 9.3)
      ..lineTo(12, 14.6)
      ..lineTo(17.3, 9.3),
  );
}

/// A plus that turns into a cross when [progress] is 1.
class GlassAddIcon extends StatelessWidget {
  const GlassAddIcon({super.key, this.progress = 0});

  final double progress;

  @override
  Widget build(BuildContext context) => _StrokeIcon(
    turns: progress / 8,
    path: Path()
      ..moveTo(12, 5)
      ..lineTo(12, 19)
      ..moveTo(5, 12)
      ..lineTo(19, 12),
  );
}

class _StrokeIcon extends StatelessWidget {
  const _StrokeIcon({required this.turns, required this.path});

  final double turns;
  final Path path;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return Transform.rotate(
      angle: turns * 2 * 3.141592653589793,
      child: CustomPaint(
        size: Size.square(theme.size ?? 24),
        painter: _StrokePainter(path, theme.color ?? const Color(0xFF000000)),
      ),
    );
  }
}

class _StrokePainter extends CustomPainter {
  const _StrokePainter(this.path, this.color);

  final Path path;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.shortestSide / 24)
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color,
      );
  }

  @override
  bool shouldRepaint(_StrokePainter oldDelegate) => true;
}
