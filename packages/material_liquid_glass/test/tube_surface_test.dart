import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';
import 'package:material_liquid_glass/src/engine/filter_engine.dart';
import 'package:material_liquid_glass/src/engine/glass_backdrop_source.dart';
import 'package:material_liquid_glass/src/engine/tube_surface.dart';
import 'package:material_liquid_glass/src/model/glass_affine.dart';
import 'package:material_liquid_glass/src/shader/tube_uniforms.dart';
import 'package:material_liquid_glass/src/text/tube_pieces.dart';
import 'package:material_liquid_glass/src/widgets/glass_scope.dart';

/// Waves one above the other, close enough to melt here and there.
TubePieces _waves(
  int count, {
  double radius = 4,
  double reach = 9,
  Offset at = const Offset(30, 30),
  int perRow = 12,
}) {
  final pieces = TubePieces()..radius = radius;
  for (var i = 0; i < count; i++) {
    final row = i ~/ perRow;
    final k = i % perRow;
    final x = at.dx + k * 14;
    final y = at.dy + row * 15 + 4 * math.sin(k * 1.3 + row);
    final next = at.dy + row * 15 + 4 * math.sin((k + 1) * 1.3 + row);
    pieces.add(
      x,
      y,
      x + 7,
      (y + next) / 2 + (k.isEven ? 5 : -5),
      x + 14,
      next,
      radius,
      radius * (k % 5 == 4 ? 1.2 : 1),
      reach,
      k % 6 == 0 ? 1 : 0,
    );
  }
  return pieces;
}

void _checkTiles(
  List<TubeTile> tiles,
  TubePieces pieces,
  double ratio, {
  bool capped = false,
}) {
  for (final tile in tiles) {
    expect(tile.count, inInclusiveRange(1, kMaxTubePieces));
    expect(tile.pieces.length, tile.count * TubePieces.stride);
    for (final side in [
      tile.rect.left,
      tile.rect.top,
      tile.rect.right,
      tile.rect.bottom,
    ]) {
      expect(side, side.roundToDouble());
    }
    expect(tile.rect.isEmpty, isFalse);
    // The first one always starts a run.
    expect(tile.pieces[9], isNegative);
  }
  for (var a = 0; a < tiles.length; a++) {
    for (var b = a + 1; b < tiles.length; b++) {
      expect(tiles[a].rect.overlaps(tiles[b].rect), isFalse);
    }
  }
  // Each place in the glass and in its shadow is in a tile that has the piece.
  for (var i = 0; i < pieces.count; i++) {
    final at = i * TubePieces.stride;
    final d = pieces.data;
    for (var k = 0; k <= 8; k++) {
      final t = k / 8;
      final center = Offset(
        (1 - t) * (1 - t) * d[at] +
            2 * t * (1 - t) * d[at + 2] +
            t * t * d[at + 4],
        (1 - t) * (1 - t) * d[at + 1] +
            2 * t * (1 - t) * d[at + 3] +
            t * t * d[at + 5],
      );
      final radius = d[at + 6] + (d[at + 7] - d[at + 6]) * t;
      for (var turn = 0; turn < 8; turn++) {
        final way = Offset.fromDirection(turn * math.pi / 4);
        for (final point in [
          center + way * radius,
          center + const Offset(1.05, 3.5) + way * (radius + 4.5),
        ]) {
          final held = tiles.where((t) => t.rect.contains(point * ratio));
          expect(held, hasLength(1), reason: 'piece $i at $point');
          if (capped) continue;
          final own = held.single.pieces;
          final x = Float32List.fromList([d[at] * ratio]).single;
          final y = Float32List.fromList([d[at + 1] * ratio]).single;
          expect(
            [
              for (var j = 0; j < own.length; j += TubePieces.stride)
                own[j] == x && own[j + 1] == y,
            ],
            contains(true),
            reason: 'piece $i at $point',
          );
        }
      }
    }
  }
}

/// Stripes in two directions, so that a seam would show.
void _paintBackground(Canvas canvas, Size size) {
  canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF3060A0));
  for (var x = 0.0; x < size.width; x += 24) {
    canvas.drawRect(
      Rect.fromLTWH(x, 0, 12, size.height),
      Paint()..color = const Color(0xFFE0B070),
    );
  }
  for (var y = 0.0; y < size.height; y += 30) {
    canvas.drawRect(
      Rect.fromLTWH(0, y, size.width, 8),
      Paint()..color = const Color(0xFF208050),
    );
  }
}

class _Background extends CustomPainter {
  const _Background();

  @override
  void paint(Canvas canvas, Size size) => _paintBackground(canvas, size);

  @override
  bool shouldRepaint(_Background oldDelegate) => false;
}

/// Paints one request with one surface, as the component does.
class _Tube extends LeafRenderObjectWidget {
  const _Tube(this.surface, this.pieces, this.source, {this.id});

  final TubeSurface surface;
  final TubePieces pieces;
  final GlassScopeData source;
  final int? id;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTube()..widget = this;

  @override
  void updateRenderObject(BuildContext context, _RenderTube renderObject) =>
      renderObject
        ..widget = this
        ..markNeedsPaint();
}

class _RenderTube extends RenderBox {
  late _Tube widget;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void performLayout() => size = constraints.biggest;

  @override
  void paint(PaintingContext context, Offset offset) => widget.surface.paint(
    context,
    offset,
    TubeRequest(
      pieces: widget.pieces,
      bounds: tubePaintBounds(widget.pieces),
      radius: widget.pieces.radius,
      tint: const Color(0x00000000),
      devicePixelRatio: 2,
      toView: () => GlassAffine.of(getTransformTo(null)),
      viewSize: const Size(400, 300),
      source: widget.source.source,
      backdropId: widget.id,
    ),
  );
}

void main() {
  late ui.FragmentProgram program;

  // The key without the package, as these are the package's own assets here.
  setUpAll(() async {
    program = await ui.FragmentProgram.fromAsset('shaders/tube.frag');
  });

  List<TubeTile> tilesOf(
    TubePieces pieces, {
    double ratio = 2,
    int enough = kMaxTubePieces,
  }) => tubeTiles(
    pieces,
    bounds: tubePaintBounds(pieces),
    devicePixelRatio: ratio,
    enough: enough,
  );

  group('tiles', () {
    test('few pieces are drawn in one go', () {
      final pieces = _waves(30);
      final tiles = tilesOf(pieces);
      expect(tiles, hasLength(1));
      expect(tiles.single.count, 30);
      _checkTiles(tiles, pieces, 2);
    });

    test('many are cut up, without gaps and without overlap', () {
      for (final ratio in [1.0, 1.5, 2.0, 2.625, 3.0]) {
        for (final enough in [20, kMaxTubePieces]) {
          final pieces = _waves(150, at: const Offset(10.3, 20.7));
          final tiles = tilesOf(pieces, ratio: ratio, enough: enough);
          expect(tiles.length, greaterThan(3));
          _checkTiles(tiles, pieces, ratio);
        }
      }
    });

    test('the same pieces give the same tiles', () {
      expect(
        tilesOf(_waves(150), enough: 20),
        tilesOf(_waves(150), enough: 20),
      );
    });

    test('too many in one place keep the closest', () {
      final pieces = TubePieces()..radius = 3;
      for (var i = 0; i < 300; i++) {
        final x = 50 + (i % 20) * 0.05;
        final y = 50 + (i ~/ 20) * 0.05;
        pieces.add(x, y, x, y, x, y, 3, 3, 12, 1);
      }
      final tiles = tilesOf(pieces, enough: 20);
      expect(tiles.length, lessThan(40));
      _checkTiles(tiles, pieces, 2, capped: true);
    });

    test('empty space gets none', () {
      final pieces = TubePieces()
        ..radius = 3
        ..add(10, 10, 15, 10, 20, 10, 3, 3, 4, 1)
        ..add(900, 400, 905, 400, 910, 400, 3, 3, 4, 1);
      final tiles = tubeTiles(
        pieces,
        bounds: tubePaintBounds(pieces),
        devicePixelRatio: 1,
        enough: 1,
      );
      expect(tiles, hasLength(2));
      expect(tiles.first.rect.width, lessThan(60));
      _checkTiles(tiles, pieces, 1);
      expect(tilesOf(TubePieces()), isEmpty);
    });

    test('a piece starts a run if the one before it is elsewhere', () {
      final pieces = TubePieces()..radius = 2;
      // There and back, far apart, in one run.
      for (var i = 0; i < 20; i++) {
        pieces.add(i * 10, 10, i * 10 + 5, 10, i * 10 + 10, 10, 2, 2, 3, 0);
      }
      for (var i = 20; i > 0; i--) {
        pieces.add(i * 10, 30, i * 10 - 5, 30, i * 10 - 10, 30, 2, 2, 3, 0);
      }
      final tiles = tubeTiles(
        pieces,
        bounds: tubePaintBounds(pieces),
        devicePixelRatio: 1,
        enough: 12,
      );
      expect(tiles.length, greaterThan(1));
      _checkTiles(tiles, pieces, 1);
      final middle = tiles.firstWhere(
        (tile) => tile.rect.contains(const Offset(60, 10)),
      );
      for (var k = 1; k < middle.count; k++) {
        final at = k * TubePieces.stride;
        final goesOn =
            middle.pieces[at] == middle.pieces[at - TubePieces.stride + 4] &&
            middle.pieces[at + 1] == middle.pieces[at - TubePieces.stride + 5];
        expect(middle.pieces[at + 9] < 0, !goesOn);
      }
    });
  });

  Future<ByteData> render(
    List<TubeTile> tiles, {
    GlassAffine place = const GlassAffine.shift(0, 0),
    Color tint = const Color(0x00000000),
    double shadow = kTubeShadow,
    bool over = true,
  }) async {
    const size = Size(440, 260);
    final width = size.width.toInt();
    final height = size.height.toInt();
    final under = ui.PictureRecorder();
    _paintBackground(Canvas(under), size);
    final background = under.endRecording().toImageSync(width, height);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    if (over) canvas.drawImage(background, Offset.zero, Paint());
    canvas.transform(place.matrix.storage);
    final pool = <TubeUniforms>[];
    for (final tile in tiles) {
      final uniforms = TubeUniforms(program.fragmentShader())
        ..setLook(tint: tint, shadow: shadow, bend: 12.8, devicePixelRatio: 2)
        ..setTile(tile.rect, tile.pieces, tile.count)
        ..setPlace(
          toShape: const GlassAffine.shift(0, 0),
          fromShape: place,
          pixel: 1 / place.scale,
        )
        ..setHost(origin: GlassOrigin.shared)
        ..setTexture(background, size: size);
      pool.add(uniforms);
      canvas
        ..save()
        ..clipRect(tile.area, doAntiAlias: false)
        ..drawRect(
          Offset.zero & size,
          Paint()
            ..isAntiAlias = false
            ..shader = uniforms.shader,
        )
        ..restore();
    }
    final image = await recorder.endRecording().toImage(width, height);
    final bytes = (await image.toByteData())!;
    for (final uniforms in pool) {
      uniforms.dispose();
    }
    return bytes;
  }

  int difference(ByteData a, ByteData b) {
    var most = 0;
    for (var i = 0; i < a.lengthInBytes; i++) {
      most = math.max(most, (a.getUint8(i) - b.getUint8(i)).abs());
    }
    return most;
  }

  group('the shader', () {
    test('draws tiles just like one', () async {
      final pieces = _waves(36, perRow: 9, at: const Offset(20, 20));
      final whole = tilesOf(pieces);
      final parts = tilesOf(pieces, enough: 6);
      expect(whole, hasLength(1));
      expect(parts.length, greaterThan(4));
      for (final place in const [
        GlassAffine.shift(0, 0),
        // Centers of pixels right on the sides of tiles.
        GlassAffine.shift(10.5, 4.5),
        GlassAffine.shift(10.37, 4.61),
        GlassAffine(1.13, 0, 0, 1.13, 3.2, 1.7),
        GlassAffine(0.96, 0.17, -0.17, 0.96, 20.4, 3.3),
        GlassAffine(0, 0.7, -0.7, 0, 200, 3.3),
      ]) {
        final one = await render(whole, place: place);
        final many = await render(parts, place: place);
        expect(difference(one, many), lessThanOrEqualTo(3));
        expect(difference(one, await render(const [])), greaterThan(60));
      }
    });

    test('leaves what is outside the glass clear', () async {
      final tiles = tilesOf(_waves(12));
      final plain = await render(tiles, over: false, shadow: 0);
      final shaded = await render(tiles, over: false);
      int alpha(ByteData bytes, int x, int y) =>
          bytes.getUint8((y * 440 + x) * 4 + 3);
      // In the tile, but far from the tube, in it, and just below it.
      final corner = tiles.single.rect.topLeft;
      expect(alpha(shaded, corner.dx.toInt() + 1, corner.dy.toInt() + 1), 0);
      var most = 0;
      var faint = 0;
      for (var i = 3; i < plain.lengthInBytes; i += 4) {
        most = math.max(most, plain.getUint8(i));
        final more = shaded.getUint8(i);
        expect(more, greaterThanOrEqualTo(plain.getUint8(i)));
        if (plain.getUint8(i) == 0 && more > 0) {
          faint++;
          expect(more, lessThanOrEqualTo((kTubeShadow * 255).ceil()));
          // A shadow is black, its color multiplied by its alpha.
          expect(shaded.getUint8(i - 1), 0);
        }
      }
      expect(most, 255);
      expect(faint, greaterThan(500));
    });

    test('takes on a tint', () async {
      final pieces = TubePieces()
        ..radius = 10
        ..add(20, 40, 60, 40, 100, 40, 10, 10, 12, 1);
      final bytes = await render(
        tilesOf(pieces),
        tint: const Color(0xFFFF0000),
        over: false,
      );
      // Halfway down, where the glass is flat.
      const at = (80 * 440 + 120) * 4;
      expect(bytes.getUint8(at), greaterThan(200));
      expect(bytes.getUint8(at + 1), lessThan(60));
      expect(bytes.getUint8(at + 3), 255);
    });
  });

  group('a surface', () {
    Widget app(TubeSurface surface, TubePieces pieces, {int? id}) =>
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(400, 300),
              devicePixelRatio: 2,
            ),
            child: GlassScope(
              // No shader of its own.
              config: const GlassConfig(engine: GlassEngineKind.tint),
              backdrop: const CustomPaint(painter: _Background()),
              child: Builder(
                builder: (context) =>
                    _Tube(surface, pieces, GlassScopeData.of(context), id: id),
              ),
            ),
          ),
        );

    void useSmallView(WidgetTester tester) {
      tester.view
        ..devicePixelRatio = 2
        ..physicalSize = const Size(800, 600);
      addTearDown(tester.view.reset);
    }

    testWidgets('of filters has one for each tile, side by side', (
      tester,
    ) async {
      useSmallView(tester);
      final pieces = _waves(150);
      // Skia can't make a filter of a shader, so nothing is put in a scene here.
      final surface = FilterTubeSurface(program.fragmentShader);
      addTearDown(surface.dispose);
      final layer = ContainerLayer();
      final context = PaintingContext(
        layer,
        const Rect.fromLTWH(0, 0, 400, 300),
      );
      surface.paint(
        context,
        Offset.zero,
        TubeRequest(
          pieces: pieces,
          bounds: tubePaintBounds(pieces),
          radius: 4,
          tint: const Color(0x00000000),
          devicePixelRatio: 2,
          toView: () => const GlassAffine.shift(0, 0),
          viewSize: const Size(400, 300),
          source: GlassBackdropSource(),
        ),
      );
      final filters = <Layer>[];
      void look(Layer? at) {
        for (; at != null; at = at.nextSibling) {
          if (at is LiveFilterLayer) filters.add(at);
          if (at is ContainerLayer) look(at.firstChild);
        }
      }

      look(layer.firstChild);
      expect(filters, hasLength(tilesOf(pieces).length));
      layer.dispose();
    });

    testWidgets('of copies draws, and keeps its picture', (tester) async {
      useSmallView(tester);
      var made = 0;
      final surface = CaptureTubeSurface(() {
        made++;
        return program.fragmentShader();
      });
      final pieces = _waves(150);
      await tester.pumpWidget(app(surface, pieces));
      final first = made;
      expect(first, tilesOf(pieces, enough: 20).length);
      // The next frame uses the same shaders.
      pieces.data[0] += 1;
      await tester.pumpWidget(app(surface, pieces, id: 1));
      expect(made, first);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      surface.dispose();
    });

    testWidgets('without the shader draws strands', (tester) async {
      useSmallView(tester);
      for (final frosted in [false, true]) {
        final surface = PlainTubeSurface(frosted: frosted);
        await tester.pumpWidget(app(surface, _waves(60)));
        expect(tester.takeException(), isNull);
        expect(
          tester.layers.whereType<BackdropFilterLayer>(),
          hasLength(frosted ? 1 : 0),
        );
        await tester.pumpWidget(const SizedBox());
        surface.dispose();
      }
    });

    test('has an outline without holes', () {
      final outline = tubeOutline(
        TubePieces()
          ..add(10, 10, 60, 10, 60, 60, 5, 5, 4, 1)
          ..add(60, 60, 60, 110, 10, 110, 5, 9, 4, 0),
      );
      for (final point in const [
        Offset(10, 10),
        Offset(47.5, 22.5),
        Offset(60, 60),
        Offset(63, 62),
        Offset(5, 115),
      ]) {
        expect(outline.contains(point), isTrue, reason: '$point');
      }
      expect(outline.contains(const Offset(30, 60)), isFalse);
    });
  });
}
