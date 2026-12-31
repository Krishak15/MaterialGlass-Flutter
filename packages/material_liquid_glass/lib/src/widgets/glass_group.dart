// The roles of GlassGroup, Modifier.glass and the drawing half of
// GlassScopeNode.kt.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../engine/capture_engine.dart';
import '../engine/engine_policy.dart';
import '../engine/filter_engine.dart';
import '../engine/glass_backdrop_source.dart';
import '../engine/glass_engine.dart';
import '../engine/glass_underlay.dart';
import '../engine/plain_engine.dart';
import '../model/glass_affine.dart';
import '../model/glass_appearance.dart';
import '../model/glass_lens.dart';
import '../model/glass_shape.dart';
import '../model/glass_style.dart';
import '../shader/glass_program.dart';
import '../shader/glass_uniforms.dart';
import 'glass_ink.dart';
import 'glass_scope.dart';
import 'glass_shrink.dart';

/// A parent that moves its children on their way to a place.
///
/// Glass that opens is measured where it is going to be, so that nothing on it
/// changes color on the way there or after it lands.
abstract interface class RenderGlassMover implements RenderObject {
  /// Where [child] comes to rest, in the space of this parent. Null if it is
  /// already there.
  Rect? destinationOf(RenderObject child);
}

/// A parent that makes some of its children melt into the shapes near them.
abstract interface class RenderGlassMelter implements RenderObject {
  /// How far the shapes in [child] reach to melt into others.
  double meltOf(RenderObject child);

  /// How far the shapes in [child] go from their own corners to half circles,
  /// from 0 to 1. Round shapes melt without lumps.
  double roundOf(RenderObject child);
}

/// Has the groups below it join the one around it, so that shapes of different
/// components can melt together.
class GlassJoin extends InheritedWidget {
  /// Joins the groups in [child] if [joins] is true.
  const GlassJoin({
    super.key,
    this.joins = true,
    this.ink,
    required super.child,
  });

  /// Whether they join.
  final bool joins;

  /// The color of what is on the shapes below, in a group that has joined.
  final GlassInk? ink;

  /// The nearest one.
  static GlassJoin? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassJoin>();

  @override
  bool updateShouldNotify(GlassJoin oldWidget) =>
      joins != oldWidget.joins || !identical(ink, oldWidget.ink);
}

/// Glass shapes that render as one surface and melt together.
///
/// Every [GlassShape] below it, at any depth, joins it. The glass is painted
/// first and [child] on top. The first eight shapes merge, and any others
/// draw on their own.
class GlassGroup extends StatefulWidget {
  /// Creates a surface for the shapes in [child].
  const GlassGroup({
    super.key,
    required this.child,
    this.mergeRadius = 0,
    this.appearance,
    this.underlay,
    this.lens,
    this.evensMelt = false,
  });

  /// Holds the [GlassShape]s, and is painted over the glass.
  final Widget child;

  /// How far apart shapes can be and still melt together. Every shape uses
  /// at least this much.
  final double mergeRadius;

  /// The look of this group, instead of the scope's.
  final GlassAppearance? appearance;

  /// Set if this glass lies on that of the group around it, and bends it.
  @internal
  final GlassUnderlay? underlay;

  /// Set if its one shape is a lens on the glass of [underlay]. Either all of the
  /// time or never.
  @internal
  final GlassLensOptics? lens;

  /// Whether shapes that lie on each other reach equally far, for pieces that
  /// come out of one another. See [evenMergeRadii].
  @internal
  final bool evensMelt;

  @override
  State<GlassGroup> createState() => _GlassGroupState();
}

class _GlassGroupState extends State<GlassGroup> with TickerProviderStateMixin {
  late final GlassInk _ink = GlassInk(this);

  /// Whether the group that it would join isn't above it on the screen, as in an
  /// overlay that opens from in there.
  bool _alone = false;

  /// Keeps what is in it when that turns out.
  final GlobalKey _content = GlobalKey();

  @override
  void activate() {
    super.activate();
    _alone = false;
  }

  void _stayAlone() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_alone) setState(() => _alone = true);
    });
  }

  @override
  void dispose() {
    _ink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = GlassScopeData.of(context);
    _ink.follow(context, scope.source);
    final join = GlassJoin.of(context);
    final child = join == null
        ? widget.child
        : KeyedSubtree(key: _content, child: widget.child);
    if (widget.lens == null &&
        widget.underlay == null &&
        !_alone &&
        (join?.joins ?? false)) {
      // The group around this one draws its shapes.
      return GlassJoin(
        ink: _ink,
        child: _JoinedGlass(
          visible: Visibility.of(context),
          mergeRadius: widget.mergeRadius,
          onAlone: _stayAlone,
          child: GlassInkScope(ink: _ink, style: _ink.style, child: child),
        ),
      );
    }
    // Its own layer, so moving glass doesn't repaint anything around it.
    return RepaintBoundary(
      child: ListenableBuilder(
        listenable: GlassProgram.instance,
        builder: (context, child) {
          return _GlassGroupHost(
            engine: glassEngineAt(scope),
            scope: scope,
            appearance: _ink.style.appearanceFor(
              widget.appearance ?? scope.appearance,
            ),
            style: _ink.style,
            enabled: GlassEnabled.of(context),
            ink: _ink,
            underlay: widget.underlay,
            lens: widget.lens,
            evensMelt: widget.evensMelt,
            mergeRadius: widget.mergeRadius,
            devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
            viewSize: MediaQuery.sizeOf(context),
            textDirection: Directionality.of(context),
            child: child,
          );
        },
        child: GlassInkScope(
          ink: _ink,
          style: _ink.style,
          // Its shapes aren't in the group further up, so they don't take their
          // colors from there.
          child: join == null ? child : GlassJoin(joins: false, child: child),
        ),
      ),
    );
  }
}

class _GlassGroupHost extends SingleChildRenderObjectWidget {
  const _GlassGroupHost({
    required this.engine,
    required this.scope,
    required this.appearance,
    required this.style,
    required this.enabled,
    required this.ink,
    required this.underlay,
    required this.lens,
    required this.evensMelt,
    required this.mergeRadius,
    required this.devicePixelRatio,
    required this.viewSize,
    required this.textDirection,
    super.child,
  });

  final GlassEngineKind engine;
  final GlassScopeData scope;
  final GlassAppearance appearance;

  // The ink holds these two as well. They are here so that a change repaints.
  final GlassStyle style;
  final bool enabled;
  final GlassInk ink;
  final GlassUnderlay? underlay;
  final GlassLensOptics? lens;
  final bool evensMelt;
  final double mergeRadius;
  final double devicePixelRatio;
  final Size viewSize;
  final TextDirection textDirection;

  @override
  RenderGlassGroup createRenderObject(BuildContext context) {
    final render = RenderGlassGroup();
    updateRenderObject(context, render);
    return render;
  }

  @override
  void updateRenderObject(BuildContext context, RenderGlassGroup renderObject) {
    renderObject.configure(
      engine: engine,
      config: scope.config,
      source: scope.source,
      backdropId: scope.backdropId,
      appearance: appearance,
      ink: ink,
      underlay: underlay,
      lens: lens,
      evensMelt: evensMelt,
      mergeRadius: mergeRadius,
      devicePixelRatio: devicePixelRatio,
      viewSize: viewSize,
      textDirection: textDirection,
    );
  }
}

/// Gathers the shapes below it and has an engine draw them.
class RenderGlassGroup extends RenderProxyBox {
  final List<RenderGlassShape> _shapes = [];

  /// The shapes in it, also those that are too many to melt.
  Iterable<RenderGlassShape> get shapes => _shapes;

  /// What is left of the groups that have joined it.
  final Set<_RenderJoinedGlass> _joined = {};
  List<GlassShapeData> _painted = const [];

  /// The shapes as they were last painted, before they are evened out.
  @visibleForTesting
  List<GlassShapeData> get debugPainted => _painted;
  bool _watches = false;
  final List<GlassSurface> _surfaces = [];

  GlassEngineKind _engine = GlassEngineKind.tint;
  GlassConfig _config = const GlassConfig();
  GlassBackdropSource? _source;
  int? _backdropId;
  GlassAppearance _appearance = const GlassAppearance();
  GlassInk? _ink;
  GlassUnderlay? _underlay;
  GlassLensOptics? _lens;
  bool _evensMelt = false;
  RenderGlassGroup? _host;
  final List<RenderGlassShrink> _shrinks = [];
  Rect? _glassBox;
  List<(Rect, Color)> _pieces = const [];
  double _mergeRadius = 0;
  double _devicePixelRatio = 1;
  Size _viewSize = Size.zero;
  TextDirection _textDirection = TextDirection.ltr;

  /// The engine in use now, after any fallback.
  GlassEngineKind get engine => _engine;

  /// Takes over new settings from the widget.
  void configure({
    required GlassEngineKind engine,
    required GlassConfig config,
    required GlassBackdropSource source,
    required int? backdropId,
    required GlassAppearance appearance,
    required GlassInk ink,
    GlassUnderlay? underlay,
    GlassLensOptics? lens,
    bool evensMelt = false,
    required double mergeRadius,
    required double devicePixelRatio,
    required Size viewSize,
    required TextDirection textDirection,
  }) {
    if (engine != _engine) {
      _engine = engine;
      _disposeSurfaces();
      markNeedsCompositingBitsUpdate();
    }
    _config = config;
    _source = source;
    _backdropId = backdropId;
    _appearance = appearance;
    if (!identical(ink, _ink)) {
      if (attached) _ink?.removeListener(markNeedsPaint);
      _ink = ink;
      if (attached) ink.addListener(markNeedsPaint);
    }
    ink.attach(this, _region);
    _underlay = underlay;
    _lens = lens;
    _evensMelt = evensMelt;
    _mergeRadius = mergeRadius;
    _devicePixelRatio = devicePixelRatio;
    _viewSize = viewSize;
    _textDirection = textDirection;
    markNeedsPaint();
  }

  /// Looks after each frame whether the components that have joined are still
  /// where their glass is. One in a layer of its own, such as a fade, moves and
  /// goes away without a word to this group.
  void _watch() {
    if (_watches || _joined.isEmpty || !attached) return;
    _watches = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _watches = false;
      if (!attached || _joined.isEmpty) return;
      final now = <GlassShapeData>[];
      for (final shape in _shapes) {
        if (!shape.attached || !shape.hasSize) continue;
        final data = _place(shape);
        if (data != null && !data.isEmpty) now.add(data);
      }
      if (!listEquals(now, _painted)) {
        // Also if it doesn't get to paint, so that it asks only once.
        _painted = now;
        markNeedsPaint();
      }
      _watch();
    });
  }

  void _register(RenderGlassShape shape) {
    _shapes.add(shape);
    markNeedsPaint();
  }

  void _unregister(RenderGlassShape shape) {
    _shapes.remove(shape);
    markNeedsPaint();
  }

  /// Where this surface's glass was last painted, for its ink. Shapes with an
  /// ink of their own aren't part of it.
  GlassRegion? _region() =>
      _pieces.isEmpty ? null : (appearance: _appearance, pieces: _pieces);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _ink?.addListener(markNeedsPaint);
    var ancestor = parent;
    while (ancestor != null) {
      if (ancestor is RenderGlassGroup) _host ??= ancestor;
      if (ancestor is RenderGlassShrink) {
        _shrinks.add(ancestor);
        ancestor.addListener(markNeedsPaint);
      }
      ancestor = ancestor.parent;
    }
  }

  @override
  void detach() {
    _ink?.removeListener(markNeedsPaint);
    for (final shrink in _shrinks) {
      shrink.removeListener(markNeedsPaint);
    }
    _shrinks.clear();
    _host = null;
    super.detach();
  }

  /// The [GlassShrink]s that act on each surface by itself.
  double get _ownScale {
    var scale = 1.0;
    for (final shrink in _shrinks) {
      if (shrink.aboutEachCenter) scale *= shrink.scale;
    }
    return scale;
  }

  double get _contentOpacity {
    var opacity = 1.0;
    for (final shrink in _shrinks) {
      opacity *= shrink.scale;
    }
    return opacity.clamp(0.0, 1.0);
  }

  Matrix4? get _ownTransform {
    final scale = _ownScale;
    if (scale == 1) return null;
    return RenderGlassShrink.about(
      _glassBox?.center ?? size.center(Offset.zero),
      scale,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_ownTransform case final own?) transform.multiply(own);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final own = _ownTransform;
    if (own == null) return super.hitTestChildren(result, position: position);
    if (_ownScale == 0) return false;
    return result.addWithPaintTransform(
      transform: own,
      position: position,
      hitTest: (result, position) =>
          super.hitTestChildren(result, position: position),
    );
  }

  @override
  bool get alwaysNeedsCompositing => _engine != GlassEngineKind.tint;

  /// Where a shape is in this group, with what its parents in between do to it.
  /// Null if one that has joined is hidden.
  GlassShapeData? _place(RenderGlassShape shape) {
    final spec = shape.spec;
    // Up to but without this group's own transform.
    var transform = Matrix4.identity();
    RenderObject at = shape;
    final path = <RenderObject>[shape];
    while (at != this) {
      at = at.parent!;
      path.add(at);
    }
    var melt = 0.0;
    var round = 0.0;
    var merge = _mergeRadius;
    var joined = false;
    Rect? clip;
    for (var i = path.length - 1; i > 0; i--) {
      if (path[i] == this) continue;
      if (path[i] case final RenderGlassMelter melter) {
        joined = true;
        melt = math.max(melt, melter.meltOf(path[i - 1]));
        round = math.max(round, melter.roundOf(path[i - 1]));
      }
      if (path[i] case final _RenderJoinedGlass own) {
        merge = math.max(merge, own.mergeRadius);
      }
      if (joined) {
        if (!path[i].paintsChild(path[i - 1])) return null;
        if (path[i].describeApproximatePaintClip(path[i - 1])
            case final part?) {
          final own = MatrixUtils.transformRect(transform, part);
          clip = clip?.intersect(own) ?? own;
        }
      }
      path[i].applyPaintTransform(path[i - 1], transform);
    }
    final place = GlassAffine.of(transform);
    final plain = place.a == 1 && place.b == 0 && place.c == 0 && place.d == 1;
    var box = plain
        ? Offset(place.dx, place.dy) & shape.size
        : Rect.fromCenter(
            center: MatrixUtils.transformPoint(
              transform,
              shape.size.center(Offset.zero),
            ),
            width: shape.size.width,
            height: shape.size.height,
          );
    if (clip != null) {
      // Glass can't be cut, so it gets as small as what shows of it.
      final scale = plain ? 1.0 : place.scale;
      final whole = Rect.fromCenter(
        center: box.center,
        width: box.width * scale,
        height: box.height * scale,
      );
      final seen = whole.intersect(clip);
      if (seen.isEmpty) return null;
      if (place.b == 0 && place.c == 0 && seen != whole) {
        box = Rect.fromCenter(
          center: seen.center,
          width: seen.width / scale,
          height: seen.height / scale,
        );
      }
    }
    final ink = shape.ink ?? _ink;
    final style = ink?.style;
    final glow = spec.glow + spec.emphasis * (style?.selectedGlow ?? 0);
    return GlassShapeData.place(
      box,
      GlassShapeSpec(
        corners: round <= 0
            ? spec.corners
            : spec.corners.towards(box.shortestSide / 2, round),
        tint:
            ink?.tint(
              spec.tint,
              emphasis: spec.emphasis,
              accent: spec.accent,
            ) ??
            spec.tint,
        scale: spec.scale * (plain ? 1 : place.scale),
        mergeRadius: math.max(spec.mergeRadius, melt),
        form: spec.form,
        bulge: spec.bulge,
        turn: spec.turn + (plain ? 0 : math.atan2(place.b, place.a)),
        glow: math.min(1, glow),
        emphasis: spec.emphasis,
      ),
      _textDirection,
      groupMergeRadius: merge,
    );
  }

  /// Where [shape] comes to rest, if it is on its way.
  Rect? _destination(RenderGlassShape shape) {
    RenderObject at = shape;
    while (at != this) {
      final above = at.parent!;
      if (above is RenderGlassMover) {
        if (above.destinationOf(at) case final rest?) {
          return MatrixUtils.transformRect(above.getTransformTo(this), rest);
        }
      }
      at = above;
    }
    return null;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final scale = _ownScale;
    if (scale == 1) {
      _paint(context, offset);
    } else if (scale > 0) {
      if (_glassBox == null) _measureGlass();
      // A layer in any case: fading content starts another canvas, which would
      // not know of a transform on this one.
      context.pushTransform(true, offset, _ownTransform!, _paint);
    }
  }

  void _measureGlass() {
    for (final shape in _shapes) {
      if (!shape.attached || !shape.hasSize) continue;
      final data = _place(shape);
      if (data == null || data.isEmpty) continue;
      _glassBox = _glassBox?.expandToInclude(data.rect) ?? data.rect;
    }
  }

  void _paint(PaintingContext context, Offset offset) {
    final source = _source;
    if (source != null) {
      final shapes = <GlassShapeData>[];
      Rect? box;
      final pieces = <(Rect, Color)>[];
      // Those of shapes with an ink of their own.
      final apart = <(Rect, Color)>[];
      final byInk = <GlassInk, List<(Rect, Color)>>{};
      for (final shape in _shapes) {
        if (!shape.attached || !shape.hasSize) continue;
        final data = _place(shape);
        if (data == null) continue;
        final rest = _destination(shape) ?? data.turnedRect;
        if (shape.ink case final ink?) {
          (byInk[ink] ??= []).add((
            rest,
            ink.base(shape.spec.tint, emphasis: data.emphasis),
          ));
        }
        if (data.isEmpty) continue;
        shapes.add(data);
        box = box?.expandToInclude(data.turnedRect) ?? data.turnedRect;
        (shape.ink == null ? pieces : apart).add((
          rest,
          _ink?.base(
                shape.spec.tint,
                emphasis: data.emphasis,
                // Not its accent: content on that has a color of its own.
              ) ??
              data.tint,
        ));
      }
      _painted = shapes;
      _pieces = pieces.isEmpty ? apart : pieces;
      // Several shapes can share one, such as those of a group that has joined.
      for (final MapEntry(key: ink, value: pieces) in byInk.entries) {
        ink.attach(this, () => (appearance: _appearance, pieces: pieces));
      }
      _glassBox = box;

      if (_host case final host?) {
        _underlay
          ?..surfaces = (() => host._surfaces)
          ..toView = host._toView;
      }
      final batches = <List<GlassShapeData>>[
        if (shapes.isNotEmpty)
          _evensMelt
              ? evenMergeRadii(shapes.take(kMaxGlassShapes).toList())
              : shapes.take(kMaxGlassShapes).toList(),
        for (final shape in shapes.skip(kMaxGlassShapes)) [shape],
      ];
      final (:blur, :captureScale) = resolveGlassBlur(
        _config.blur,
        isWeb: kIsWeb,
        sigmaPx: blurSigmaFromRadius(
          _appearance.blurRadius * _devicePixelRatio,
        ),
      );
      for (var i = 0; i < batches.length; i++) {
        if (i == _surfaces.length) _surfaces.add(_createSurface());
        _surfaces[i].paint(
          context,
          offset,
          GlassPaintRequest(
            shapes: batches[i],
            bounds: glassPaintBounds(
              batches[i],
              shadow: _appearance.shadowReach,
            ),
            appearance: _appearance,
            blur: blur,
            captureScale: captureScale,
            devicePixelRatio: _devicePixelRatio,
            toView: _toView,
            viewSize: _viewSize,
            source: source,
            origin: _config.origin,
            backdropId: _backdropId,
            under: _underlay,
            lens: _lens,
          ),
        );
      }
    }
    final opacity = _contentOpacity;
    if (opacity == 1) {
      super.paint(context, offset);
    } else if (opacity > 0) {
      context.pushOpacity(offset, (opacity * 255).round(), super.paint);
    }
  }

  GlassAffine _toView() {
    final view = getTransformTo(null);
    if (_ownTransform case final own?) view.multiply(own);
    return GlassAffine.of(view);
  }

  GlassSurface _createSurface() {
    return switch (_engine) {
      GlassEngineKind.tint => PlainSurface(frosted: false),
      GlassEngineKind.frosted => PlainSurface(frosted: true),
      GlassEngineKind.filter =>
        _lens == null
            ? FilterSurface(GlassProgram.instance.createShader())
            : FilterSurface.lens(GlassProgram.instance.createLensShader()),
      GlassEngineKind.capture =>
        _lens == null
            ? CaptureSurface(GlassProgram.instance.createShader())
            : CaptureSurface.lens(GlassProgram.instance.createLensShader()),
    };
  }

  void _disposeSurfaces() {
    for (final surface in _surfaces) {
      surface.dispose();
    }
    _surfaces.clear();
  }

  @override
  void dispose() {
    _disposeSurfaces();
    super.dispose();
  }
}

/// What is left of a group that has joined the one around it: the shrinking and
/// hiding that a group does to its glass and what is on it.
class _JoinedGlass extends SingleChildRenderObjectWidget {
  const _JoinedGlass({
    required this.visible,
    required this.mergeRadius,
    required this.onAlone,
    required super.child,
  });

  /// False in a [Visibility] that hides it but keeps it.
  final bool visible;
  final double mergeRadius;

  /// Told if there is no group above it to join.
  final VoidCallback onAlone;

  @override
  _RenderJoinedGlass createRenderObject(BuildContext context) =>
      _RenderJoinedGlass(visible, mergeRadius, onAlone);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderJoinedGlass renderObject,
  ) => renderObject
    ..visible = visible
    ..mergeRadius = mergeRadius;
}

class _RenderJoinedGlass extends RenderProxyBox {
  _RenderJoinedGlass(this._visible, this._mergeRadius, this._onAlone);

  final VoidCallback _onAlone;

  double get mergeRadius => _mergeRadius;
  double _mergeRadius;
  set mergeRadius(double value) {
    if (value == _mergeRadius) return;
    _mergeRadius = value;
    _changed();
  }

  bool _visible;
  set visible(bool value) {
    if (value == _visible) return;
    _visible = value;
    _changed();
  }

  RenderGlassGroup? _group;
  final List<RenderGlassShrink> _shrinks = [];

  // It fades and shrinks in layers of its own, which wouldn't know of a transform
  // that a parent did without one.
  @override
  bool get alwaysNeedsCompositing => true;

  void _changed() {
    markNeedsPaint();
    // Something in between can be a layer of its own.
    _group?.markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    var ancestor = parent;
    // The group around it takes care of those further up.
    while (ancestor != null && ancestor is! RenderGlassGroup) {
      if (ancestor is RenderGlassShrink) {
        _shrinks.add(ancestor);
        ancestor.addListener(_changed);
      }
      ancestor = ancestor.parent;
    }
    if (ancestor is RenderGlassGroup) {
      _group = ancestor
        .._joined.add(this)
        .._watch();
    } else {
      _onAlone();
    }
  }

  @override
  void detach() {
    _group?._joined.remove(this);
    for (final shrink in _shrinks) {
      shrink.removeListener(_changed);
    }
    _shrinks.clear();
    _group = null;
    super.detach();
  }

  Matrix4? get _transform {
    var scale = 1.0;
    for (final shrink in _shrinks) {
      if (shrink.aboutEachCenter) scale *= shrink.scale;
    }
    return scale == 1 ? null : RenderGlassShrink.about(_middle, scale);
  }

  /// The middle of its glass, which can be smaller than it is.
  Offset get _middle {
    Rect? glass;
    for (final shape in _group?._shapes ?? const <RenderGlassShape>[]) {
      if (!shape.attached || !shape.hasSize) continue;
      RenderObject? above = shape;
      while (above != null && above != this && above != _group) {
        above = above.parent;
      }
      if (above != this) continue;
      final box = MatrixUtils.transformRect(
        shape.getTransformTo(child),
        Offset.zero & shape.size,
      );
      glass = glass?.expandToInclude(box) ?? box;
    }
    return glass?.center ?? size.center(Offset.zero);
  }

  double get _opacity {
    var opacity = _visible ? 1.0 : 0.0;
    for (final shrink in _shrinks) {
      opacity *= shrink.scale;
    }
    return opacity.clamp(0.0, 1.0);
  }

  @override
  bool paintsChild(RenderBox child) => _opacity > 0;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_transform case final own?) transform.multiply(own);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    // What is hidden may still take touches, which the one that hides it decides.
    if (_shrinks.any((shrink) => shrink.scale == 0)) return false;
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
    final opacity = _opacity;
    // Without a group there is no glass yet, so nothing shows until there is.
    if (opacity == 0 || _group == null) return;
    void faded(PaintingContext context, Offset offset) => opacity == 1
        ? super.paint(context, offset)
        : context.pushOpacity(offset, (opacity * 255).round(), super.paint);
    final own = _transform;
    if (own == null) {
      faded(context, offset);
    } else {
      // A layer in any case, as fading starts another canvas.
      context.pushTransform(true, offset, own, faded);
    }
  }
}

/// Makes its box a glass shape in the nearest [GlassGroup].
///
/// The look can change on every frame without a rebuild: pass [listenable]
/// and read the animation inside [spec].
class GlassShape extends SingleChildRenderObjectWidget {
  /// Creates a shape the size of its child, or of its constraints.
  const GlassShape({
    super.key,
    required this.spec,
    this.listenable,
    this.ink,
    super.child,
  });

  /// Read while painting.
  final ValueGetter<GlassShapeSpec> spec;

  /// Repaints the glass whenever this changes.
  final Listenable? listenable;

  /// The color of what is on this shape, if it doesn't share its group's.
  @internal
  final GlassInk? ink;

  @override
  RenderGlassShape createRenderObject(BuildContext context) =>
      RenderGlassShape(spec, listenable)
        ..ink = ink ?? GlassJoin.of(context)?.ink;

  @override
  void updateRenderObject(BuildContext context, RenderGlassShape renderObject) {
    renderObject
      ..ink = ink ?? GlassJoin.of(context)?.ink
      ..update(spec, listenable);
  }
}

/// Tells the nearest [RenderGlassGroup] where its box is.
class RenderGlassShape extends RenderProxyBox {
  /// Creates a shape that reads its look from a callback.
  RenderGlassShape(this._spec, this._listenable);

  ValueGetter<GlassShapeSpec> _spec;
  Listenable? _listenable;
  RenderGlassGroup? _group;

  /// Set if this shape measures what is behind it by itself.
  GlassInk? get ink => _ink;
  GlassInk? _ink;
  set ink(GlassInk? value) {
    if (identical(value, _ink)) return;
    if (attached) _ink?.removeListener(_changed);
    _ink = value;
    if (attached) value?.addListener(_changed);
  }

  /// The look right now.
  GlassShapeSpec get spec => _spec();

  /// Takes over a new callback and listenable from the widget.
  void update(ValueGetter<GlassShapeSpec> spec, Listenable? listenable) {
    _spec = spec;
    if (!identical(listenable, _listenable)) {
      if (attached) _listenable?.removeListener(_changed);
      _listenable = listenable;
      if (attached) _listenable?.addListener(_changed);
    }
    _changed();
  }

  void _changed() => _group?.markNeedsPaint();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    RenderObject? ancestor = parent;
    // One that finds nothing to join makes a group of its own.
    var joins = false;
    while (ancestor != null && ancestor is! RenderGlassGroup) {
      if (ancestor is _RenderJoinedGlass) joins = true;
      ancestor = ancestor.parent;
    }
    assert(
      ancestor != null || joins,
      'A GlassShape needs a GlassGroup above it.',
    );
    _group = ancestor as RenderGlassGroup?;
    _group?._register(this);
    _listenable?.addListener(_changed);
    _ink?.addListener(_changed);
  }

  @override
  void detach() {
    _ink?.removeListener(_changed);
    _listenable?.removeListener(_changed);
    _group?._unregister(this);
    _group = null;
    super.detach();
  }
}
