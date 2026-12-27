// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import '../shader/glass_uniforms.dart';
import 'glass_engine.dart';
import 'plain_engine.dart' show paintTransparent;

/// Runs the shader as a backdrop filter, inside a clip.
///
/// Always live: it bends whatever the engine has drawn so far, and it follows
/// the backdrop without the glass repainting. Impeller only.
class FilterSurface implements GlassSurface {
  FilterSurface(ui.FragmentShader shader)
    : _uniforms = GlassUniforms(shader)..smoothFilterInput();

  final GlassUniforms _uniforms;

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
        _FilterLayer(this, request),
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
        clip: Rect.fromLTWH(
          clip.left * dpr,
          clip.top * dpr,
          clip.width * dpr,
          clip.height * dpr,
        ),
      );
    // A new filter each time: it takes the values as they are now.
    final glass = ui.ImageFilter.shader(_uniforms.shader);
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

/// A backdrop filter that lines itself up on every frame. A parent can move
/// the glass by its layer alone, without the group painting again.
class _FilterLayer extends ContainerLayer {
  _FilterLayer(this._surface, this._request);

  final FilterSurface _surface;
  final GlassPaintRequest _request;

  @override
  bool get alwaysNeedsAddToScene => true;

  @override
  void addToScene(ui.SceneBuilder builder) {
    engineLayer = builder.pushBackdropFilter(
      _surface._filterFor(_request),
      oldLayer: engineLayer as ui.BackdropFilterEngineLayer?,
      backdropId: _request.backdropId,
    );
    addChildrenToScene(builder);
    builder.pop();
  }
}
