// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../model/glass_affine.dart';
import '../shader/glass_program.dart';
import '../shader/glass_uniforms.dart' show GlassOrigin;
import '../shader/shader_filter.dart';
import '../shader/tube_uniforms.dart';
import '../text/tube_geometry.dart' show curveSpan;
import '../text/tube_pieces.dart';
import 'capture_engine.dart';
import 'engine_policy.dart';
import 'filter_engine.dart';
import 'glass_backdrop_source.dart';
import 'glass_engine.dart';
import 'plain_engine.dart' show blurSigmaForFrost, paintTransparent;

/// How strong the shadow of a tube is unless something else is asked for.
const double kTubeShadow = 0.26;

/// The thickest glass that still bends light more, in radii of the tube at rest.
const double _bendLimit = 1.6;

// The shadow's shift and blur in logical pixels, as in tube.frag.
const Offset _shadowShift = Offset(1.05, 3.5);
const double _shadowBlur = 4.55;

/// The box around all that [pieces] can draw into, with the shadow.
Rect tubePaintBounds(TubePieces pieces) {
  if (pieces.count == 0) return Rect.zero;
  final glass = pieces.bounds().inflate(1);
  return glass.expandToInclude(glass.shift(_shadowShift).inflate(_shadowBlur));
}

/// One line of glass text to draw, in logical pixels.
///
/// The surface is done with [pieces] once it has painted, so they can be used
/// again for the next frame.
@immutable
class TubeRequest {
  const TubeRequest({
    required this.pieces,
    required this.bounds,
    required this.radius,
    required this.tint,
    this.shadow = kTubeShadow,
    this.blurSigma = 0,
    required this.devicePixelRatio,
    required this.toView,
    required this.viewSize,
    required this.source,
    this.origin = GlassOrigin.auto,
    this.backdropId,
  });

  final TubePieces pieces;

  /// Everything the pieces can draw into, as [tubePaintBounds] tells.
  final Rect bounds;

  /// The tube's radius at rest. It sets how far light bends.
  final double radius;

  /// How strongly the glass takes on the color is in its alpha.
  final Color tint;

  /// How dark the shadow is, from 0 to 1.
  final double shadow;

  /// How much what is behind the glass is blurred first. 0 is clear glass.
  final double blurSigma;

  /// Physical pixels for each logical one.
  final double devicePixelRatio;

  /// As in `GlassPaintRequest`: asked for when the frame is put together.
  final ValueGetter<GlassAffine> toView;

  final Size viewSize;
  final GlassBackdropSource source;
  final GlassOrigin origin;
  final int? backdropId;

  /// How far light goes sideways at most, at the very edge.
  double get _reach => 1.75 * _bendLimit * radius + 1;
}

/// A part of the tube that is drawn in one go.
@visibleForTesting
class TubeTile {
  const TubeTile(this.rect, this.pieces, this.count);

  /// In whole physical pixels, in the tube's own space.
  final Rect rect;

  /// As `TubeUniforms.setTile` takes them.
  final Float32List pieces;
  final int count;

  /// Where to draw it: a little over its sides, past which the shader draws
  /// nothing. Clips that only touch can leave gaps when the tube is turned.
  Rect get area => rect.inflate(1);

  @override
  bool operator ==(Object other) =>
      other is TubeTile &&
      other.rect == rect &&
      other.count == count &&
      listEquals(other.pieces, pieces);

  @override
  int get hashCode => Object.hash(rect, count);
}

/// Cuts [bounds] into tiles that don't overlap, each with only the pieces that
/// matter there and never more than [kMaxTubePieces].
///
/// It goes on cutting until about [enough] are left in each. Where nothing is
/// drawn there is no tile.
@visibleForTesting
List<TubeTile> tubeTiles(
  TubePieces pieces, {
  required Rect bounds,
  required double devicePixelRatio,
  double shadow = kTubeShadow,
  int enough = kMaxTubePieces,
}) {
  if (pieces.count == 0 || !bounds.isFinite || bounds.isEmpty) return const [];
  final tiler = _Tiler(pieces, devicePixelRatio, shadow > 0, enough);
  tiler.cut(
    Rect.fromLTRB(
      (bounds.left * devicePixelRatio).floorToDouble(),
      (bounds.top * devicePixelRatio).floorToDouble(),
      (bounds.right * devicePixelRatio).ceilToDouble(),
      (bounds.bottom * devicePixelRatio).ceilToDouble(),
    ),
    List.generate(pieces.count, (i) => i),
  );
  return tiler.tiles;
}

class _Tiler {
  _Tiler(TubePieces from, this.ratio, this.shadow, int enough)
    : enough = math.min(enough, kMaxTubePieces),
      pieces = Float32List(from.count * TubePieces.stride),
      boxes = Float64List(from.count * 4),
      starts = Uint8List(from.count) {
    const stride = TubePieces.stride;
    for (var i = 0; i < from.count; i++) {
      final at = i * stride;
      for (var k = 0; k < stride - 1; k++) {
        pieces[at + k] = from.data[at + k] * ratio;
      }
      starts[i] = from.data[at + 9] > 0.5 ? 1 : 0;
      final x0 = pieces[at], y0 = pieces[at + 1];
      final cx = pieces[at + 2], cy = pieces[at + 3];
      final x1 = pieces[at + 4], y1 = pieces[at + 5];
      final bow = Offset(2 * cx - x0 - x1, 2 * cy - y0 - y1).distance / 4;
      // Never 0, as its sign matters, and a little more for rounding.
      pieces[at + 9] = radiusOf(i) + bow + 0.01;
      final (left, right) = curveSpan(x0, cx, x1);
      final (top, bottom) = curveSpan(y0, cy, y1);
      boxes[i * 4] = left;
      boxes[i * 4 + 1] = top;
      boxes[i * 4 + 2] = right;
      boxes[i * 4 + 3] = bottom;
    }
  }

  final double ratio;
  final bool shadow;
  final int enough;

  /// In physical pixels, and with the girth in place of the start.
  final Float32List pieces;

  /// Around each curve, without its radius.
  final Float64List boxes;
  final Uint8List starts;
  final List<TubeTile> tiles = [];

  double radiusOf(int i) => math.max(
    pieces[i * TubePieces.stride + 6],
    pieces[i * TubePieces.stride + 7],
  );

  double reachOf(int i) => pieces[i * TubePieces.stride + 8];

  Rect box(int i, double room) => Rect.fromLTRB(
    boxes[i * 4] - room,
    boxes[i * 4 + 1] - room,
    boxes[i * 4 + 2] + room,
    boxes[i * 4 + 3] + room,
  );

  /// Where [i] is glass, its share of a bulge included.
  Rect glassBox(int i) => box(i, radiusOf(i) + reachOf(i) / 2 + 1);

  Rect shadowBox(int i) =>
      box(i, radiusOf(i) + _shadowBlur * ratio).shift(_shadowShift * ratio);

  /// Two strands can melt over one and a half times the longer of their reaches,
  /// but the last bit of that changes nothing one could see.
  static const double _meltReach = 1.2;

  void cut(Rect area, List<int> from) {
    final tile = trim(area, from);
    if (tile == null) return;
    var held = piecesIn(tile, from);
    final wide = tile.width >= tile.height;
    final longer = wide ? tile.width : tile.height;
    // Small tiles hold mostly what reaches in from around them, so more of them
    // cost more than they save.
    final least = (held.length > kMaxTubePieces ? 12 : 48) * ratio;
    if (held.length > enough && longer >= math.max(2, least)) {
      if (wide) {
        final middle = tile.left + (longer / 2).floorToDouble();
        cut(Rect.fromLTRB(tile.left, tile.top, middle, tile.bottom), held);
        cut(Rect.fromLTRB(middle, tile.top, tile.right, tile.bottom), held);
      } else {
        final middle = tile.top + (longer / 2).floorToDouble();
        cut(Rect.fromLTRB(tile.left, tile.top, tile.right, middle), held);
        cut(Rect.fromLTRB(tile.left, middle, tile.right, tile.bottom), held);
      }
      return;
    }
    if (held.length > kMaxTubePieces) held = nearest(tile, held);
    tiles.add(pack(tile, held));
  }

  /// The part of [area] in which something is drawn.
  Rect? trim(Rect area, List<int> from) {
    Rect? drawn;
    for (final i in from) {
      for (final box in [glassBox(i), if (shadow) shadowBox(i)]) {
        if (!box.overlaps(area)) continue;
        final part = box.intersect(area);
        drawn = drawn?.expandToInclude(part) ?? part;
      }
    }
    if (drawn == null) return null;
    // Its sides are on whole pixels already, so this stays within it.
    return Rect.fromLTRB(
      drawn.left.floorToDouble(),
      drawn.top.floorToDouble(),
      drawn.right.ceilToDouble(),
      drawn.bottom.ceilToDouble(),
    );
  }

  List<int> piecesIn(Rect tile, List<int> from) {
    bool within(int i, double reach) =>
        box(i, radiusOf(i) + _meltReach * reach + 1).overlaps(tile);
    // Of two strands the longer reach counts for both.
    var reach = 0.0;
    for (final i in from) {
      if (reachOf(i) > reach && within(i, reachOf(i))) reach = reachOf(i);
    }
    return [
      for (final i in from)
        if (within(i, reach) || shadow && shadowBox(i).overlaps(tile)) i,
    ];
  }

  /// The [kMaxTubePieces] closest to [tile], for one too small to be cut again.
  List<int> nearest(Rect tile, List<int> from) {
    final center = tile.center;
    final away = {
      for (final i in from)
        i:
            Offset(
              center.dx - center.dx.clamp(boxes[i * 4], boxes[i * 4 + 2]),
              center.dy - center.dy.clamp(boxes[i * 4 + 1], boxes[i * 4 + 3]),
            ).distance -
            radiusOf(i),
    };
    final order = [...from]
      ..sort((a, b) {
        final closer = away[a]!.compareTo(away[b]!);
        return closer != 0 ? closer : a.compareTo(b);
      });
    return order.sublist(0, kMaxTubePieces)..sort();
  }

  TubeTile pack(Rect tile, List<int> held) {
    const stride = TubePieces.stride;
    final packed = Float32List(held.length * stride);
    for (var k = 0; k < held.length; k++) {
      final i = held[k];
      packed.setRange(k * stride, (k + 1) * stride, pieces, i * stride);
      // A piece also starts a run if the one before it isn't here.
      if (starts[i] == 1 || k == 0 || held[k - 1] != i - 1) {
        packed[k * stride + 9] *= -1;
      }
    }
    return TubeTile(tile, packed, held.length);
  }
}

/// Draws one line of glass text and owns what it needs for that.
sealed class TubeSurface {
  /// What draws with [engine]. One that uses the shader needs the shader to be
  /// ready.
  factory TubeSurface(GlassEngineKind engine) => switch (engine) {
    GlassEngineKind.tint => PlainTubeSurface(frosted: false),
    GlassEngineKind.frosted => PlainTubeSurface(frosted: true),
    GlassEngineKind.filter => FilterTubeSurface(
      GlassProgram.instance.createTubeShader,
    ),
    GlassEngineKind.capture => CaptureTubeSurface(
      GlassProgram.instance.createTubeShader,
    ),
  };

  TubeSurface._();

  void paint(PaintingContext context, Offset offset, TubeRequest request);

  /// Frees what the surface holds.
  void dispose();
}

/// Runs the shader as backdrop filters, one for each tile. Impeller only.
class FilterTubeSurface extends TubeSurface {
  FilterTubeSurface(ui.FragmentShader Function() createShader)
    : _uniforms = TubeUniforms(createShader())..smoothFilterInput(),
      super._();

  // One will do: a filter takes the values as they are when it is made.
  final TubeUniforms _uniforms;

  // Above the ids of the framework, and below those of the scopes.
  static int _nextBackdropId = 1 << 29;

  /// The tiles have to bend the same backdrop. Without that, one would bend the
  /// glass that another has just drawn beside it.
  final int _backdropId = _nextBackdropId++;

  @override
  void paint(PaintingContext context, Offset offset, TubeRequest request) {
    final dpr = request.devicePixelRatio;
    final tiles = tubeTiles(
      request.pieces,
      bounds: request.bounds,
      devicePixelRatio: dpr,
      shadow: request.shadow,
    );
    if (tiles.isEmpty) return;
    final view = _ViewLayer(request.toView, offset);
    for (final tile in tiles) {
      view.append(
        _ClipLayer(() => _clipOf(tile, request).inLogical(dpr))..append(
          LiveFilterLayer(
            () => _filterFor(request, tile),
            backdropId: request.backdropId ?? _backdropId,
          ),
        ),
      );
    }
    context.addLayer(view);
  }

  /// The box around [tile] in the view, in physical pixels.
  ///
  /// It ends in the middle of pixels. On a side between two of them the slightest
  /// rounding would move the filter by a whole one.
  static Rect _clipOf(TubeTile tile, TubeRequest request) {
    final dpr = request.devicePixelRatio;
    // A blur is only worked out within the clip, and light comes from around it.
    final room = request.blurSigma > 0 ? request._reach * dpr : 0.0;
    final box = request.toView().inPixels(dpr).box(tile.area.inflate(room));
    return Rect.fromLTRB(
      box.left.floor() - 0.5,
      box.top.floor() - 0.5,
      box.right.ceil() + 0.5,
      box.bottom.ceil() + 0.5,
    );
  }

  ui.ImageFilter _filterFor(TubeRequest request, TubeTile tile) {
    final dpr = request.devicePixelRatio;
    final toView = request.toView();
    if (toView.isFlat) return ui.ImageFilter.blur();
    final fromShape = toView.inPixels(dpr);
    _uniforms
      ..setLook(
        tint: request.tint,
        shadow: request.shadow,
        bend: _bendLimit * request.radius * dpr,
        devicePixelRatio: dpr,
      )
      ..setTile(tile.rect, tile.pieces, tile.count)
      ..setPlace(toShape: fromShape.inverse, fromShape: fromShape)
      ..setHost(
        origin: request.origin,
        view: request.viewSize * dpr,
        clip: _clipOf(tile, request),
      );
    final glass = shaderFilter(_uniforms.shader);
    // It is in the view's space here.
    final sigma = request.blurSigma * toView.scale;
    if (sigma <= 0) return glass;
    return ui.ImageFilter.compose(
      outer: glass,
      inner: ui.ImageFilter.blur(
        sigmaX: sigma,
        sigmaY: sigma,
        tileMode: TileMode.clamp,
      ),
    );
  }

  @override
  void dispose() => _uniforms.dispose();
}

/// Undoes what the parents do to the tube, so that the layers in it are given in
/// the view's own space.
///
/// Each filter is then upright and on whole pixels, however the tube is turned.
/// The shader does the turning.
class _ViewLayer extends ContainerLayer {
  _ViewLayer(this._toView, this._offset);

  final ValueGetter<GlassAffine> _toView;
  final Offset _offset;

  @override
  bool get alwaysNeedsAddToScene => true;

  @override
  void addToScene(ui.SceneBuilder builder) {
    final toView = _toView();
    if (toView.isFlat) return;
    final fromView = toView.inverse.then(
      GlassAffine.shift(_offset.dx, _offset.dy),
    );
    engineLayer = builder.pushTransform(
      fromView.matrix.storage,
      oldLayer: engineLayer as ui.TransformEngineLayer?,
    );
    addChildrenToScene(builder);
    builder.pop();
  }
}

/// A clip that is asked for while the frame's scene is put together.
class _ClipLayer extends ContainerLayer {
  _ClipLayer(this._clip);

  final ValueGetter<Rect> _clip;

  @override
  bool get alwaysNeedsAddToScene => true;

  @override
  void addToScene(ui.SceneBuilder builder) {
    engineLayer = builder.pushClipRect(
      _clip(),
      clipBehavior: Clip.hardEdge,
      oldLayer: engineLayer as ui.ClipRectEngineLayer?,
    );
    addChildrenToScene(builder);
    builder.pop();
  }
}

/// Paints the shader from one image of the backdrop, which all tiles share.
class CaptureTubeSurface extends TubeSurface {
  CaptureTubeSurface(this._createShader) : super._();

  final ui.FragmentShader Function() _createShader;

  // One for each tile: browsers may read the values only after the next ones are
  // set. They are kept for the next frame.
  final List<TubeUniforms> _pool = [];

  final BackdropCopies _copies = BackdropCopies();
  ui.Picture? _picture;
  _Look? _look;
  List<TubeTile> _drawn = const [];

  /// About how many pieces are in a tile. Fewer make more tiles, and more make
  /// each pixel slower.
  static const int _perTile = 20;

  @override
  void paint(PaintingContext context, Offset offset, TubeRequest request) {
    final tiles = tubeTiles(
      request.pieces,
      bounds: request.bounds,
      devicePixelRatio: request.devicePixelRatio,
      shadow: request.shadow,
      enough: _perTile,
    );
    if (tiles.isEmpty) return;
    context.addLayer(_TubeCaptureLayer(this, request, tiles, offset));
  }

  /// Called while the frame's scene is put together, as in [CaptureSurface].
  void _addTo(
    ui.SceneBuilder builder,
    TubeRequest request,
    List<TubeTile> tiles,
    Offset at,
  ) {
    final backdrop = request.source.render;
    final layer = backdrop?.backdropLayer;
    if (backdrop == null || layer == null) return;

    final dpr = request.devicePixelRatio;
    final toView = request.toView();
    final backdropToView = GlassAffine.of(backdrop.getTransformTo(null));
    if (toView.isFlat || backdropToView.isFlat) return;
    final toBackdrop = toView.then(backdropToView.inverse);
    final sigma = request.blurSigma;
    final wanted = toBackdrop
        .box(request.bounds.inflate(request._reach))
        .inflate(sigma * toBackdrop.scale)
        .intersect(Offset.zero & backdrop.size);
    if (wanted.width <= 0 || wanted.height <= 0) return;
    // A larger blur hides that the copy is half the size.
    final scale = kIsWeb && sigma * dpr > kMaxShaderBlurSigmaOnWeb ? 0.5 : 1.0;
    final copy = _copies.of(
      layer,
      backdrop.size,
      wanted,
      dpr,
      dpr * scale,
      sigma * dpr * scale * toBackdrop.scale,
    );
    if (copy == null) return;
    final look = (
      image: copy.image,
      place: toBackdrop,
      // Only the part of the tube that is over the backdrop.
      seen: toBackdrop.inverse.box(copy.region),
      radius: request.radius,
      tint: request.tint,
      shadow: request.shadow,
      pixel: 1 / toView.scale,
      dpr: dpr,
    );
    if (_picture == null || look != _look || !listEquals(tiles, _drawn)) {
      _draw(look, tiles, copy.region.topLeft, scale);
    }
    builder.addPicture(at, _picture!, willChangeHint: true);
  }

  void _draw(_Look look, List<TubeTile> tiles, Offset corner, double scale) {
    _picture?.dispose();
    _look = look;
    _drawn = tiles;
    final dpr = look.dpr;
    final image = look.image;
    final fromShape = look.place
        .then(GlassAffine.shift(-corner.dx, -corner.dy))
        .inPixels(dpr);
    final seen = look.seen.inPhysical(dpr);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder)..scale(1 / dpr);
    // The same box for each tile, cut to size. In boxes of their own, neighbors
    // could be a hair apart on where a pixel is, and it would be in both or in
    // none.
    final whole = tiles
        .map((tile) => tile.area)
        .reduce((a, b) => a.expandToInclude(b))
        .intersect(seen);
    var used = 0;
    for (final tile in tiles) {
      if (!tile.area.overlaps(seen)) continue;
      if (used == _pool.length) _pool.add(TubeUniforms(_createShader()));
      final uniforms = _pool[used++]
        ..setLook(
          tint: look.tint,
          shadow: look.shadow,
          bend: _bendLimit * look.radius * dpr,
          devicePixelRatio: dpr,
        )
        ..setTile(tile.rect, tile.pieces, tile.count)
        ..setPlace(
          toShape: const GlassAffine.shift(0, 0),
          fromShape: fromShape,
          pixel: look.pixel,
        )
        ..setHost(origin: GlassOrigin.shared)
        ..setTexture(
          image,
          size: Size(image.width / scale, image.height / scale),
        );
      canvas
        ..save()
        ..clipRect(tile.area, doAntiAlias: false)
        ..drawRect(
          whole,
          Paint()
            ..isAntiAlias = false
            ..shader = uniforms.shader,
        )
        ..restore();
    }
    _picture = recorder.endRecording();
  }

  @override
  void dispose() {
    _picture?.dispose();
    _picture = null;
    _copies.dispose();
    for (final uniforms in _pool) {
      uniforms.dispose();
    }
    _pool.clear();
  }
}

/// All that decides what the tiles look like, besides what is in them.
typedef _Look = ({
  ui.Image image,
  GlassAffine place,
  Rect seen,
  double radius,
  Color tint,
  double shadow,
  double pixel,
  double dpr,
});

class _TubeCaptureLayer extends Layer {
  _TubeCaptureLayer(this._surface, this._request, this._tiles, this._offset);

  final CaptureTubeSurface _surface;
  final TubeRequest _request;
  final List<TubeTile> _tiles;
  final Offset _offset;

  // The backdrop can change without the text repainting.
  @override
  bool get alwaysNeedsAddToScene => true;

  @override
  void addToScene(ui.SceneBuilder builder) =>
      _surface._addTo(builder, _request, _tiles, _offset);
}

/// Glass text without the shader: a tint, a darker edge and a line of light in the
/// same strands, with or without a blur behind.
class PlainTubeSurface extends TubeSurface {
  PlainTubeSurface({required this.frosted}) : super._();

  final bool frosted;

  @override
  void paint(PaintingContext context, Offset offset, TubeRequest request) {
    final TubeRequest(:pieces, :radius, :bounds) = request;
    if (pieces.count == 0 || bounds.isEmpty) return;
    final whole = tubeOutline(pieces);
    if (frosted) {
      final sigma = blurSigmaForFrost(request.blurSigma) / 2;
      context.pushClipPath(true, offset, bounds, whole, (context, offset) {
        context.pushLayer(
          BackdropFilterLayer(
            filter: ui.ImageFilter.blur(
              sigmaX: sigma,
              sigmaY: sigma,
              tileMode: TileMode.clamp,
            ),
          ),
          paintTransparent(bounds),
          offset,
        );
      });
    }
    final edge = math.min(1.0, radius * 0.25);
    final body = Color.alphaBlend(request.tint, const Color(0x59FFFFFF));
    final wall = Color.alphaBlend(const Color(0x66000000), body);
    // Towards the light.
    final shine = const Offset(-0.55, -0.84) * (radius * 0.45);
    final canvas = context.canvas
      ..save()
      ..translate(offset.dx, offset.dy)
      // Each layer replaces the one below, so that the shadow doesn't show
      // through the glass.
      ..saveLayer(bounds, Paint());
    if (request.shadow > 0) {
      canvas
        ..saveLayer(
          bounds,
          Paint()
            ..color = Color.fromRGBO(0, 0, 0, request.shadow.clamp(0.0, 1.0))
            ..imageFilter = ui.ImageFilter.blur(
              sigmaX: _shadowBlur / 2,
              sigmaY: _shadowBlur / 2,
              tileMode: TileMode.decal,
            ),
        )
        ..drawPath(whole.shift(_shadowShift), Paint())
        ..restore();
    }
    canvas
      ..drawPath(
        whole,
        Paint()
          ..blendMode = BlendMode.src
          ..color = wall,
      )
      ..drawPath(
        tubeOutline(pieces, grow: -edge),
        Paint()
          ..blendMode = BlendMode.src
          ..color = body,
      )
      ..drawPath(
        tubeOutline(pieces, scale: 0.2, most: radius * 0.25).shift(shine),
        Paint()..color = const Color(0x99FFFFFF),
      )
      ..restore()
      ..restore();
  }

  @override
  void dispose() {}
}

/// The outline of all [pieces], with each radius times [scale] and then [grow]
/// more, up to [most]. Nothing melts in it.
@visibleForTesting
Path tubeOutline(
  TubePieces pieces, {
  double scale = 1,
  double grow = 0,
  double most = double.infinity,
}) {
  final path = Path();
  final data = pieces.data;
  final sides = <Offset>[];
  for (var i = 0; i < pieces.count; i++) {
    final at = i * TubePieces.stride;
    final p0 = Offset(data[at], data[at + 1]);
    final c = Offset(data[at + 2], data[at + 3]);
    final p1 = Offset(data[at + 4], data[at + 5]);
    final r0 = (data[at + 6] * scale + grow).clamp(0.0, most);
    final r1 = (data[at + 7] * scale + grow).clamp(0.0, most);
    // The ends are round, and the joints too.
    path
      ..addOval(Rect.fromCircle(center: p0, radius: r0))
      ..addOval(Rect.fromCircle(center: p1, radius: r1));
    final a = c - p0;
    final b = p0 - c * 2 + p1;
    final length = a.distance + (p1 - c).distance;
    if (length < 0.01) continue;
    final steps = (length / 3).ceil().clamp(2, 10);
    sides.clear();
    for (var k = 0; k <= steps; k++) {
      final t = k / steps;
      var along = a + b * t;
      if (along.distanceSquared < 1e-8) along = p1 - p0;
      final far = along.distance;
      if (far < 1e-4) continue;
      // To the left of the way it goes, so that every outline turns the same way
      // and none cuts a hole in another.
      final side = Offset(along.dy, -along.dx) * ((r0 + (r1 - r0) * t) / far);
      final center = p0 + a * (2 * t) + b * (t * t);
      sides
        ..insert(0, center - side)
        ..add(center + side);
    }
    if (sides.isNotEmpty) path.addPolygon(sides, true);
  }
  return path;
}

extension on Rect {
  Rect inLogical(double ratio) =>
      Rect.fromLTRB(left / ratio, top / ratio, right / ratio, bottom / ratio);

  Rect inPhysical(double ratio) =>
      Rect.fromLTRB(left * ratio, top * ratio, right * ratio, bottom * ratio);
}
