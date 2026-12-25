// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Hands the scope's backdrop to engines that need its pixels.
class GlassBackdropSource {
  RenderGlassBackdrop? _render;

  /// The backdrop, once it is laid out and painted.
  RenderGlassBackdrop? get render {
    final render = _render;
    if (render == null || !render.attached || !render.hasSize) return null;
    return render.backdropLayer == null ? null : render;
  }
}

/// Marks what the glass bends. Glass must not be inside it.
class GlassBackdrop extends SingleChildRenderObjectWidget {
  const GlassBackdrop({super.key, required this.source, super.child});

  final GlassBackdropSource source;

  @override
  RenderGlassBackdrop createRenderObject(BuildContext context) =>
      RenderGlassBackdrop(source);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderGlassBackdrop renderObject,
  ) {
    renderObject.source = source;
  }
}

/// A repaint boundary whose layer can be drawn a second time.
class RenderGlassBackdrop extends RenderRepaintBoundary {
  RenderGlassBackdrop(this._source);

  GlassBackdropSource _source;
  set source(GlassBackdropSource value) {
    if (identical(value, _source)) return;
    if (identical(_source._render, this)) _source._render = null;
    _source = value;
    if (attached) _source._render = this;
  }

  GlassBackdropLayer? get backdropLayer => layer as GlassBackdropLayer?;

  @override
  OffsetLayer updateCompositedLayer({
    required covariant GlassBackdropLayer? oldLayer,
  }) => oldLayer ?? GlassBackdropLayer();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _source._render = this;
  }

  @override
  void detach() {
    if (identical(_source._render, this)) _source._render = null;
    super.detach();
  }
}

/// The backdrop's layer.
class GlassBackdropLayer extends OffsetLayer {
  /// Like [toImageSync], from what this layer already added to the frame.
  ///
  /// [toImageSync] adds the layer again, which replaces what the frame holds.
  /// Browsers then throw away the pictures directly in it, and the backdrop
  /// is gone from the screen.
  ///
  /// Returns null if this layer was never in a frame.
  ui.Image? toImageFromFrame(Rect bounds, {required double pixelRatio}) {
    final added = engineLayer;
    if (added == null) return null;
    final transform = Matrix4.diagonal3Values(pixelRatio, pixelRatio, 1)
      ..translateByDouble(
        -(bounds.left + offset.dx),
        -(bounds.top + offset.dy),
        0,
        1,
      );
    final builder = ui.SceneBuilder()
      ..pushTransform(transform.storage)
      ..addRetained(added);
    final scene = builder.build();
    try {
      return scene.toImageSync(
        (pixelRatio * bounds.width).ceil(),
        (pixelRatio * bounds.height).ceil(),
      );
    } finally {
      scene.dispose();
    }
  }
}
