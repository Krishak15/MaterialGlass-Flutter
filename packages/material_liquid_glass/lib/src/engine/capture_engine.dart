// Not part of the public API.
// ignore_for_file: public_member_api_docs
// Ported in spirit from CapturedGlassBackdrop in GlassBackdrop.kt.
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../model/glass_affine.dart';
import '../shader/glass_uniforms.dart';
import 'glass_backdrop_source.dart';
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
  _Copy? _copy;
  ui.Picture? _picture;

  /// How much more than it needs a copy has on every side, if the backdrop
  /// stands still. Glass that moves can then use it for a while.
  static const double _leastSpare = 64;

  /// Doubles with every copy of the same backdrop. Each one can cost a frame, so
  /// glass on the move soon has a copy of everywhere it goes.
  double _spare = _leastSpare;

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
    _picture?.dispose();
    _picture = null;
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
    final scale = request.captureScale;
    final sigma = request.blurSigmaPx * toBackdrop.scale;
    final blur = request.blur == GlassBlur.pass ? sigma * scale : 0.0;
    final copy = _copyOf(layer, backdrop.size, wanted, dpr, dpr * scale, blur);
    if (copy == null) return;
    final _Copy(:image, :region) = copy;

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

  /// A copy of the backdrop with all of [wanted] in it. The last one, if that
  /// still is what the backdrop looks like.
  _Copy? _copyOf(
    GlassBackdropLayer layer,
    Size size,
    Rect wanted,
    double dpr,
    double ratio,
    double blur,
  ) {
    final last = _copy;
    final still =
        last != null &&
        identical(last.layer, layer) &&
        last.version == layer.version;
    if (still &&
        last.ratio == ratio &&
        // It changes a little as glass is pressed.
        (last.blur - blur).abs() <= 0.02 * blur &&
        last.region.left <= wanted.left &&
        last.region.top <= wanted.top &&
        last.region.right >= wanted.right &&
        last.region.bottom >= wanted.bottom) {
      return last;
    }
    var part = wanted;
    if (still) {
      part = wanted.inflate(_spare).intersect(Offset.zero & size);
      _spare *= 2;
    } else {
      _spare = _leastSpare;
    }
    // Whole pixels, so the copy lines up with the screen.
    final region = Rect.fromLTRB(
      (part.left * dpr).floorToDouble() / dpr,
      (part.top * dpr).floorToDouble() / dpr,
      (part.right * dpr).ceilToDouble() / dpr,
      (part.bottom * dpr).ceilToDouble() / dpr,
    );
    _dropCopy();
    final version = layer.version;
    var image = copyFromFrame
        ? layer.toImageFromFrame(region, pixelRatio: ratio)
        : layer.toImageSync(region, pixelRatio: ratio);
    if (image == null) return null;
    if (blur > 0) {
      final sharp = image;
      image = _blurred(sharp, blur);
      sharp.dispose();
    }
    return _copy = _Copy(layer, version, image, region, ratio, blur);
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

  void _dropCopy() {
    _copy?.image.dispose();
    _copy = null;
  }

  @override
  void dispose() {
    _picture?.dispose();
    _picture = null;
    _dropCopy();
    _uniforms.dispose();
  }
}

/// A part of the backdrop, and what it was copied from.
class _Copy {
  _Copy(
    this.layer,
    this.version,
    this.image,
    this.region,
    this.ratio,
    this.blur,
  );

  final GlassBackdropLayer layer;
  final int version;
  final ui.Image image;
  final Rect region;
  final double ratio;
  final double blur;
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
