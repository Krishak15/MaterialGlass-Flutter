// The roles of GlassGroup, Modifier.glass and the drawing half of
// GlassScopeNode.kt.
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../engine/capture_engine.dart';
import '../engine/engine_policy.dart';
import '../engine/filter_engine.dart';
import '../engine/glass_backdrop_source.dart';
import '../engine/glass_engine.dart';
import '../engine/plain_engine.dart';
import '../model/glass_appearance.dart';
import '../model/glass_shape.dart';
import '../shader/glass_program.dart';
import '../shader/glass_uniforms.dart';
import 'glass_scope.dart';

/// Glass shapes that render as one surface and melt together.
///
/// Every [GlassShape] below it, at any depth, joins it. The glass is painted
/// first and [child] on top. The first eight shapes merge, and any others
/// draw on their own.
class GlassGroup extends StatelessWidget {
  /// Creates a surface for the shapes in [child].
  const GlassGroup({
    super.key,
    required this.child,
    this.mergeRadius = 0,
    this.appearance,
  });

  /// Holds the [GlassShape]s, and is painted over the glass.
  final Widget child;

  /// How far apart shapes can be and still melt together. Every shape uses
  /// at least this much.
  final double mergeRadius;

  /// The look of this group, instead of the scope's.
  final GlassAppearance? appearance;

  @override
  Widget build(BuildContext context) {
    // Its own layer, so moving glass doesn't repaint anything around it.
    return RepaintBoundary(
      child: ListenableBuilder(
        listenable: GlassProgram.instance,
        builder: (context, child) {
          final scope = GlassScopeData.of(context);
          return _GlassGroupHost(
            engine: resolveGlassEngine(
              scope.config.engine,
              GlassCapabilities(
                platform: defaultTargetPlatform,
                isWeb: kIsWeb,
                shaderFilter: ui.ImageFilter.isShaderFilterSupported,
                program: GlassProgram.instance.state,
              ),
              allowUntestedPlatforms: scope.config.allowUntestedPlatforms,
            ),
            scope: scope,
            appearance: appearance ?? scope.appearance,
            mergeRadius: mergeRadius,
            devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
            viewSize: MediaQuery.sizeOf(context),
            textDirection: Directionality.of(context),
            child: child,
          );
        },
        child: child,
      ),
    );
  }
}

class _GlassGroupHost extends SingleChildRenderObjectWidget {
  const _GlassGroupHost({
    required this.engine,
    required this.scope,
    required this.appearance,
    required this.mergeRadius,
    required this.devicePixelRatio,
    required this.viewSize,
    required this.textDirection,
    super.child,
  });

  final GlassEngineKind engine;
  final GlassScopeData scope;
  final GlassAppearance appearance;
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
  final List<GlassSurface> _surfaces = [];

  GlassEngineKind _engine = GlassEngineKind.tint;
  GlassConfig _config = const GlassConfig();
  GlassBackdropSource? _source;
  int? _backdropId;
  GlassAppearance _appearance = const GlassAppearance();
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
    _mergeRadius = mergeRadius;
    _devicePixelRatio = devicePixelRatio;
    _viewSize = viewSize;
    _textDirection = textDirection;
    markNeedsPaint();
  }

  void _register(RenderGlassShape shape) {
    _shapes.add(shape);
    markNeedsPaint();
  }

  void _unregister(RenderGlassShape shape) {
    _shapes.remove(shape);
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => _engine != GlassEngineKind.tint;

  @override
  void paint(PaintingContext context, Offset offset) {
    final source = _source;
    if (source != null) {
      final shapes = [
        for (final shape in _shapes)
          if (shape.attached && shape.hasSize)
            GlassShapeData.place(
              shape.localToGlobal(Offset.zero, ancestor: this) & shape.size,
              shape.spec,
              _textDirection,
              groupMergeRadius: _mergeRadius,
            ),
      ]..removeWhere((shape) => shape.isEmpty);

      final batches = <List<GlassShapeData>>[
        if (shapes.isNotEmpty) shapes.take(kMaxGlassShapes).toList(),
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
            bounds: glassPaintBounds(batches[i]),
            appearance: _appearance,
            blur: blur,
            captureScale: captureScale,
            devicePixelRatio: _devicePixelRatio,
            globalOffset: () => localToGlobal(Offset.zero),
            viewSize: _viewSize,
            source: source,
            origin: _config.origin,
            backdropId: _backdropId,
          ),
        );
      }
    }
    super.paint(context, offset);
  }

  GlassSurface _createSurface() {
    return switch (_engine) {
      GlassEngineKind.tint => PlainSurface(frosted: false),
      GlassEngineKind.frosted => PlainSurface(frosted: true),
      GlassEngineKind.filter => FilterSurface(
        GlassProgram.instance.createShader(),
      ),
      GlassEngineKind.capture => CaptureSurface(
        GlassProgram.instance.createShader(),
      ),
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
    super.child,
  });

  /// Read while painting.
  final ValueGetter<GlassShapeSpec> spec;

  /// Repaints the glass whenever this changes.
  final Listenable? listenable;

  @override
  RenderGlassShape createRenderObject(BuildContext context) =>
      RenderGlassShape(spec, listenable);

  @override
  void updateRenderObject(BuildContext context, RenderGlassShape renderObject) {
    renderObject.update(spec, listenable);
  }
}

/// Tells the nearest [RenderGlassGroup] where its box is.
class RenderGlassShape extends RenderProxyBox {
  /// Creates a shape that reads its look from a callback.
  RenderGlassShape(this._spec, this._listenable);

  ValueGetter<GlassShapeSpec> _spec;
  Listenable? _listenable;
  RenderGlassGroup? _group;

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
    while (ancestor != null && ancestor is! RenderGlassGroup) {
      ancestor = ancestor.parent;
    }
    assert(ancestor != null, 'A GlassShape needs a GlassGroup above it.');
    _group = ancestor as RenderGlassGroup?;
    _group?._register(this);
    _listenable?.addListener(_changed);
  }

  @override
  void detach() {
    _listenable?.removeListener(_changed);
    _group?._unregister(this);
    _group = null;
    super.detach();
  }
}
