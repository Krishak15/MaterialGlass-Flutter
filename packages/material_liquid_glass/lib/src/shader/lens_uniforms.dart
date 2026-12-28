// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'dart:ui' as ui;

import '../model/glass_affine.dart';
import '../model/glass_lens.dart';
import '../model/glass_shape.dart';
import 'glass_uniforms.dart' show GlassOrigin;

/// The uniform slots of `lens.frag`, looked up once and reused.
class LensUniforms {
  LensUniforms(this.shader) {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0x00000000), ui.BlendMode.src);
    final picture = recorder.endRecording();
    _nothing = picture.toImageSync(1, 1);
    picture.dispose();
  }

  final ui.FragmentShader shader;

  /// Stands in for a texture that isn't there.
  late final ui.Image _nothing;

  late final _size = shader.getUniformVec2('u_size');
  late final _originMode = shader.getUniformFloat('u_origin_mode');
  late final _view = shader.getUniformVec2('u_view');
  late final _clip = shader.getUniformVec4('u_clip');
  late final _toShape = shader.getUniformVec4('u_to_shape');
  late final _toShapeShift = shader.getUniformVec2('u_to_shape_shift');
  late final _fromShape = shader.getUniformVec4('u_from_shape');
  late final _fromShapeShift = shader.getUniformVec2('u_from_shape_shift');
  late final _pixel = shader.getUniformFloat('u_pixel');
  late final _ratio = shader.getUniformFloat('u_ratio');
  late final _box = shader.getUniformVec4('u_box');
  late final _radius = shader.getUniformFloat('u_radius');
  late final _state = shader.getUniformVec3('u_state');
  late final _look = shader.getUniformVec4('u_look');
  late final _toLabel = shader.getUniformVec4('u_to_label');
  late final _toLabelShift = shader.getUniformVec3('u_to_label_shift');

  /// Sends the lens itself, in logical pixels in its group's space.
  void setLens(GlassLensOptics lens, GlassShapeData shape) {
    _box.set(
      shape.center.dx,
      shape.center.dy,
      shape.halfSize.width,
      shape.halfSize.height,
    );
    _radius.set(shape.radii.topLeft);
    _state.set(lens.lift.clamp(0.0, 1.0), lens.expansion, lens.magnification);
    final look = lens.appearance;
    _look.set(look.refraction, look.dispersion, look.outline, look.shadow);
  }

  /// As in `GlassUniforms`, in physical pixels. [pixel] is how large a pixel of
  /// the screen is in the lens's space.
  void setPlace({
    required GlassAffine toShape,
    required GlassAffine fromShape,
    required double devicePixelRatio,
    double? pixel,
  }) {
    _toShape.set(toShape.a, toShape.b, toShape.c, toShape.d);
    _toShapeShift.set(toShape.dx, toShape.dy);
    _fromShape.set(fromShape.a, fromShape.b, fromShape.c, fromShape.d);
    _fromShapeShift.set(fromShape.dx, fromShape.dy);
    _pixel.set((pixel ?? toShape.scale) / devicePixelRatio);
    _ratio.set(devicePixelRatio);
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

  /// Sends the picture of what lies on the glass below. [place] takes a place in
  /// the lens's space to one in the picture, from 0 to 1.
  void setLabels(ui.Image? image, GlassAffine? place) {
    final at = place ?? const GlassAffine.shift(0, 0);
    _toLabel.set(at.a, at.b, at.c, at.d);
    _toLabelShift.set(at.dx, at.dy, image == null || place == null ? 0 : 1);
    shader.setImageSampler(
      1,
      image ?? _nothing,
      filterQuality: ui.FilterQuality.low,
    );
  }

  /// Only when the shader paints directly.
  void setTexture(ui.Image image, {required ui.Size size}) {
    _size.set(size.width, size.height);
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
