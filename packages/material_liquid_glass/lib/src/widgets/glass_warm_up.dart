import 'dart:typed_data';
import 'dart:ui' as ui;

import '../model/glass_affine.dart';
import '../model/glass_appearance.dart';
import '../model/glass_lens.dart';
import '../model/glass_shape.dart';
import '../shader/blur_uniforms.dart';
import '../shader/glass_program.dart';
import '../shader/glass_uniforms.dart';
import '../shader/lens_uniforms.dart';
import '../shader/shader_filter.dart';
import '../shader/tube_uniforms.dart';

/// Start-up for the package.
abstract final class MaterialGlass {
  /// Loads the shaders and draws each once offscreen, so the first glass on
  /// screen is less likely to stall. Optional, and it never throws.
  ///
  /// Waiting for it before `runApp` delays the first frame. Calling it
  /// without waiting is fine: glass shows its plain look until it is done.
  static Future<void> ensureInitialized() async {
    await GlassProgram.instance.load();
    if (GlassProgram.instance.state != GlassProgramState.ready) return;
    try {
      // Never lets a stuck draw hold up the app.
      await _drawOnce().timeout(const Duration(seconds: 2));
    } catch (_) {
      // Only a head start. The real draw reports its own problems.
    }
  }

  static Future<void> _drawOnce() async {
    const side = 32;
    const shape = GlassShapeData(
      center: ui.Offset(16, 16),
      halfSize: ui.Size(14, 14),
      radii: GlassCornerRadii(
        topLeft: 7,
        topRight: 7,
        bottomRight: 7,
        bottomLeft: 7,
      ),
      tint: ui.Color(0x80FFFFFF),
      mergeRadius: 0,
    );
    final uniforms = GlassUniforms(GlassProgram.instance.createShader())
      ..setAppearance(const GlassAppearance(), 1)
      ..setShapes(const [shape], 1)
      ..setPlace(
        toShape: const GlassAffine.shift(0, 0),
        fromShape: const GlassAffine.shift(0, 0),
      )
      ..setHost(origin: GlassOrigin.shared, blurSigma: 0);

    final under = ui.PictureRecorder();
    ui.Canvas(under).drawPaint(ui.Paint()..color = const ui.Color(0xFF808080));
    final underPicture = under.endRecording();
    final image = underPicture.toImageSync(side, side);
    uniforms.setTexture(image);
    final lens = LensUniforms(GlassProgram.instance.createLensShader())
      ..setLens(
        const GlassLensOptics(
          appearance: GlassLensAppearance(),
          lift: 1,
          expansion: 1,
          magnification: 1,
        ),
        shape,
      )
      ..setPlace(
        toShape: const GlassAffine.shift(0, 0),
        fromShape: const GlassAffine.shift(0, 0),
        devicePixelRatio: 1,
      )
      ..setHost(origin: GlassOrigin.shared)
      ..setLabels(null, null)
      ..setTexture(image, size: const ui.Size(32, 32));

    final blur = BlurUniforms(GlassProgram.instance.createBlurShader())
      ..setBlur(
        box: const ui.Size(32, 32),
        fromTop: true,
        extent: 16,
        sigma: 4,
        hold: 0,
        falloff: 2,
      )
      ..setPass(across: true)
      ..setPlace(const GlassAffine.shift(0, 0))
      ..setHost(origin: GlassOrigin.shared)
      ..setTexture(image);

    const area = ui.Rect.fromLTWH(0, 0, 32, 32);
    final tube = TubeUniforms(GlassProgram.instance.createTubeShader())
      ..setLook(
        tint: const ui.Color(0x80FFFFFF),
        shadow: 0.26,
        bend: 8,
        devicePixelRatio: 1,
      )
      // One curve from side to side.
      ..setTile(
        area,
        Float32List.fromList([6, 16, 16, 8, 26, 16, 5, 5, 6, -10]),
        1,
      )
      ..setPlace(
        toShape: const GlassAffine.shift(0, 0),
        fromShape: const GlassAffine.shift(0, 0),
      )
      ..setHost(origin: GlassOrigin.shared)
      ..setTexture(image, size: const ui.Size(32, 32));

    final painted = ui.PictureRecorder();
    ui.Canvas(painted)
      ..drawRect(area, ui.Paint()..shader = uniforms.shader)
      ..drawRect(area, ui.Paint()..shader = lens.shader)
      ..drawRect(area, ui.Paint()..shader = blur.shader)
      ..drawRect(area, ui.Paint()..shader = tube.shader);
    final paintedPicture = painted.endRecording();

    final builder = ui.SceneBuilder()
      ..addPicture(ui.Offset.zero, underPicture)
      ..addPicture(ui.Offset.zero, paintedPicture);
    if (ui.ImageFilter.isShaderFilterSupported) {
      builder
        ..pushClipRect(area)
        ..pushBackdropFilter(
          ui.ImageFilter.compose(
            outer: shaderFilter(uniforms.shader),
            inner: ui.ImageFilter.blur(
              sigmaX: 2,
              sigmaY: 2,
              tileMode: ui.TileMode.clamp,
            ),
          ),
        )
        ..pop()
        ..pushBackdropFilter(shaderFilter(lens.shader))
        ..pop()
        ..pushBackdropFilter(shaderFilter(blur.shader))
        ..pop()
        ..pushBackdropFilter(shaderFilter(tube.shader))
        ..pop()
        ..pop();
    }
    final scene = builder.build();
    final result = scene.toImageSync(side, side);
    // Reading it back is what makes sure it was really drawn.
    await result.toByteData();

    result.dispose();
    scene.dispose();
    paintedPicture.dispose();
    underPicture.dispose();
    image.dispose();
    uniforms.dispose();
    lens.dispose();
    blur.dispose();
    tube.dispose();
  }
}
