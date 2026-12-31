import 'dart:ui' show PictureRecorder;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';
import 'package:material_liquid_glass/src/engine/capture_engine.dart';
import 'package:material_liquid_glass/src/model/glass_lens.dart';
import 'package:material_liquid_glass/src/model/glass_shape.dart';
import 'package:material_liquid_glass/src/model/glass_affine.dart';
import 'package:material_liquid_glass/src/shader/glass_uniforms.dart';
import 'package:material_liquid_glass/src/shader/lens_uniforms.dart';

const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);

/// These live in the app because the shader's asset key starts with
/// `packages/`, which only exists when another project uses the package.
void main() {
  setUp(() => GlassProgram.instance.load());

  test('the shader has every uniform, at the size the code expects', () {
    expect(
      GlassProgram.instance.state,
      GlassProgramState.ready,
      reason: '${GlassProgram.instance.error}',
    );
    // Slots are looked up by name and size, so a mismatch throws here.
    final uniforms = GlassUniforms(GlassProgram.instance.createShader())
      ..setAppearance(const GlassAppearance(), 3)
      ..setHost(origin: GlassOrigin.auto, blurSigma: 1)
      ..setShapes(
        List.filled(
          kMaxGlassShapes,
          GlassShapeData.place(
            const Rect.fromLTWH(0, 0, 10, 10),
            const GlassShapeSpec(corners: GlassCorners.all(2)),
            TextDirection.ltr,
          ),
        ),
        3,
      )
      ..setPlace(
        toShape: const GlassAffine.shift(0, 0),
        fromShape: const GlassAffine.shift(0, 0),
      );
    final shader = uniforms.shader;
    expect(shader.getUniformVec2Array('centers').length, kMaxGlassShapes);
    expect(shader.getUniformVec4Array('tints').length, kMaxGlassShapes);
    expect(shader.getUniformFloatArray('mergeRadii').length, kMaxGlassShapes);
    expect(
      shader.getUniformFloat('u_size').shaderIndex,
      0,
      reason: 'the engine writes the texture size to the first two floats',
    );
    uniforms.dispose();

    final lens = LensUniforms(GlassProgram.instance.createLensShader())
      ..smoothFilterInput()
      ..setLabels(null, null)
      ..setHost(origin: GlassOrigin.auto)
      ..setPlace(
        toShape: const GlassAffine.shift(0, 0),
        fromShape: const GlassAffine.shift(0, 0),
        devicePixelRatio: 3,
      )
      ..setLens(
        const GlassLensOptics(
          appearance: GlassLensAppearance(),
          lift: 1,
          expansion: 1,
          magnification: 1.16,
        ),
        GlassShapeData.place(
          const Rect.fromLTWH(0, 0, 10, 10),
          const GlassShapeSpec(corners: GlassCorners.all(2)),
          TextDirection.ltr,
        ),
      );
    expect(lens.shader.getUniformFloat('u_size').shaderIndex, 0);
    lens.dispose();
  });

  // Stripes 8 wide or high. Blurred, they turn grey.
  for (final stripes in Axis.values) {
    testWidgets('a progressive blur is strong at the edge and gone further in, '
        'across stripes that go ${stripes.name}', (tester) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            key: key,
            child: GlassScope(
              config: const GlassConfig(engine: GlassEngineKind.capture),
              backdrop: ProgressiveBlur(
                top: 200,
                sigma: 20,
                child: Flex(
                  direction: flipAxis(stripes),
                  children: [
                    for (var i = 0; i < 75; i++)
                      Expanded(
                        child: ColoredBox(
                          color: i.isEven
                              ? const Color(0xFFFFFFFF)
                              : const Color(0xFF000000),
                          child: const SizedBox.expand(),
                        ),
                      ),
                  ],
                ),
              ),
              child: const SizedBox(),
            ),
          ),
        ),
      );
      await tester.pump();
      final data = (await tester.runAsync(() async {
        final image =
            await (key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage();
        return image.toByteData();
      }))!;
      // How far apart the lightest and the darkest are, in a square.
      int contrast(int top) {
        final reds = [
          for (var y = top; y < top + 32; y++)
            for (var x = 400; x < 432; x++) data.getUint8(4 * (y * 800 + x)),
        ]..sort();
        return reds.last - reds.first;
      }

      // Not quite 0: the edge mirrors the first stripe, which makes it wider.
      expect(contrast(0), lessThan(40));
      expect(contrast(200), 255);
      expect(contrast(500), 255);
    });
  }

  testWidgets('hold keeps the blur whole, and falloff shapes its end', (
    tester,
  ) async {
    // How far apart the lightest and the darkest are, 130 down.
    Future<int> contrast({double hold = 0, double falloff = 2}) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            key: key,
            child: GlassScope(
              config: const GlassConfig(engine: GlassEngineKind.capture),
              backdrop: ProgressiveBlur(
                top: 200,
                sigma: 20,
                hold: hold,
                falloff: falloff,
                child: Row(
                  children: [
                    for (var i = 0; i < 100; i++)
                      Expanded(
                        child: ColoredBox(
                          color: i.isEven
                              ? const Color(0xFFFFFFFF)
                              : const Color(0xFF000000),
                          child: const SizedBox.expand(),
                        ),
                      ),
                  ],
                ),
              ),
              child: const SizedBox(),
            ),
          ),
        ),
      );
      await tester.pump();
      final data = (await tester.runAsync(() async {
        final image =
            await (key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage();
        return image.toByteData();
      }))!;
      final reds = [
        for (var x = 400; x < 432; x++) data.getUint8(4 * (130 * 800 + x)),
      ]..sort();
      return reds.last - reds.first;
    }

    final usual = await contrast();
    expect(usual, greaterThan(40));
    expect(await contrast(hold: 0.7), lessThan(10));
    expect(await contrast(hold: 1), lessThan(10));
    expect(await contrast(falloff: 1), lessThan(usual));
    expect(await contrast(falloff: 5), greaterThan(usual));
  });

  // A bar from 28 to 84 down, and a lens from 20 to 92. On the bar lies a green
  // label, from 72 to 82.
  testWidgets('the lens bends the bar and what is on it apart', (tester) async {
    const side = 200;
    const lens = Rect.fromLTWH(30, 20, 140, 72);
    Future<Color Function(double x, double y)> look(double lift) async {
      final data = (await tester.runAsync(() async {
        final under = PictureRecorder();
        Canvas(under)
          ..drawPaint(Paint()..color = _red)
          ..drawRect(
            const Rect.fromLTWH(0, 28, 200, 56),
            Paint()..color = _blue,
          );
        final above = PictureRecorder();
        Canvas(above).drawRect(
          const Rect.fromLTWH(0, 72, 200, 10),
          Paint()..color = const Color(0xFF00FF00),
        );
        final uniforms = LensUniforms(GlassProgram.instance.createLensShader())
          ..setLens(
            GlassLensOptics(
              appearance: const GlassLensAppearance(dispersion: 0),
              lift: lift,
              expansion: lift,
              magnification: 1,
            ),
            GlassShapeData.place(
              lens,
              const GlassShapeSpec(corners: GlassCorners.all(36)),
              TextDirection.ltr,
            ),
          )
          ..setPlace(
            toShape: const GlassAffine.shift(0, 0),
            fromShape: const GlassAffine.shift(0, 0),
            devicePixelRatio: 1,
          )
          ..setHost(origin: GlassOrigin.shared)
          ..setLabels(
            above.endRecording().toImageSync(side, side),
            const GlassAffine(1 / side, 0, 0, 1 / side, 0, 0),
          )
          ..setTexture(
            under.endRecording().toImageSync(side, side),
            size: const Size(200, 200),
          );
        final painted = PictureRecorder();
        Canvas(painted).drawPaint(Paint()..shader = uniforms.shader);
        final image = painted.endRecording().toImageSync(side, side);
        final data = await image.toByteData();
        uniforms.dispose();
        return data;
      }))!;
      return (x, y) {
        final at = (y.toInt() * side + x.toInt()) * 4;
        return Color.fromARGB(
          data.getUint8(at + 3),
          data.getUint8(at),
          data.getUint8(at + 1),
          data.getUint8(at + 2),
        );
      };
    }

    bool isMostly(Color color, Color other) =>
        (color.r - other.r).abs() < 0.35 &&
        (color.g - other.g).abs() < 0.35 &&
        (color.b - other.b).abs() < 0.35;

    final risen = await look(1);
    // Clear in the middle, and nothing at all outside.
    expect(risen(100, 50), _blue);
    expect(risen(100, 76), const Color(0xFF00FF00));
    expect(risen(100, 180).a, 0);
    // A shadow beside it.
    expect(risen(174, 56).a, greaterThan(0.05));
    // The edge of the bar has moved in, by a pixel or more.
    expect(isMostly(risen(100, 29), _red), isTrue, reason: '${risen(100, 29)}');
    // The label curls inward: it shows a second time, below its own end.
    const green = Color(0xFF00FF00);
    final column = [for (var y = 72; y < 92; y++) risen(100, y.toDouble())];
    final ends = column.indexWhere((color) => !isMostly(color, green));
    expect(ends, inInclusiveRange(8, 13), reason: '$column');
    expect(
      column.skip(ends).any((color) => isMostly(color, green)),
      isTrue,
      reason: '$column',
    );
    // On the mark there is no lens yet.
    final rest = await look(0);
    expect(rest(100, 50).a, 0);
  });

  // As a filter, the texture covers the view. A blur before the shader makes
  // it a few pixels larger on the right and bottom.
  for (final extra in [0, 6]) {
    testWidgets('auto finds the view in a texture $extra pixels larger', (
      tester,
    ) async {
      const view = 200;
      const box = Rect.fromLTWH(10, 20, 60, 40);
      final data = (await tester.runAsync(() async {
        final under = PictureRecorder();
        Canvas(under).drawPaint(Paint()..color = _red);
        final backdrop = under.endRecording().toImageSync(
          view + extra,
          view + extra,
        );
        final uniforms = GlassUniforms(GlassProgram.instance.createShader())
          ..setAppearance(const GlassAppearance(strength: 0, aberration: 0), 1)
          ..setShapes([
            GlassShapeData.place(
              box,
              const GlassShapeSpec(corners: GlassCorners.all(4), tint: _blue),
              TextDirection.ltr,
            ),
          ], 1)
          ..setPlace(
            toShape: const GlassAffine.shift(0, 0),
            fromShape: const GlassAffine.shift(0, 0),
          )
          ..setHost(
            origin: GlassOrigin.auto,
            blurSigma: 0,
            view: Size.square(view.toDouble()),
            clip: box,
          )
          ..setTexture(backdrop);
        final painted = PictureRecorder();
        Canvas(painted).drawPaint(Paint()..shader = uniforms.shader);
        final image = painted.endRecording().toImageSync(view, view);
        return image.toByteData();
      }))!;
      int alphaAt(Offset at) =>
          data.getUint8((at.dy.toInt() * view + at.dx.toInt()) * 4 + 3);
      expect(alphaAt(box.center), 255);
      expect(alphaAt(box.topLeft + const Offset(8, 8)), 255);
      expect(alphaAt(box.bottomRight + const Offset(8, 8)), 0);
    });
  }

  // Phones and desktops add the backdrop again. Browsers copy it.
  for (final copyFromFrame in [false, true]) {
    testWidgets('the capture engine draws the backdrop, and through the glass, '
        'copying from the frame: $copyFromFrame', (tester) async {
      final before = CaptureSurface.copyFromFrame;
      CaptureSurface.copyFromFrame = copyFromFrame;
      addTearDown(() => CaptureSurface.copyFromFrame = before);
      final key = GlobalKey();
      Widget screen(Color backdrop) => Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: MediaQueryData.fromView(tester.view),
          child: RepaintBoundary(
            key: key,
            child: GlassScope(
              config: const GlassConfig(engine: GlassEngineKind.capture),
              backdrop: ColoredBox(color: backdrop),
              child: Center(
                child: GlassGroup(
                  child: GlassShape(
                    spec: () =>
                        const GlassShapeSpec(corners: GlassCorners.all(20)),
                    child: const SizedBox(width: 200, height: 100),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      // What is in the middle of the glass, and in the corner outside it.
      Future<(Color, Color)> middleAndCorner() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        return (await tester.runAsync(() async {
          final image = await boundary.toImage();
          final data = (await image.toByteData())!;
          Color colorAt(int x, int y) {
            final at = (y * image.width + x) * 4;
            return Color.fromARGB(
              data.getUint8(at + 3),
              data.getUint8(at),
              data.getUint8(at + 1),
              data.getUint8(at + 2),
            );
          }

          final colors = (
            colorAt(image.width ~/ 2, image.height ~/ 2),
            colorAt(5, 5),
          );
          image.dispose();
          return colors;
        }))!;
      }

      await tester.pumpWidget(screen(_red));
      expect(tester.takeException(), isNull);
      expect(await middleAndCorner(), (_red, _red));
      // The glass itself doesn't repaint, only the backdrop does.
      await tester.pumpWidget(screen(_blue));
      expect(await middleAndCorner(), (_blue, _blue));
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });
  }
}
