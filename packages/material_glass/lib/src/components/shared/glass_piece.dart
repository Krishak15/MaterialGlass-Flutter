// Not part of the public API.
// ignore_for_file: public_member_api_docs
// What the glass components share: laying pieces out from springs, presses,
// and the color of what sits on the glass.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../model/glass_shape.dart';
import '../../motion/glass_press.dart';
import '../../motion/glass_spring.dart';
import 'component_geometry.dart';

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
    this.onPlaced,
    this.mirror = true,
    required super.children,
  });

  /// Lays out again whenever this changes.
  final Listenable motion;

  final PieceArranger arrange;

  /// Told where each child landed, after mirroring.
  final ValueChanged<List<Rect>>? onPlaced;

  /// Whether right-to-left flips the pieces.
  final bool mirror;

  bool _flipped(BuildContext context) =>
      mirror && Directionality.of(context) == TextDirection.rtl;

  @override
  RenderSpringLayout createRenderObject(BuildContext context) =>
      RenderSpringLayout(motion, arrange, onPlaced, _flipped(context));

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSpringLayout renderObject,
  ) {
    renderObject.update(motion, arrange, onPlaced, _flipped(context));
  }
}

class SpringLayoutParentData extends ContainerBoxParentData<RenderBox> {}

class RenderSpringLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, SpringLayoutParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, SpringLayoutParentData> {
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

  PieceArrangement _arrangement(BoxConstraints constraints) {
    final children = getChildrenAsList();
    return _arrange(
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
    final placed = <Rect>[];
    var child = firstChild;
    for (final rect in arrangement.rects) {
      if (child == null) break;
      final data = child.parentData! as SpringLayoutParentData;
      child.layout(BoxConstraints.tight(rect.size));
      data.offset = _flipped
          ? Offset(arrangement.size.width - rect.right, rect.top)
          : rect.topLeft;
      placed.add(data.offset & rect.size);
      child = data.nextSibling;
    }
    assert(child == null, 'Every child needs a place.');
    _onPlaced?.call(placed);
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// Turns taps into presses. No ripple: the glass itself shows the press.
class GlassPressable extends StatefulWidget {
  const GlassPressable({
    super.key,
    required this.press,
    required this.onTap,
    required this.semantics,
    this.enabled = true,
    required this.child,
  });

  final GlassPress press;
  final VoidCallback onTap;
  final SemanticsProperties semantics;

  /// Disabled pieces let touches through and are hidden from screen readers.
  final bool enabled;

  final Widget child;

  @override
  State<GlassPressable> createState() => _GlassPressableState();
}

class _GlassPressableState extends State<GlassPressable> {
  @override
  void didUpdateWidget(GlassPressable oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Turned off under a finger: don't leave it pressed.
    if (oldWidget.enabled && !widget.enabled) widget.press.up();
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
    );
  }
}

/// Gives icons and text on the glass a color that can move with a spring.
class GlassContentColor extends StatelessWidget {
  const GlassContentColor({
    super.key,
    required this.listenable,
    required this.color,
    this.textStyle,
    this.iconSize,
    required this.child,
  });

  final Listenable listenable;
  final ValueGetter<Color> color;
  final TextStyle? textStyle;
  final double? iconSize;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: listenable,
      builder: (context, child) {
        final current = color();
        return IconTheme.merge(
          data: IconThemeData(color: current, size: iconSize),
          child: DefaultTextStyle.merge(
            style: (textStyle ?? const TextStyle()).copyWith(color: current),
            maxLines: 1,
            softWrap: false,
            child: child!,
          ),
        );
      },
      child: child,
    );
  }
}

/// Fades and shrinks what sits on the glass, along with the glass.
class GlassContentFade extends StatelessWidget {
  const GlassContentFade({
    super.key,
    required this.listenable,
    required this.opacity,
    this.scale,
    required this.child,
  });

  final Listenable listenable;
  final ValueGetter<double> opacity;
  final ValueGetter<double>? scale;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: listenable,
      builder: (context, child) => Opacity(
        opacity: unit(opacity()),
        child: Transform.scale(scale: scale?.call() ?? 1, child: child),
      ),
      child: child,
    );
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
