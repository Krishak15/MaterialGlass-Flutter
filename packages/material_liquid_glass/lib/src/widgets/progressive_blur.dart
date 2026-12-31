import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../engine/edge_blur.dart';
import '../engine/glass_backdrop_source.dart';
import '../engine/glass_engine.dart';
import '../model/glass_affine.dart';
import '../shader/glass_program.dart';
import 'glass_scope.dart';

/// Blurs its [child] toward the top and the bottom, so that an app bar and a
/// bottom bar can lie on it without a panel of their own.
///
/// The blur is strongest at the edge and fades to nothing [top] or [bottom]
/// pixels in. [hold] and [falloff] shape how it fades. Wrap what scrolls, and stack the bars on top:
///
/// ```dart
/// Stack(
///   children: [
///     ProgressiveBlur(
///       top: MediaQuery.paddingOf(context).top + 100,
///       bottom: MediaQuery.paddingOf(context).bottom + 120,
///       color: Theme.of(context).colorScheme.surface,
///       child: ListView(),
///     ),
///     const Align(alignment: Alignment.topCenter, child: Text('Gallery')),
///   ],
/// )
/// ```
///
/// It needs no [GlassScope]. To have glass bend what is blurred, make it the
/// `backdrop` of one. Glass can't be inside [child].
class ProgressiveBlur extends StatefulWidget {
  /// Creates a blur along the edges of [child].
  const ProgressiveBlur({
    super.key,
    this.top = 0,
    this.bottom = 0,
    this.sigma = defaultSigma,
    this.hold = 0,
    this.falloff = defaultFalloff,
    this.color,
    this.colorAlpha = defaultColorAlpha,
    required this.child,
  }) : assert(top >= 0),
       assert(bottom >= 0),
       assert(sigma >= 0),
       assert(hold >= 0 && hold <= 1),
       assert(falloff >= 1),
       assert(colorAlpha >= 0 && colorAlpha <= 1);

  /// The usual [sigma].
  static const double defaultSigma = 22;

  /// The usual [falloff].
  static const double defaultFalloff = 3;

  /// The usual [colorAlpha].
  static const double defaultColorAlpha = 0.7;

  /// How far the blur reaches down from the top, in logical pixels, status bar
  /// included. 0 is no blur there.
  final double top;

  /// How far the blur reaches up from the bottom. 0 is no blur there.
  final double bottom;

  /// How strong the blur is right at the edge, in logical pixels.
  final double sigma;

  /// How much of the reach stays as blurred as the edge before it starts to fade,
  /// from 0 to 1. [color] stays as strong there too.
  ///
  /// Raise it to keep text on the blur easy to read, such as a caption on a photo.
  final double hold;

  /// How the blur fades. 1 fades evenly, which looks sudden where it starts, as a
  /// little blur already makes text hard to read. The higher, the softer it starts
  /// and the closer the strong blur stays to the edge.
  final double falloff;

  /// Fades in toward the edges, on top of the blur, so that text on it can be
  /// read. Most often the color of the screen. None if not given.
  final Color? color;

  /// How strong [color] is right at the edge, from 0 to 1.
  final double colorAlpha;

  /// What is blurred, such as a list that scrolls. It fills this widget and
  /// takes touches as usual.
  final Widget child;

  @override
  State<ProgressiveBlur> createState() => _ProgressiveBlurState();
}

class _ProgressiveBlurState extends State<ProgressiveBlur> {
  final GlassBackdropSource _source = GlassBackdropSource();

  @override
  Widget build(BuildContext context) {
    final config =
        context.dependOnInheritedWidgetOfExactType<GlassScopeData>()?.config ??
        const GlassConfig();
    if (config.engine.usesShader) GlassProgram.instance.load();
    return ListenableBuilder(
      listenable: GlassProgram.instance,
      builder: (context, child) => _EdgeBlurs(
        engine: glassEngineFor(config),
        config: config,
        source: _source,
        settings: widget,
        devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
        viewSize: MediaQuery.sizeOf(context),
        child: child,
      ),
      child: GlassBackdrop(source: _source, child: widget.child),
    );
  }
}

class _EdgeBlurs extends SingleChildRenderObjectWidget {
  const _EdgeBlurs({
    required this.engine,
    required this.config,
    required this.source,
    required this.settings,
    required this.devicePixelRatio,
    required this.viewSize,
    super.child,
  });

  final GlassEngineKind engine;
  final GlassConfig config;
  final GlassBackdropSource source;
  final ProgressiveBlur settings;
  final double devicePixelRatio;
  final Size viewSize;

  @override
  _RenderEdgeBlurs createRenderObject(BuildContext context) =>
      _RenderEdgeBlurs(this);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderEdgeBlurs renderObject,
  ) => renderObject.widget = this;
}

class _RenderEdgeBlurs extends RenderProxyBox {
  _RenderEdgeBlurs(this._widget);

  _EdgeBlurs _widget;
  set widget(_EdgeBlurs value) {
    final last = _widget;
    _widget = value;
    if (value.engine != last.engine) markNeedsCompositingBitsUpdate();
    final now = value.settings;
    final before = last.settings;
    if (value.engine == last.engine &&
        value.config == last.config &&
        value.devicePixelRatio == last.devicePixelRatio &&
        value.viewSize == last.viewSize &&
        now.top == before.top &&
        now.bottom == before.bottom &&
        now.sigma == before.sigma &&
        now.hold == before.hold &&
        now.falloff == before.falloff &&
        now.color == before.color &&
        now.colorAlpha == before.colorAlpha) {
      return;
    }
    markNeedsPaint();
  }

  // For the top and the bottom.
  final List<EdgeBlur?> _blurs = [null, null];

  @override
  bool get alwaysNeedsCompositing =>
      child != null && _widget.engine != GlassEngineKind.tint;

  /// The edges that are there, in whole pixels of the screen.
  List<EdgeBlurRequest> get _edges {
    final settings = _widget.settings;
    final dpr = _widget.devicePixelRatio;
    final wanted = settings.top + settings.bottom;
    // They meet if there is no room for both.
    final fit = wanted > size.height ? size.height / wanted : 1.0;
    return [
      for (final (fromTop, extent) in [
        (true, settings.top),
        (false, settings.bottom),
      ])
        if ((extent * fit * dpr).floorToDouble() / dpr case final extent
            when extent > 0)
          (
            size: size,
            fromTop: fromTop,
            extent: extent,
            sigma: settings.sigma,
            hold: settings.hold,
            falloff: settings.falloff,
            devicePixelRatio: dpr,
          ),
    ];
  }

  EdgeBlur _blurOf(EdgeBlurRequest edge) => _blurs[edge.fromTop ? 0 : 1] ??=
      EdgeBlur(GlassProgram.instance.createBlurShader);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty) return;
    final edges = _edges;
    final engine = _widget.settings.sigma > 0
        ? _widget.engine
        : GlassEngineKind.tint;
    if (engine == GlassEngineKind.capture && edges.isNotEmpty) {
      context.pushLayer(
        EdgeCopyLayer(() => _widget.source.render?.backdropLayer, [
          for (final edge in edges) (_blurOf(edge), edge),
        ], offset),
        super.paint,
        offset,
      );
    } else {
      super.paint(context, offset);
    }
    for (final edge in edges) {
      if (engine == GlassEngineKind.filter) {
        _blurOf(edge).paintFilters(
          context,
          offset,
          edge,
          viewSize: _widget.viewSize,
          origin: _widget.config.origin,
          toView: () => GlassAffine.of(getTransformTo(null)),
        );
      } else if (engine == GlassEngineKind.frosted) {
        paintPlainEdge(context, offset, edge);
      }
    }
    final color = _widget.settings.color;
    if (color == null) return;
    for (final edge in edges) {
      _paintColor(context.canvas, offset, edge, color);
    }
  }

  void _paintColor(
    Canvas canvas,
    Offset offset,
    EdgeBlurRequest edge,
    Color color,
  ) {
    const steps = 8;
    final hold = math.min(_widget.settings.hold, 0.999);
    final area = EdgeBlur.areaOf(edge).shift(offset);
    final strongest = color.a * _widget.settings.colorAlpha;
    canvas.drawRect(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: edge.fromTop ? Alignment.topCenter : Alignment.bottomCenter,
          end: edge.fromTop ? Alignment.bottomCenter : Alignment.topCenter,
          colors: [
            // Eased at both ends, so it shows no line where it starts.
            for (var i = 0; i <= steps; i++)
              color.withValues(
                alpha: strongest * (1 - Curves.easeInOut.transform(i / steps)),
              ),
          ],
          stops: [
            for (var i = 0; i <= steps; i++) hold + (1 - hold) * i / steps,
          ],
        ).createShader(area),
    );
  }

  @override
  void dispose() {
    for (final blur in _blurs) {
      blur?.dispose();
    }
    super.dispose();
  }
}
