import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';
import 'package:material_liquid_glass/src/engine/edge_blur.dart';
import 'package:material_liquid_glass/src/engine/filter_engine.dart';
import 'package:material_liquid_glass/src/engine/glass_backdrop_source.dart';
import 'package:material_liquid_glass/src/engine/glass_engine.dart';
import 'package:material_liquid_glass/src/engine/tube_surface.dart';
import 'package:material_liquid_glass/src/model/glass_affine.dart';
import 'package:material_liquid_glass/src/model/glass_lens.dart';
import 'package:material_liquid_glass/src/model/glass_shape.dart';
import 'package:material_liquid_glass/src/text/tube_pieces.dart';

const int _side = 200;
const Size _view = Size(200, 200);

typedef _Paint = void Function(
  PaintingContext context,
  Offset offset,
  ValueGetter<GlassAffine> toView,
);

/// Paints a background and then a filter over it.
class _Board extends LeafRenderObjectWidget {
  const _Board(this.background, this.glass, {super.key});

  final void Function(Canvas canvas) background;
  final _Paint glass;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderBoard(this);
}

class _RenderBoard extends RenderBox {
  _RenderBoard(this.widget);

  final _Board widget;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void performLayout() => size = constraints.biggest;

  @override
  void paint(PaintingContext context, Offset offset) {
    widget.background(context.canvas);
    widget.glass(context, offset, () => GlassAffine.of(getTransformTo(null)));
  }
}

/// Slanted stripes of whole pixels, as an edge that is soft already would hide the
/// steps.
void _slanted(Canvas canvas) {
  _plain(const Color(0xFF000000))(canvas);
  for (var y = 0; y < _side; y++) {
    for (var x = y ~/ 5 - 80; x < _side; x += 40) {
      canvas.drawRect(Rect.fromLTWH(x + 0.0, y + 0.0, 20, 1), _white);
    }
  }
}

final Paint _white = Paint()
  ..isAntiAlias = false
  ..color = const Color(0xFFFFFFFF);

/// Every other row is white.
void _rows(Canvas canvas) {
  _plain(const Color(0xFF000000))(canvas);
  for (var y = 0.0; y < _side; y += 2) {
    canvas.drawRect(Rect.fromLTWH(0, y, 200, 1), _white);
  }
}

void Function(Canvas) _plain(Color color) =>
    (canvas) => canvas.drawRect(
      Offset.zero & _view,
      Paint()
        ..isAntiAlias = false
        ..color = color,
    );

// A filter reads the nearest pixel unless it is told not to, and how to tell it
// changed in Flutter 3.50. What is bent then gets steps.
//
// Only Impeller runs a shader as a filter, so this takes `--enable-impeller`.
void main() {
  final skip = !ui.ImageFilter.isShaderFilterSupported;

  Future<Uint8List> draw(
    WidgetTester tester,
    void Function(Canvas) background,
    _Paint glass,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = _view;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: _Board(key: UniqueKey(), background, glass),
      ),
    );
    final box =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    return (await tester.runAsync(() async {
      final image = await box.toImage();
      final bytes = (await image.toByteData())!;
      image.dispose();
      return bytes.buffer.asUint8List();
    }))!;
  }

  /// How much of the white each pixel of [area] has read, from 0 to 1. What the
  /// glass does to the colors is taken out again.
  Future<List<double>> read(
    WidgetTester tester,
    Rect area,
    _Paint glass,
  ) async {
    final dark = await draw(tester, _plain(const Color(0xFF000000)), glass);
    final light = await draw(tester, _plain(const Color(0xFFFFFFFF)), glass);
    final seen = await draw(tester, _slanted, glass);
    return [
      for (var y = area.top.toInt(); y < area.bottom; y++)
        for (var x = area.left.toInt(); x < area.right; x++)
          if ((y * _side + x) * 4 + 1 case final at
              when light[at] - dark[at] > 100)
            (seen[at] - dark[at]) / (light[at] - dark[at]),
    ];
  }

  /// The share of pixels that lie between black and white.
  double between(List<double> reads) =>
      reads.where((read) => read > 0.15 && read < 0.85).length / reads.length;

  Future<ui.FragmentProgram> load(WidgetTester tester, String name) async =>
      (await tester.runAsync(
        () => ui.FragmentProgram.fromAsset('shaders/$name.frag'),
      ))!;

  const shape = GlassShapeData(
    center: Offset(100, 100),
    halfSize: Size(70, 70),
    radii: GlassCornerRadii(
      topLeft: 20,
      topRight: 20,
      bottomRight: 20,
      bottomLeft: 20,
    ),
    tint: Color(0x00000000),
    mergeRadius: 0,
  );

  _Paint surface(GlassSurface surface, {GlassLensOptics? lens}) =>
      (context, offset, toView) => surface.paint(
        context,
        offset,
        GlassPaintRequest(
          shapes: const [shape],
          bounds: const Rect.fromLTWH(20, 20, 160, 160),
          // One channel would do, but the colors must not run into each other.
          appearance: const GlassAppearance(
            bevelWidth: 40,
            aberration: 0,
            rimStrength: 0,
          ),
          blur: GlassBlur.none,
          devicePixelRatio: 1,
          toView: toView,
          viewSize: _view,
          source: GlassBackdropSource(),
          lens: lens,
        ),
      );

  testWidgets('glass is smooth where it bends', skip: skip, (tester) async {
    final program = await load(tester, 'glass');
    final glass = FilterSurface(program.fragmentShader());
    addTearDown(glass.dispose);
    final reads = await read(
      tester,
      const Rect.fromLTRB(34, 60, 60, 140),
      surface(glass),
    );
    // Nearest pixels alone give none at all.
    expect(between(reads), greaterThan(0.01));
  });

  testWidgets('a lens is smooth where it magnifies', skip: skip, (
    tester,
  ) async {
    final program = await load(tester, 'lens');
    final lens = FilterSurface.lens(program.fragmentShader());
    addTearDown(lens.dispose);
    final reads = await read(
      tester,
      const Rect.fromLTRB(34, 60, 60, 140),
      surface(
        lens,
        lens: const GlassLensOptics(
          appearance: GlassLensAppearance(dispersion: 0),
          lift: 1,
          expansion: 1,
          magnification: 1.2,
        ),
      ),
    );
    expect(between(reads), greaterThan(0.01));
  });

  testWidgets('glass text is smooth where it bends', skip: skip, (
    tester,
  ) async {
    final program = await load(tester, 'tube');
    final tube = FilterTubeSurface(program.fragmentShader);
    addTearDown(tube.dispose);
    final pieces = TubePieces()
      ..radius = 20
      ..add(40, 100, 100, 100, 160, 100, 20, 20, 1, 1);
    final reads = await read(
      tester,
      const Rect.fromLTRB(50, 82, 150, 118),
      (context, offset, toView) => tube.paint(
        context,
        offset,
        TubeRequest(
          pieces: pieces,
          bounds: tubePaintBounds(pieces),
          radius: pieces.radius,
          tint: const Color(0x00000000),
          devicePixelRatio: 1,
          toView: toView,
          viewSize: _view,
          source: GlassBackdropSource(),
        ),
      ),
    );
    expect(between(reads), greaterThan(0.01));
  });

  testWidgets('a progressive blur leaves no stripes', skip: skip, (
    tester,
  ) async {
    final program = await load(tester, 'progressive_blur');
    final blur = EdgeBlur(program.fragmentShader);
    addTearDown(blur.dispose);
    final seen = await draw(
      tester,
      _rows,
      (context, offset, toView) => blur.paintFilters(
        context,
        offset,
        (
          size: _view,
          fromTop: true,
          extent: 180,
          sigma: 8,
          hold: 0.6,
          falloff: 2,
          devicePixelRatio: 1,
        ),
        viewSize: _view,
        origin: GlassOrigin.auto,
        toView: toView,
      ),
    );
    final rows = [for (var y = 20; y < 100; y++) seen[(y * _side + 100) * 4]]
      ..sort();
    // Nearest pixels are off by 7.
    expect(rows.last - rows.first, lessThan(3));
    expect(rows.first, closeTo(128, 3));
  });
}
