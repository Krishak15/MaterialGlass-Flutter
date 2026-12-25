// Not part of the public API.
// ignore_for_file: public_member_api_docs
// Ported from the uniform setters in GlassShader.kt.
import 'dart:math' as math;
import 'dart:ui' as ui;

import '../model/glass_appearance.dart';
import '../model/glass_shape.dart';

/// Where the texture sits relative to the shapes. The numbers match
/// `u_origin_mode` in the shader.
enum GlassOrigin {
  /// The shader compares sizes and picks between [view] and [clip].
  auto(0),

  /// The texture covers the whole view.
  view(1),

  /// The texture covers the clip, plus an even margin.
  clip(2),

  /// Shapes are already given in the texture's own pixels.
  shared(3);

  const GlassOrigin(this.shaderValue);
  final double shaderValue;
}

/// Android turns a blur radius into a Gaussian sigma this way, as far as I
/// know. Phase 0 checks it by eye against the original.
double blurSigmaFromRadius(double radiusPx) =>
    radiusPx <= 0 ? 0 : 0.57735 * radiusPx + 0.5;

/// One shader object and its uniform slots, looked up once and reused.
class GlassUniforms {
  GlassUniforms(this.shader) {
    // Fixed in the original too.
    shader.getUniformFloat('lightAngle').set(math.pi / 4);
    shader.getUniformFloat('fresnelPower').set(1);
    shader.getUniformFloat('rimSharpness').set(4);
    shader.getUniformFloat('rimStrength').set(1);
    shader.getUniformFloat('rimFloor').set(0.15);
  }

  final ui.FragmentShader shader;

  late final _size = shader.getUniformVec2('u_size');
  late final _originMode = shader.getUniformFloat('u_origin_mode');
  late final _view = shader.getUniformVec2('u_view');
  late final _clip = shader.getUniformVec4('u_clip');
  late final _blurSigma = shader.getUniformFloat('u_blur_sigma');
  late final _count = shader.getUniformFloat('count');
  late final _centers = shader.getUniformVec2Array('centers');
  late final _halfSizes = shader.getUniformVec2Array('halfSizes');
  late final _cornerRadii = shader.getUniformVec4Array('cornerRadii');
  late final _tints = shader.getUniformVec4Array('tints');
  late final _mergeRadii = shader.getUniformFloatArray('mergeRadii');
  late final _extrusion = shader.getUniformFloat('extrusion');
  late final _bevelWidth = shader.getUniformFloat('bevelWidth');
  late final _strength = shader.getUniformFloat('strength');
  late final _aberration = shader.getUniformFloat('aberration');

  void setAppearance(GlassAppearance appearance, double devicePixelRatio) {
    final scale = devicePixelRatio / kReferencePixelRatio;
    _extrusion.set(appearance.extrusion * devicePixelRatio);
    _bevelWidth.set(appearance.bevelWidth * devicePixelRatio);
    _strength.set(appearance.strength * scale);
    _aberration.set(appearance.aberration * scale);
  }

  /// Sends [shapes] in physical pixels. [origin] is where the shapes' own
  /// space starts, in the shader's space, in physical pixels.
  void setShapes(
    List<GlassShapeData> shapes,
    ui.Offset origin,
    double devicePixelRatio,
  ) {
    assert(shapes.length <= kMaxGlassShapes);
    _count.set(shapes.length.toDouble());
    for (var i = 0; i < shapes.length; i++) {
      final s = shapes[i];
      _centers[i].set(
        s.center.dx * devicePixelRatio + origin.dx,
        s.center.dy * devicePixelRatio + origin.dy,
      );
      _halfSizes[i].set(
        s.halfSize.width * devicePixelRatio,
        s.halfSize.height * devicePixelRatio,
      );
      _cornerRadii[i].set(
        s.radii.topLeft * devicePixelRatio,
        s.radii.topRight * devicePixelRatio,
        s.radii.bottomRight * devicePixelRatio,
        s.radii.bottomLeft * devicePixelRatio,
      );
      _tints[i].set(s.tint.r, s.tint.g, s.tint.b, s.tint.a);
      _mergeRadii[i].set(s.mergeRadius * devicePixelRatio);
    }
  }

  /// [blurSigma] is in physical pixels, and only for a blur in the shader.
  void setHost({
    required GlassOrigin origin,
    required double blurSigma,
    ui.Size view = ui.Size.zero,
    ui.Rect clip = ui.Rect.zero,
  }) {
    _originMode.set(origin.shaderValue);
    _view.set(view.width, view.height);
    _clip.set(clip.left, clip.top, clip.width, clip.height);
    _blurSigma.set(blurSigma);
  }

  /// Only when the shader paints directly. As a filter, the engine sets both.
  ///
  /// [size] is the area [image] covers, in the shader's pixels, when that is
  /// not its own size.
  void setTexture(ui.Image image, {ui.Size? size}) {
    _size.set(
      size?.width ?? image.width.toDouble(),
      size?.height ?? image.height.toDouble(),
    );
    shader.setImageSampler(0, image, filterQuality: ui.FilterQuality.low);
  }

  /// Makes the shader read smoothly between pixels when it runs as a filter.
  ///
  /// `ImageFilter.shader` takes no filter quality. The engine puts its own
  /// texture in the first sampler but keeps the sampling set there, and with
  /// nothing set it picks the nearest pixel, which makes bent edges jagged.
  /// So this sets a one-pixel stand-in, only for its sampling.
  void smoothFilterInput() {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawPaint(ui.Paint());
    final picture = recorder.endRecording();
    final image = picture.toImageSync(1, 1);
    shader.setImageSampler(0, image, filterQuality: ui.FilterQuality.low);
    // The shader keeps its own hold on the pixels.
    image.dispose();
    picture.dispose();
  }

  void dispose() => shader.dispose();
}
