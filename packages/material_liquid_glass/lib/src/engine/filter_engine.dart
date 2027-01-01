// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import '../model/glass_affine.dart';
import '../shader/glass_uniforms.dart';
import '../shader/lens_uniforms.dart';
import '../shader/shader_filter.dart';
import 'glass_backdrop_source.dart';
import 'glass_engine.dart';
import 'lens_labels.dart';
import 'plain_engine.dart' show paintTransparent;

/// Runs the shader as a backdrop filter, inside a clip.
///
/// Always live: it bends whatever the engine has drawn so far, and it follows
/// the backdrop without the glass repainting. Impeller only.
abstract class FilterSurface implements GlassSurface {
  factory FilterSurface(ui.FragmentShader shader) = _GlassFilterSurface;

  /// Draws lenses. The request must have one.
  factory FilterSurface.lens(ui.FragmentShader shader) = _LensFilterSurface;

  FilterSurface._();

  @override
  void paint(
    PaintingContext context,
    Offset offset,
    GlassPaintRequest request,
  ) {
    context.pushClipRect(
      true,
      offset,
      request.bounds,
      (context, offset) => context.pushLayer(
        LiveFilterLayer(
          () => _filterFor(request),
          backdropId: request.backdropId,
        ),
        paintTransparent(request.bounds),
        offset,
      ),
    );
  }

  /// Called while the frame's scene is put together, when the group's place
  /// in the view is final.
  ui.ImageFilter _filterFor(GlassPaintRequest request) {
    final dpr = request.devicePixelRatio;
    final toView = request.toView();
    if (toView.isFlat) return ui.ImageFilter.blur();
    final clip = toView.box(request.bounds);
    return _filter(
      request,
      toView,
      Rect.fromLTWH(
        clip.left * dpr,
        clip.top * dpr,
        clip.width * dpr,
        clip.height * dpr,
      ),
    );
  }

  /// [clip] is in the view, in physical pixels.
  ui.ImageFilter _filter(
    GlassPaintRequest request,
    GlassAffine toView,
    Rect clip,
  );
}

class _GlassFilterSurface extends FilterSurface {
  _GlassFilterSurface(ui.FragmentShader shader)
    : _uniforms = GlassUniforms(shader)..smoothFilterInput(),
      super._();

  final GlassUniforms _uniforms;

  @override
  ui.ImageFilter _filter(
    GlassPaintRequest request,
    GlassAffine toView,
    Rect clip,
  ) {
    final dpr = request.devicePixelRatio;
    final fromShape = toView.inPixels(dpr);
    final sigma = request.blurSigmaPx;
    _uniforms
      ..setAppearance(request.appearance, dpr)
      ..setShapes(request.shapes, dpr)
      ..setPlace(toShape: fromShape.inverse, fromShape: fromShape)
      ..setHost(
        origin: request.origin,
        blurSigma: request.blur == GlassBlur.shader ? sigma * toView.scale : 0,
        view: request.viewSize * dpr,
        clip: clip,
      );
    // A new filter each time: it takes the values as they are now.
    final glass = shaderFilter(_uniforms.shader);
    if (request.blur != GlassBlur.pass || sigma <= 0) return glass;
    return ui.ImageFilter.compose(
      outer: glass,
      // Filters in a layer are scaled by the pixel ratio.
      inner: ui.ImageFilter.blur(
        sigmaX: sigma / dpr,
        sigmaY: sigma / dpr,
        tileMode: TileMode.clamp,
      ),
    );
  }

  @override
  void dispose() => _uniforms.dispose();
}

class _LensFilterSurface extends FilterSurface {
  _LensFilterSurface(ui.FragmentShader shader)
    : _uniforms = LensUniforms(shader)..smoothFilterInput(),
      super._();

  final LensUniforms _uniforms;
  final LensLabels _labels = LensLabels();

  @override
  ui.ImageFilter _filter(
    GlassPaintRequest request,
    GlassAffine toView,
    Rect clip,
  ) {
    final dpr = request.devicePixelRatio;
    final fromShape = toView.inPixels(dpr);
    final labels = _labels.of(request.under, toView, dpr);
    _uniforms
      ..setLens(request.lens!, request.shapes.single)
      ..setPlace(
        toShape: fromShape.inverse,
        fromShape: fromShape,
        devicePixelRatio: dpr,
      )
      ..setHost(
        origin: request.origin,
        view: request.viewSize * dpr,
        clip: clip,
      )
      ..setLabels(labels?.image, labels?.place);
    return shaderFilter(_uniforms.shader);
  }

  @override
  void dispose() {
    _labels.dispose();
    _uniforms.dispose();
  }
}

/// A backdrop filter that lines itself up on every frame. A parent can move
/// what it belongs to by its layer alone, without that painting again.
class LiveFilterLayer extends ContainerLayer {
  LiveFilterLayer(this._filter, {int? backdropId}) : _backdropId = backdropId;

  /// Called while the frame's scene is put together.
  final ValueGetter<ui.ImageFilter> _filter;
  final int? _backdropId;

  @override
  bool get alwaysNeedsAddToScene => true;

  @override
  void addToScene(ui.SceneBuilder builder) {
    // It wouldn't line up with a copy.
    if (GlassBackdropLayer.isCopying) return addChildrenToScene(builder);
    engineLayer = builder.pushBackdropFilter(
      _filter(),
      oldLayer: engineLayer as ui.BackdropFilterEngineLayer?,
      backdropId: _backdropId,
    );
    addChildrenToScene(builder);
    builder.pop();
  }
}
