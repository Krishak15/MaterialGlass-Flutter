// Not part of the public API.
// ignore_for_file: public_member_api_docs
// Ported in spirit from CapturedGlassBackdrop in GlassBackdrop.kt.
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../model/glass_affine.dart';
import '../shader/glass_uniforms.dart';
import 'glass_engine.dart';

/// Paints the shader from an image of the backdrop.
///
/// It takes only the part of the backdrop that this surface can reach. It
/// needs no shader filter, so it is also how browsers get glass.
class CaptureSurface implements GlassSurface {
  CaptureSurface(ui.FragmentShader shader) : _uniforms = GlassUniforms(shader);

  /// Whether to copy the backdrop from the frame, and not add it again.
  /// Browsers need this.
  static bool copyFromFrame = kIsWeb;

  final GlassUniforms _uniforms;
  final List<ui.Image> _images = [];
  ui.Picture? _picture;

  @override
  void paint(
    PaintingContext context,
    Offset offset,
    GlassPaintRequest request,
  ) {
    context.addLayer(_CaptureLayer(this, request, offset));
  }

  /// Called while the frame's scene is put together. By then the backdrop has
  /// painted this frame, so the glass is never a frame behind.
  void _addTo(ui.SceneBuilder builder, GlassPaintRequest request, Offset at) {
    _release();
    final backdrop = request.source.render;
    final layer = backdrop?.backdropLayer;
    if (backdrop == null || layer == null) return;

    final dpr = request.devicePixelRatio;
    final toView = request.toView();
    final backdropToView = GlassAffine.of(backdrop.getTransformTo(null));
    if (toView.isFlat || backdropToView.isFlat) return;
    final toBackdrop = toView.then(backdropToView.inverse);
    final reach = request.appearance.sampleReachPx(dpr) / dpr;
    final wanted = toBackdrop
        .box(request.bounds.inflate(reach))
        .intersect(Offset.zero & backdrop.size);
    if (wanted.width <= 0 || wanted.height <= 0) return;
    // Whole pixels, so the copy lines up with the screen.
    final region = Rect.fromLTRB(
      (wanted.left * dpr).floorToDouble() / dpr,
      (wanted.top * dpr).floorToDouble() / dpr,
      (wanted.right * dpr).ceilToDouble() / dpr,
      (wanted.bottom * dpr).ceilToDouble() / dpr,
    );

    final scale = request.captureScale;
    var image = copyFromFrame
        ? layer.toImageFromFrame(region, pixelRatio: dpr * scale)
        : layer.toImageSync(region, pixelRatio: dpr * scale);
    if (image == null) return;
    _images.add(image);
    final sigma = request.blurSigmaPx * toBackdrop.scale;
    if (request.blur == GlassBlur.pass && sigma > 0) {
      image = _blurred(image, sigma * scale);
      _images.add(image);
    }

    // The shader paints in the group's own space, at the pixel ratio, starting
    // at the corner of what it draws. It reads from the copied region.
    final covered = Size(image.width / scale, image.height / scale);
    final drawn = request.bounds.intersect(toBackdrop.inverse.box(region));
    if (drawn.width <= 0 || drawn.height <= 0) return;
    _uniforms
      ..setAppearance(request.appearance, dpr)
      ..setShapes(request.shapes, dpr)
      ..setPlace(
        toShape: GlassAffine.shift(drawn.left * dpr, drawn.top * dpr),
        fromShape: toBackdrop
            .then(GlassAffine.shift(-region.left, -region.top))
            .inPixels(dpr),
        pixel: 1 / toView.scale,
      )
      ..setHost(
        origin: GlassOrigin.shared,
        blurSigma: request.blur == GlassBlur.shader ? sigma : 0,
      )
      ..setTexture(image, size: covered);

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder)..scale(1 / dpr);
    canvas.drawRect(
      Offset.zero & (drawn.size * dpr),
      Paint()..shader = _uniforms.shader,
    );
    final picture = recorder.endRecording();
    _picture = picture;
    builder.addPicture(at + drawn.topLeft, picture, willChangeHint: true);
  }

  static ui.Image _blurred(ui.Image image, double sigma) {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawImage(
      image,
      Offset.zero,
      Paint()
        ..imageFilter = ui.ImageFilter.blur(
          sigmaX: sigma,
          sigmaY: sigma,
          tileMode: TileMode.clamp,
        ),
    );
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(image.width, image.height);
    } finally {
      picture.dispose();
    }
  }

  void _release() {
    _picture?.dispose();
    _picture = null;
    for (final image in _images) {
      image.dispose();
    }
    _images.clear();
  }

  @override
  void dispose() {
    _release();
    _uniforms.dispose();
  }
}

class _CaptureLayer extends Layer {
  _CaptureLayer(this._surface, this._request, this._offset);

  final CaptureSurface _surface;
  final GlassPaintRequest _request;
  final Offset _offset;

  // The backdrop can change without this group repainting.
  @override
  bool get alwaysNeedsAddToScene => true;

  @override
  void addToScene(ui.SceneBuilder builder) =>
      _surface._addTo(builder, _request, _offset);
}
