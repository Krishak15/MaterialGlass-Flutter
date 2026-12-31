// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'dart:ui' as ui;

import '../model/glass_affine.dart';
import 'glass_uniforms.dart' show GlassOrigin;

/// The uniform slots of `progressive_blur.frag`, looked up once and reused.
class BlurUniforms {
  BlurUniforms(this.shader) {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0x00000000), ui.BlendMode.src);
    final picture = recorder.endRecording();
    _nothing = picture.toImageSync(1, 1);
    picture.dispose();
  }

  final ui.FragmentShader shader;
  late final ui.Image _nothing;

  late final _size = shader.getUniformVec2('u_size');
  late final _originMode = shader.getUniformFloat('u_origin_mode');
  late final _view = shader.getUniformVec2('u_view');
  late final _clip = shader.getUniformVec4('u_clip');
  late final _toShape = shader.getUniformVec4('u_to_shape');
  late final _toShapeShift = shader.getUniformVec2('u_to_shape_shift');
  late final _fromShape = shader.getUniformVec4('u_from_shape');
  late final _fromShapeShift = shader.getUniformVec2('u_from_shape_shift');
  late final _box = shader.getUniformVec2('u_box');
  late final _edge = shader.getUniformVec4('u_edge');
  late final _fade = shader.getUniformVec2('u_fade');
  late final _axis = shader.getUniformVec2('u_axis');

  /// Sends the blur itself, its lengths in physical pixels.
  void setBlur({
    required ui.Size box,
    required bool fromTop,
    required double extent,
    required double sigma,
    required double hold,
    required double falloff,
  }) {
    _box.set(box.width, box.height);
    _edge.set(fromTop ? 0 : box.height, fromTop ? 1 : -1, extent, sigma);
    _fade.set(hold, falloff);
  }

  /// Which way the next pass blurs.
  void setPass({required bool across}) =>
      _axis.set(across ? 1 : 0, across ? 0 : 1);

  /// As in `GlassUniforms`, in physical pixels.
  void setPlace(GlassAffine fromShape) {
    final to = fromShape.inverse;
    _toShape.set(to.a, to.b, to.c, to.d);
    _toShapeShift.set(to.dx, to.dy);
    _fromShape.set(fromShape.a, fromShape.b, fromShape.c, fromShape.d);
    _fromShapeShift.set(fromShape.dx, fromShape.dy);
  }

  void setHost({
    required GlassOrigin origin,
    ui.Size view = ui.Size.zero,
    ui.Rect clip = ui.Rect.zero,
  }) {
    _originMode.set(origin.shaderValue);
    _view.set(view.width, view.height);
    _clip.set(clip.left, clip.top, clip.width, clip.height);
  }

  /// Only when the shader paints directly.
  void setTexture(ui.Image image) {
    _size.set(image.width.toDouble(), image.height.toDouble());
    shader.setImageSampler(0, image, filterQuality: ui.FilterQuality.low);
  }

  /// As in `GlassUniforms`: a stand-in, only for how it is sampled.
  void smoothFilterInput() =>
      shader.setImageSampler(0, _nothing, filterQuality: ui.FilterQuality.low);

  void dispose() {
    _nothing.dispose();
    shader.dispose();
  }
}
