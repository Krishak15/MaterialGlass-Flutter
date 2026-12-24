// Not part of the public API.
// ignore_for_file: public_member_api_docs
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

  OffsetLayer? get backdropLayer => layer as OffsetLayer?;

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
