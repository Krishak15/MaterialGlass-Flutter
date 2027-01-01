// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import '../model/glass_affine.dart';
import '../shader/blur_uniforms.dart';
import '../shader/glass_uniforms.dart' show GlassOrigin;
import '../shader/shader_filter.dart';
import 'capture_engine.dart';
import 'filter_engine.dart';
import 'glass_backdrop_source.dart';
import 'plain_engine.dart' show paintTransparent;

/// What an [EdgeBlur] draws, in logical pixels.
typedef EdgeBlurRequest = ({
  Size size,
  bool fromTop,
  double extent,
  double sigma,
  double hold,
  double falloff,
  double devicePixelRatio,
});

/// The blur along one edge of a box, drawn with the shader.
class EdgeBlur {
  /// Calls [createShader] for each of the two passes.
  EdgeBlur(ui.FragmentShader Function() createShader)
    : _across = BlurUniforms(createShader())..setPass(across: true),
      _down = BlurUniforms(createShader())..setPass(across: false) {
    _across.smoothFilterInput();
    _down.smoothFilterInput();
  }

  // One each: browsers may read the values only after the next ones are set.
  final BlurUniforms _across;
  final BlurUniforms _down;

  static Rect areaOf(EdgeBlurRequest request) => Rect.fromLTWH(
    0,
    request.fromTop ? 0 : request.size.height - request.extent,
    request.size.width,
    request.extent,
  );

  static void _setBlur(BlurUniforms uniforms, EdgeBlurRequest request) {
    final dpr = request.devicePixelRatio;
    uniforms.setBlur(
      box: request.size * dpr,
      fromTop: request.fromTop,
      extent: request.extent * dpr,
      sigma: request.sigma * dpr,
      hold: request.hold,
      falloff: request.falloff,
    );
  }

  /// Blurs what is on the screen by now: across, and then down.
  void paintFilters(
    PaintingContext context,
    Offset offset,
    EdgeBlurRequest request, {
    required Size viewSize,
    required GlassOrigin origin,
    required GlassAffine Function() toView,
  }) {
    final area = areaOf(request);
    ui.ImageFilter filter(BlurUniforms uniforms) {
      final dpr = request.devicePixelRatio;
      final place = toView();
      if (place.isFlat) return ui.ImageFilter.blur();
      final clip = place.box(area);
      _setBlur(uniforms, request);
      uniforms
        ..setPlace(place.inPixels(dpr))
        ..setHost(
          origin: origin,
          view: viewSize * dpr,
          clip: Rect.fromLTWH(
            clip.left * dpr,
            clip.top * dpr,
            clip.width * dpr,
            clip.height * dpr,
          ),
        );
      return shaderFilter(uniforms.shader);
    }

    context.pushClipRect(true, offset, area, (context, offset) {
      for (final uniforms in [_across, _down]) {
        context.pushLayer(
          LiveFilterLayer(() => filter(uniforms)),
          paintTransparent(area),
          offset,
        );
      }
    }, clipBehavior: Clip.hardEdge);
  }

  GlassBackdropLayer? _layer;
  int _version = -1;
  EdgeBlurRequest? _drawn;
  ui.Picture? _picture;
  ui.Image? _half;

  /// Draws a blurred copy of what is in [layer], which is in this frame already.
  void addCopy(
    ui.SceneBuilder builder,
    Offset offset,
    GlassBackdropLayer layer,
    EdgeBlurRequest request,
  ) {
    final area = areaOf(request);
    if (_picture == null ||
        !identical(layer, _layer) ||
        layer.version != _version ||
        request != _drawn) {
      _layer = layer;
      _version = layer.version;
      _drawn = request;
      _draw(layer, request, area);
    }
    if (_picture case final picture?) {
      builder.addPicture(offset + area.topLeft, picture, willChangeHint: true);
    }
  }

  void _draw(GlassBackdropLayer layer, EdgeBlurRequest request, Rect area) {
    _dropPicture();
    final dpr = request.devicePixelRatio;
    final size = request.size;
    // As far in as the blur at any place in the area can read.
    final reach = math.min(
      size.height,
      math.max(
            request.extent,
            request.extent * request.hold + 3 * request.sigma,
          ) +
          1,
    );
    final top = request.fromTop
        ? 0.0
        : ((size.height - reach) * dpr).floorToDouble() / dpr;
    final bottom = request.fromTop ? reach : size.height;
    final region = Rect.fromLTRB(0, top, size.width, bottom);
    final image = CaptureSurface.copyFromFrame
        ? layer.toImageFromFrame(region, pixelRatio: dpr)
        : layer.toImageSync(region, pixelRatio: dpr);
    if (image == null) return;

    for (final uniforms in [_across, _down]) {
      _setBlur(uniforms, request);
      uniforms
        ..setHost(origin: GlassOrigin.shared)
        ..setPlace(GlassAffine.shift(0, -top * dpr));
    }
    _across.setTexture(image);
    final first = ui.PictureRecorder();
    ui.Canvas(first).drawRect(
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Paint()
        ..blendMode = BlendMode.src
        ..shader = _across.shader,
    );
    final across = first.endRecording();
    final half = across.toImageSync(image.width, image.height);
    across.dispose();
    image.dispose();

    // The canvas starts at the corner of the area, and the image at that of the
    // region.
    final shift = Offset(0, area.top - top) * dpr;
    _down.setTexture(half);
    final second = ui.PictureRecorder();
    ui.Canvas(second)
      ..scale(1 / dpr)
      ..translate(0, -shift.dy)
      ..drawRect(
        shift & (area.size * dpr),
        Paint()
          ..isAntiAlias = false
          ..shader = _down.shader,
      );
    _half = half;
    _picture = second.endRecording();
  }

  void _dropPicture() {
    _picture?.dispose();
    _picture = null;
    _half?.dispose();
    _half = null;
  }

  void dispose() {
    _dropPicture();
    _layer = null;
    _across.dispose();
    _down.dispose();
  }
}

/// Holds content, and draws copies of its edges in place of them.
///
/// The content's own edges are left out, as they would show through a copy that
/// is clear in parts.
class EdgeCopyLayer extends ContainerLayer {
  EdgeCopyLayer(this._layerOf, this._edges, this._offset);

  final GlassBackdropLayer? Function() _layerOf;
  final List<(EdgeBlur, EdgeBlurRequest)> _edges;
  final Offset _offset;

  // A copy that adds the content again replaces what the layers above hold on to.
  @override
  bool get alwaysNeedsAddToScene => !CaptureSurface.copyFromFrame;

  @override
  void addToScene(ui.SceneBuilder builder) {
    final size = _edges.first.$2.size;
    var top = 0.0;
    var bottom = size.height;
    for (final (_, request) in _edges) {
      final area = EdgeBlur.areaOf(request);
      request.fromTop ? top = area.bottom : bottom = area.top;
    }
    builder.pushClipRect(
      Rect.fromLTRB(0, top, size.width, bottom).shift(_offset),
      clipBehavior: Clip.hardEdge,
    );
    addChildrenToScene(builder);
    builder.pop();
    final layer = _layerOf();
    if (layer == null) return;
    for (final (blur, request) in _edges) {
      blur.addCopy(builder, _offset, layer, request);
    }
  }
}

/// The blur along one edge without the shader: a few plain ones on top of each
/// other, each reaching less far than the last.
void paintPlainEdge(
  PaintingContext context,
  Offset offset,
  EdgeBlurRequest request,
) {
  const steps = 10;
  double variance(int step) {
    if (step >= steps) return 0;
    final left = math.min(
      1.0,
      (1 - (step + 0.5) / steps) / math.max(1 - request.hold, 0.001),
    );
    final sigma = request.sigma * math.pow(left, request.falloff);
    return sigma * sigma;
  }

  for (var step = steps - 1; step >= 0; step--) {
    final sigma = math.sqrt(variance(step) - variance(step + 1));
    if (sigma == 0) continue;
    final area = EdgeBlur.areaOf((
      size: request.size,
      fromTop: request.fromTop,
      extent: request.extent * (step + 1) / steps,
      sigma: sigma,
      hold: request.hold,
      falloff: request.falloff,
      devicePixelRatio: request.devicePixelRatio,
    ));
    context.pushClipRect(true, offset, area, (context, offset) {
      context.pushLayer(
        BackdropFilterLayer(
          filter: ui.ImageFilter.blur(
            sigmaX: sigma,
            sigmaY: sigma,
            tileMode: TileMode.mirror,
          ),
        ),
        paintTransparent(area),
        offset,
      );
    }, clipBehavior: Clip.hardEdge);
  }
}
