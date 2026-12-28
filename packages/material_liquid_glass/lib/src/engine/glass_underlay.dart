// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../model/glass_affine.dart';
import 'glass_engine.dart';

/// What glass that lies on other glass bends, besides the backdrop: that glass,
/// and content that shows only through the upper one.
///
/// Only engines that work from a copy of the backdrop need it. A filter bends
/// whatever is on the screen by then.
class GlassUnderlay {
  RenderGlassUnderContent? _content;

  /// The content, if it is kept off the screen for the upper glass to show.
  RenderGlassUnderContent? get content {
    final content = _content;
    if (content == null || !content.attached || !content.hasSize) return null;
    return content.picture == null ? null : content;
  }

  /// The surfaces of the lower glass, and how they lie in the view. Set by the
  /// group of the upper one.
  List<GlassSurface> Function()? surfaces;
  ValueGetter<GlassAffine>? toView;
}

/// Content for a [GlassUnderlay].
class GlassUnderContent extends SingleChildRenderObjectWidget {
  const GlassUnderContent({
    super.key,
    required this.underlay,
    required this.offscreen,
    super.child,
  });

  final GlassUnderlay underlay;

  /// Whether only the upper glass shows it. If not, it is painted as usual.
  final bool offscreen;

  @override
  RenderGlassUnderContent createRenderObject(BuildContext context) =>
      RenderGlassUnderContent(underlay, offscreen);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderGlassUnderContent renderObject,
  ) => renderObject.update(underlay, offscreen);
}

class RenderGlassUnderContent extends RenderProxyBox {
  RenderGlassUnderContent(this._underlay, this._offscreen);

  GlassUnderlay _underlay;
  bool _offscreen;
  final LayerHandle<ContainerLayer> _picture = LayerHandle<ContainerLayer>();

  /// What it looks like, in its own space.
  ContainerLayer? get picture => _picture.layer;

  /// Goes up whenever [picture] changes.
  int version = 0;

  void update(GlassUnderlay underlay, bool offscreen) {
    if (!identical(underlay, _underlay)) {
      if (identical(_underlay._content, this)) _underlay._content = null;
      _underlay = underlay;
      if (attached) _underlay._content = this;
    }
    if (offscreen != _offscreen) {
      _offscreen = offscreen;
      _picture.layer = null;
      markNeedsPaint();
    }
  }

  // It must not be painted again for what moves around it.
  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _underlay._content = this;
  }

  @override
  void detach() {
    if (identical(_underlay._content, this)) _underlay._content = null;
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_offscreen) {
      super.paint(context, offset);
      return;
    }
    final layer = ContainerLayer();
    // As the framework's SnapshotWidget does it.
    // ignore: invalid_use_of_protected_member
    final own = PaintingContext(layer, Offset.zero & size);
    super.paint(own, Offset.zero);
    // ignore: invalid_use_of_protected_member
    own.stopRecordingIfNeeded();
    _picture.layer = layer;
    version++;
  }

  @override
  void dispose() {
    _picture.layer = null;
    super.dispose();
  }
}
