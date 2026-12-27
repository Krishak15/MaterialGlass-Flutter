// Ported from GlassShrink.kt.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Shrinks the glass below it away, and grows it back in, without touching
/// layout. What is on the glass fades along.
///
/// Use it to bring whole components in and out, such as when one screen makes
/// way for another. Don't put glass in an `Opacity`: many engines can't see the
/// backdrop from inside one.
class GlassShrink extends SingleChildRenderObjectWidget {
  /// Shrinks [child] to [scale], from 1 (as laid out) to 0 (gone).
  const GlassShrink({
    super.key,
    required this.scale,
    this.aboutEachCenter = false,
    super.child,
  });

  /// How large the glass is. It is read while painting, so an animation rebuilds
  /// nothing.
  final Animation<double> scale;

  /// Whether each glass surface below shrinks about its own middle, and not
  /// about the middle of this widget. Suits a component that is laid out larger
  /// than its glass, such as a closed FAB menu.
  final bool aboutEachCenter;

  @override
  RenderGlassShrink createRenderObject(BuildContext context) =>
      RenderGlassShrink(scale, aboutEachCenter);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderGlassShrink renderObject,
  ) {
    renderObject.update(scale, aboutEachCenter);
  }
}

/// Paints its child at a scale and tells the glass below when it changes.
class RenderGlassShrink extends RenderProxyBox implements Listenable {
  /// Creates a shrink that follows an animation.
  RenderGlassShrink(this._scale, this._aboutEachCenter)
    : _gone = _scale.value <= 0;

  Animation<double> _scale;
  bool _aboutEachCenter;
  // Not a mixin: its dispose would hide that of the render object.
  final _Changes _changes = _Changes();
  bool _gone;

  @override
  void addListener(VoidCallback listener) => _changes.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _changes.removeListener(listener);

  @override
  void dispose() {
    _changes.dispose();
    super.dispose();
  }

  /// How large the glass is, never below 0.
  double get scale => _scale.value < 0 ? 0 : _scale.value;

  /// Whether each surface shrinks by itself.
  bool get aboutEachCenter => _aboutEachCenter;

  /// Takes over new settings from the widget.
  void update(Animation<double> scale, bool aboutEachCenter) {
    if (!identical(scale, _scale)) {
      if (attached) _scale.removeListener(_changed);
      _scale = scale;
      if (attached) _scale.addListener(_changed);
    }
    _aboutEachCenter = aboutEachCenter;
    _changed();
  }

  void _changed() {
    markNeedsPaint();
    if (_gone != (scale == 0)) {
      _gone = scale == 0;
      markNeedsSemanticsUpdate();
    }
    _changes.tell();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _scale.addListener(_changed);
  }

  @override
  void detach() {
    _scale.removeListener(_changed);
    super.detach();
  }

  /// A scale by [scale] about [pivot].
  static Matrix4 about(Offset pivot, double scale) => Matrix4.translationValues(
    pivot.dx * (1 - scale),
    pivot.dy * (1 - scale),
    0,
  )..scaleByDouble(scale, scale, 1, 1);

  Matrix4? get _transform => _aboutEachCenter || scale == 1
      ? null
      : about(size.center(Offset.zero), scale);

  // A screen reader doesn't find what has shrunk away.
  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (scale > 0) super.visitChildrenForSemantics(visitor);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_transform case final own?) transform.multiply(own);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (scale == 0) return false;
    final own = _transform;
    if (own == null) return super.hitTestChildren(result, position: position);
    return result.addWithPaintTransform(
      transform: own,
      position: position,
      hitTest: (result, position) =>
          super.hitTestChildren(result, position: position),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final own = _transform;
    if (scale == 0) {
      layer = null;
    } else if (own == null) {
      layer = null;
      super.paint(context, offset);
    } else {
      layer = context.pushTransform(
        needsCompositing,
        offset,
        own,
        super.paint,
        oldLayer: layer is TransformLayer ? layer as TransformLayer? : null,
      );
    }
  }
}

class _Changes extends ChangeNotifier {
  void tell() => notifyListeners();
}
