// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../model/glass_affine.dart';
import 'glass_uniforms.dart' show GlassOrigin;
import 'shader_filter.dart' as filters;

/// How many pieces the shader takes in one draw.
const int kMaxTubePieces = 40;

/// The uniform slots of `tube.frag`, looked up once and reused.
class TubeUniforms {
  TubeUniforms(this.shader);

  final ui.FragmentShader shader;

  /// How many numbers a piece takes in [setTile].
  static const int stride = 10;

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
  late final _tile = shader.getUniformVec4('u_tile');
  late final _bend = shader.getUniformFloat('u_bend');
  late final _far = shader.getUniformFloat('u_far');
  late final _tint = shader.getUniformVec4('u_tint');
  late final _shadow = shader.getUniformFloat('u_shadow');
  late final _count = shader.getUniformFloat('u_count');
  late final _from = shader.getUniformVec4Array('u_from');
  late final _to = shader.getUniformVec4Array('u_to');
  late final _more = shader.getUniformVec2Array('u_more');

  double _pixelSize = 1;
  double _reach = 0;

  /// Sends the look. [bend] is the thickest glass that still bends light more, in
  /// physical pixels.
  void setLook({
    required ui.Color tint,
    required double shadow,
    required double bend,
    required double devicePixelRatio,
  }) {
    _tint.set(tint.r, tint.g, tint.b, tint.a);
    _shadow.set(shadow);
    _bend.set(bend);
    _ratio.set(devicePixelRatio);
  }

  // Away from the fractions that the centers of pixels usually are at. One right
  // on a side could end up in both neighbors or in none.
  static const double _nudge = 0.0371;

  /// Sends the part of the tube to draw, and the first [count] of [pieces], in
  /// physical pixels: `x0 y0 cx cy x1 y1
  /// r0 r1 reach girth`. The girth is how far a piece gets from its chord, its
  /// radius included, and it is negative where a run starts.
  void setTile(ui.Rect tile, Float32List pieces, int count) {
    assert(count <= kMaxTubePieces);
    _tile.set(
      tile.left + _nudge,
      tile.top + _nudge,
      tile.right + _nudge,
      tile.bottom + _nudge,
    );
    _count.set(count.toDouble());
    var reach = 0.0;
    for (var i = 0; i < count; i++) {
      final at = i * stride;
      _from[i].set(pieces[at], pieces[at + 1], pieces[at + 2], pieces[at + 3]);
      _to[i].set(
        pieces[at + 4],
        pieces[at + 5],
        pieces[at + 6],
        pieces[at + 7],
      );
      _more[i].set(pieces[at + 8], pieces[at + 9]);
      reach = math.max(reach, pieces[at + 8]);
    }
    _reach = reach;
    _setFar();
  }

  /// As in `GlassUniforms`, in physical pixels.
  void setPlace({
    required GlassAffine toShape,
    required GlassAffine fromShape,
    double? pixel,
  }) {
    _toShape.set(toShape.a, toShape.b, toShape.c, toShape.d);
    _toShapeShift.set(toShape.dx, toShape.dy);
    _fromShape.set(fromShape.a, fromShape.b, fromShape.c, fromShape.d);
    _fromShapeShift.set(fromShape.dx, fromShape.dy);
    _pixelSize = pixel ?? toShape.scale;
    _pixel.set(_pixelSize);
    _setFar();
  }

  // Strands with opposite slopes melt over one and a half times the reach.
  void _setFar() => _far.set(1.5 * _reach + _pixelSize);

  void setHost({
    required GlassOrigin origin,
    ui.Size view = ui.Size.zero,
    ui.Rect clip = ui.Rect.zero,
  }) {
    _originMode.set(origin.shaderValue);
    _view.set(view.width, view.height);
    _clip.set(clip.left, clip.top, clip.width, clip.height);
  }

  /// Only when the shader paints directly. [size] is the area [image] covers, in
  /// the shader's pixels.
  void setTexture(ui.Image image, {required ui.Size size}) {
    _size.set(size.width, size.height);
    shader.setImageSampler(0, image, filterQuality: ui.FilterQuality.low);
  }

  /// As in `GlassUniforms`.
  void smoothFilterInput() => filters.smoothFilterInput(shader);

  void dispose() => shader.dispose();
}
