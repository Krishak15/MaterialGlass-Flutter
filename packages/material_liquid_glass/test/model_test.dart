import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';
import 'package:material_liquid_glass/src/model/glass_shape.dart';

void main() {
  test('appearance matches the sizes tuned in the original', () {
    const base = GlassAppearance();
    for (final (height, bevel, extrusion) in [
      (20.0, 6.0, 2.5),
      (32.0, 6.0, 2.5),
      (40.0, 8.0, 3.0),
      (56.0, 12.0, 4.0),
      (96.0, 20.0, 6.0),
      (136.0, 28.0, 8.0),
    ]) {
      final sized = base.sizedFor(height);
      expect(sized.bevelWidth, closeTo(bevel, 1e-9), reason: '$height');
      expect(sized.extrusion, closeTo(extrusion, 1e-9), reason: '$height');
    }
  });

  test('pressed corners step with height', () {
    expect(PressShape.corner(20), 8);
    expect(PressShape.corner(56), 16);
    expect(PressShape.corner(80), closeTo(18, 1e-9));
    expect(PressShape.corner(200), 24);
    expect(PressShape.scale(-0.3), 1);
    expect(PressShape.scale(1), closeTo(1.12, 1e-9));
  });

  test('corners flip in right-to-left', () {
    const corners = GlassCorners(
      topStart: 1,
      topEnd: 2,
      bottomEnd: 3,
      bottomStart: 4,
    );
    expect(corners.resolve(TextDirection.ltr).topLeft, 1);
    expect(corners.resolve(TextDirection.rtl).topLeft, 2);
    expect(corners.resolve(TextDirection.rtl).bottomLeft, 3);
  });

  group('media controls', () {
    test('paused is just the play button', () {
      final g = MediaControlsGeometry.resolve(expansion: 0);
      expect(g.size, const Size(128, 96));
      expect(g.play, const Rect.fromLTWH(0, 0, 128, 96));
      expect(g.forward.right, 128);
    });

    test('playing has 8 between the buttons', () {
      final g = MediaControlsGeometry.resolve(expansion: 1);
      expect(g.size, const Size(64 + 8 + 128 + 8 + 64, 96));
      expect(g.play.left - g.replay.right, closeTo(8, 1e-9));
      expect(g.forward.left - g.play.right, closeTo(8, 1e-9));
    });

    test('a held press keeps the total width', () {
      final rest = MediaControlsGeometry.resolve(expansion: 1);
      final side = MediaControlsGeometry.resolve(
        expansion: 1,
        replayPress: 1,
        replayShove: 1,
      );
      final play = MediaControlsGeometry.resolve(
        expansion: 1,
        playPress: 1,
        playShove: 1,
      );
      expect(side.size.width, closeTo(rest.size.width, 1e-9));
      expect(play.size.width, closeTo(rest.size.width, 1e-9));
    });
  });

  group('engine choice', () {
    GlassEngineKind pick(
      GlassEngineKind wanted, {
      TargetPlatform platform = TargetPlatform.android,
      bool isWeb = false,
      bool shaderFilter = true,
      GlassProgramState program = GlassProgramState.ready,
      bool untested = false,
    }) {
      return resolveGlassEngine(
        wanted,
        GlassCapabilities(
          platform: platform,
          isWeb: isWeb,
          shaderFilter: shaderFilter,
          program: program,
        ),
        allowUntestedPlatforms: untested,
      );
    }

    test('phones and desktops get what they ask for', () {
      for (final platform in [
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
        TargetPlatform.windows,
        TargetPlatform.linux,
      ]) {
        for (final kind in [GlassEngineKind.filter, GlassEngineKind.capture]) {
          expect(pick(kind, platform: platform), kind);
        }
      }
    });

    test('no shader filter means capture', () {
      expect(
        pick(GlassEngineKind.filter, shaderFilter: false),
        GlassEngineKind.capture,
      );
    });

    test('a missing shader means the plain look', () {
      for (final state in [
        GlassProgramState.cold,
        GlassProgramState.loading,
        GlassProgramState.failed,
      ]) {
        expect(
          pick(GlassEngineKind.filter, program: state),
          GlassEngineKind.frosted,
        );
      }
    });

    test('browsers get capture, whatever they run on', () {
      for (final platform in TargetPlatform.values) {
        for (final kind in [GlassEngineKind.filter, GlassEngineKind.capture]) {
          expect(
            pick(kind, platform: platform, isWeb: true, shaderFilter: false),
            GlassEngineKind.capture,
          );
        }
      }
    });

    test('other platforms get the plain look until they are switched on', () {
      expect(
        pick(GlassEngineKind.filter, platform: TargetPlatform.fuchsia),
        GlassEngineKind.frosted,
      );
      expect(
        pick(
          GlassEngineKind.filter,
          platform: TargetPlatform.fuchsia,
          untested: true,
        ),
        GlassEngineKind.filter,
      );
    });
  });

  group('blur choice', () {
    (GlassBlur, double) pick(
      GlassBlur wanted, {
      bool isWeb = true,
      double sigma = 1.5,
    }) {
      final (:blur, :captureScale) = resolveGlassBlur(
        wanted,
        isWeb: isWeb,
        sigmaPx: sigma,
      );
      return (blur, captureScale);
    }

    test('browsers do a small blur in the shader', () {
      expect(pick(GlassBlur.pass), (GlassBlur.shader, 1));
    });

    test('browsers do a larger blur on a copy at half the size', () {
      expect(pick(GlassBlur.pass, sigma: 4), (GlassBlur.pass, 0.5));
    });

    test('anything else stays as asked', () {
      expect(pick(GlassBlur.pass, isWeb: false, sigma: 4), (GlassBlur.pass, 1));
      expect(pick(GlassBlur.pass, sigma: 0), (GlassBlur.pass, 1));
      expect(pick(GlassBlur.none), (GlassBlur.none, 1));
      expect(pick(GlassBlur.shader, sigma: 20), (GlassBlur.shader, 1));
    });
  });

  group('evenMergeRadii', () {
    GlassShapeData circle(double x, double merge) => GlassShapeData.place(
      Rect.fromCircle(center: Offset(x, 0), radius: 28),
      GlassShapeSpec(corners: const GlassCorners.all(28), mergeRadius: merge),
      TextDirection.ltr,
    );
    List<double> radii(List<GlassShapeData> shapes) => [
      for (final shape in evenMergeRadii(shapes)) shape.mergeRadius,
    ];

    test('shapes on top of each other reach as far', () {
      expect(radii([circle(0, 40), circle(20, 30), circle(30, 10)]), [
        for (var i = 0; i < 3; i++) closeTo(40, 1),
      ]);
    });

    test('shapes that are apart keep what they have', () {
      expect(radii([circle(0, 40), circle(64, 30), circle(128, 0)]), [
        closeTo(40, 0.1),
        closeTo(30, 0.1),
        closeTo(0, 0.1),
      ]);
    });

    test('it takes from none and changes little by little', () {
      var before = 0.0;
      for (var x = 70.0; x >= 0; x -= 0.5) {
        final now = radii([circle(0, 40), circle(x, 10), circle(200, 0)]);
        expect(now.first, 40);
        expect(now.last, 0);
        if (before > 0) expect(now[1] - before, inInclusiveRange(-0.01, 2));
        before = now[1];
      }
      expect(before, closeTo(40, 0.1));
    });
  });
}
