// Not part of the public API.
// ignore_for_file: public_member_api_docs
// Ported in spirit from CapturedGlassBackdrop in GlassBackdrop.kt.
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../model/glass_affine.dart';
import '../model/glass_appearance.dart';
import '../model/glass_lens.dart';
import '../model/glass_shape.dart';
import '../shader/glass_uniforms.dart';
import '../shader/lens_uniforms.dart';
import 'glass_backdrop_source.dart';
import 'glass_engine.dart';
import 'glass_underlay.dart';
import 'lens_labels.dart';

/// Paints the shader from an image of the backdrop.
///
/// It takes only the part of the backdrop that this surface can reach. It
/// needs no shader filter, so it is also how browsers get glass.
class CaptureSurface implements GlassSurface {
  CaptureSurface(ui.FragmentShader shader)
    : _uniforms = GlassUniforms(shader),
      _lens = null;

  /// Draws lenses. The request must have one.
  CaptureSurface.lens(ui.FragmentShader shader)
    : _uniforms = null,
      _lens = LensUniforms(shader);

  /// Whether to copy the backdrop from the frame, and not add it again.
  /// Browsers need this.
  static bool copyFromFrame = kIsWeb;

  // One of the two.
  final GlassUniforms? _uniforms;
  final LensUniforms? _lens;
  final LensLabels _labels = LensLabels();
  final BackdropCopies _copies = BackdropCopies();

  /// The copy with the glass below in it, if this glass lies on some.
  _Whole? _whole;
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
    final before = _drawn;
    _drawn = null;
    final backdrop = request.source.render;
    final layer = backdrop?.backdropLayer;
    if (backdrop == null || layer == null) return;

    final dpr = request.devicePixelRatio;
    final toView = request.toView();
    final backdropToView = GlassAffine.of(backdrop.getTransformTo(null));
    if (toView.isFlat || backdropToView.isFlat) return;
    final toBackdrop = toView.then(backdropToView.inverse);
    final reach = request.appearance.sampleReachPx(dpr) / dpr;
    final under = request.under;
    var wanted = toBackdrop.box(request.bounds.inflate(reach));
    if (under?.content case final content?) {
      // All the way along what it can move over, so one copy will do.
      wanted = wanted.expandToInclude(
        GlassAffine.of(content.getTransformTo(null))
            .then(backdropToView.inverse)
            .box((Offset.zero & content.size).inflate(reach + 16)),
      );
    }
    wanted = wanted.intersect(Offset.zero & backdrop.size);
    if (wanted.width <= 0 || wanted.height <= 0) return;
    final scale = request.captureScale;
    final sigma = request.blurSigmaPx * toBackdrop.scale;
    final blur = request.blur == GlassBlur.pass ? sigma * scale : 0.0;
    final copy = _copies.of(
      layer,
      backdrop.size,
      wanted,
      dpr,
      dpr * scale,
      blur,
    );
    if (copy == null) return;
    final BackdropCopy(:region) = copy;
    final image = under == null
        ? copy.image
        : _withGlass(copy, under, backdropToView.inverse, dpr);

    // The shader paints in the group's own space, at the pixel ratio, starting
    // at the corner of what it draws. It reads from the copied region.
    final covered = Size(image.width / scale, image.height / scale);
    final drawn = request.bounds.intersect(toBackdrop.inverse.box(region));
    if (drawn.width <= 0 || drawn.height <= 0) return;
    final labels = _lens == null ? null : _labels.of(under, toView, dpr);
    final look = (
      image: image,
      lens: request.lens,
      labels: labels,
      appearance: request.appearance,
      place: toBackdrop,
      drawn: drawn,
      blur: request.blur,
      dpr: dpr,
    );
    final picture = _picture;
    if (before != null &&
        picture != null &&
        before.look == look &&
        listEquals(before.shapes, request.shapes)) {
      _drawn = before;
      builder.addPicture(at + drawn.topLeft, picture, willChangeHint: true);
      return;
    }
    picture?.dispose();
    _drawn = _Drawn(look, request.shapes);
    final toShape = GlassAffine.shift(drawn.left * dpr, drawn.top * dpr);
    final fromShape = toBackdrop
        .then(GlassAffine.shift(-region.left, -region.top))
        .inPixels(dpr);
    _lens
      ?..setLens(request.lens!, request.shapes.single)
      ..setPlace(
        toShape: toShape,
        fromShape: fromShape,
        devicePixelRatio: dpr,
        pixel: 1 / toView.scale,
      )
      ..setHost(origin: GlassOrigin.shared)
      ..setLabels(labels?.image, labels?.place)
      ..setTexture(image, size: covered);
    _uniforms
      ?..setAppearance(request.appearance, dpr)
      ..setShapes(request.shapes, dpr)
      ..setPlace(
        toShape: toShape,
        fromShape: fromShape,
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
      Paint()..shader = _lens?.shader ?? _uniforms!.shader,
    );
    final next = recorder.endRecording();
    _picture = next;
    builder.addPicture(at + drawn.topLeft, next, willChangeHint: true);
  }

  /// What this surface has drawn in this frame. The same object means the same
  /// pixels.
  _Drawn? _drawn;

  /// [copy] with the glass of [under] on it.
  ui.Image _withGlass(
    BackdropCopy copy,
    GlassUnderlay under,
    GlassAffine viewToBackdrop,
    double dpr,
  ) {
    final glass = [
      for (final surface in under.surfaces?.call() ?? const <GlassSurface>[])
        if (surface is CaptureSurface && surface._drawn != null) surface,
    ];
    final glassAt = (under.toView?.call() ?? const GlassAffine.shift(0, 0))
        .then(viewToBackdrop);
    final parts = _Parts(copy.image, [
      for (final surface in glass) surface._drawn!,
    ], glassAt);
    final last = _whole;
    // Each one costs a frame or so, and nobody sees half a pixel in a lens.
    if (last != null && last.parts.isNear(parts, 0.5 / dpr)) return last.image;

    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
      ..scale(1 / copy.ratio)
      ..drawImage(copy.image, Offset.zero, Paint());
    final behind = recorder.endRecording();
    final region = copy.region;
    final builder = ui.SceneBuilder()
      ..pushTransform(
        (Matrix4.diagonal3Values(
          copy.ratio,
          copy.ratio,
          1,
        )..translateByDouble(-region.left, -region.top, 0, 1)).storage,
      )
      ..addPicture(region.topLeft, behind)
      ..pushTransform(glassAt.matrix.storage);
    for (final surface in glass) {
      builder.addPicture(surface._drawn!.look.drawn.topLeft, surface._picture!);
    }
    builder.pop();
    builder.pop();
    final scene = builder.build();
    try {
      final image = scene.toImageSync(copy.image.width, copy.image.height);
      last?.image.dispose();
      _whole = _Whole(parts, image);
      return image;
    } finally {
      scene.dispose();
      behind.dispose();
    }
  }

  @override
  void dispose() {
    _picture?.dispose();
    _picture = null;
    _copies.dispose();
    _whole?.image.dispose();
    _whole = null;
    _labels.dispose();
    _lens?.dispose();
    _uniforms?.dispose();
  }
}

/// Takes copies of the backdrop, and keeps the last one for as long as it will do.
class BackdropCopies {
  BackdropCopy? _copy;

  /// How much more than it needs a copy has on every side, if the backdrop
  /// stands still. Glass that moves can then use it for a while.
  static const double _leastSpare = 64;

  /// Doubles with every copy of the same backdrop. Each one can cost a frame, so
  /// glass on the move soon has a copy of everywhere it goes.
  double _spare = _leastSpare;

  /// A copy of the backdrop with all of [wanted] in it. The last one, if that
  /// still is what the backdrop looks like.
  BackdropCopy? of(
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
    dispose();
    final version = layer.version;
    var image = CaptureSurface.copyFromFrame
        ? layer.toImageFromFrame(region, pixelRatio: ratio)
        : layer.toImageSync(region, pixelRatio: ratio);
    if (image == null) return null;
    if (blur > 0) {
      final sharp = image;
      image = _blurred(sharp, blur);
      sharp.dispose();
    }
    return _copy = BackdropCopy(layer, version, image, region, ratio, blur);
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

  void dispose() {
    _copy?.image.dispose();
    _copy = null;
  }
}

/// A part of the backdrop, and what it was copied from.
class BackdropCopy {
  BackdropCopy(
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

/// A copy of the backdrop with glass on it, and what it was put together from.
class _Whole {
  _Whole(this.parts, this.image);

  final _Parts parts;
  final ui.Image image;
}

/// What a copy with glass on it was put together from.
class _Parts {
  _Parts(this.backdrop, this.glass, this.glassAt);

  final ui.Image backdrop;
  final List<_Drawn> glass;
  final GlassAffine glassAt;

  /// Whether [other] is the same, but for having moved less than [distance].
  bool isNear(_Parts other, double distance) {
    if (!identical(backdrop, other.backdrop) ||
        glass.length != other.glass.length) {
      return false;
    }
    for (var i = 0; i < glass.length; i++) {
      final drawn = glass[i];
      if (_isNear(glassAt, other.glassAt, drawn.look.drawn, distance) &&
          drawn.isNear(other.glass[i], distance)) {
        continue;
      }
      return false;
    }
    return true;
  }
}

/// All that decides what a surface looks like.
class _Drawn {
  _Drawn(this.look, this.shapes);

  final ({
    ui.Image image,
    GlassLensOptics? lens,
    ({ui.Image image, GlassAffine place})? labels,
    GlassAppearance appearance,
    GlassAffine place,
    Rect drawn,
    GlassBlur blur,
    double dpr,
  })
  look;
  final List<GlassShapeData> shapes;

  /// Whether [other] is the same, but for having moved less than [distance].
  bool isNear(_Drawn other, double distance) {
    if (identical(this, other)) return true;
    final next = other.look;
    if (!identical(look.image, next.image) ||
        look.appearance != next.appearance ||
        look.blur != next.blur ||
        look.dpr != next.dpr ||
        shapes.length != other.shapes.length ||
        !_isNear(look.place, next.place, look.drawn, distance)) {
      return false;
    }
    for (var i = 0; i < shapes.length; i++) {
      final a = shapes[i];
      final b = other.shapes[i];
      final edge = Offset(
        a.halfSize.width - b.halfSize.width,
        a.halfSize.height - b.halfSize.height,
      );
      if ((a.center - b.center).distance + edge.distance > distance) {
        return false;
      }
      // Its size goes along with the rest, and so do its corners.
      final moved = GlassShapeData(
        center: b.center,
        halfSize: b.halfSize,
        radii: b.radii,
        tint: a.tint,
        mergeRadius: a.mergeRadius,
        form: a.form,
        bulge: a.bulge,
        turn: a.turn,
        glow: a.glow,
        emphasis: a.emphasis,
      );
      if (moved != b) return false;
      final corners = a.radii;
      final others = b.radii;
      for (final (r, other) in [
        (corners.topLeft, others.topLeft),
        (corners.topRight, others.topRight),
        (corners.bottomLeft, others.bottomLeft),
        (corners.bottomRight, others.bottomRight),
      ]) {
        if ((r - other).abs() > distance) return false;
      }
    }
    return true;
  }
}

/// Whether [a] and [b] put every corner of [box] in the same place, give or take
/// [distance].
bool _isNear(GlassAffine a, GlassAffine b, Rect box, double distance) {
  Offset at(GlassAffine to, Offset p) => Offset(
    to.a * p.dx + to.c * p.dy + to.dx,
    to.b * p.dx + to.d * p.dy + to.dy,
  );
  return a == b ||
      [
        box.topLeft,
        box.topRight,
        box.bottomLeft,
        box.bottomRight,
      ].every((p) => (at(a, p) - at(b, p)).distance <= distance);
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
