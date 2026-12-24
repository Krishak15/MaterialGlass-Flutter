import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_glass/material_glass.dart';

void main() {
  testWidgets('controls work in the plain look', (tester) async {
    var playing = false;
    late StateSetter update;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(800, 600)),
          child: GlassScope(
            config: const GlassConfig(engine: GlassEngineKind.tint),
            backdrop: const ColoredBox(color: Color(0xFFFFFFFF)),
            child: Center(
              child: StatefulBuilder(
                builder: (context, setState) {
                  update = setState;
                  return GlassMediaControls(
                    playing: playing,
                    onPlayingChanged: (value) =>
                        update(() => playing = value),
                    onReplay: () {},
                    onForward: () {},
                    colors: const GlassMediaControlsColors(
                      sideContainer: Color(0xFFCDEDC5),
                      pausedContainer: Color(0xFFCDEDC5),
                      playingContainer: Color(0xFF7DBB72),
                    ),
                    replayIcon: const SizedBox(),
                    playIcon: const SizedBox(),
                    pauseIcon: const SizedBox(),
                    forwardIcon: const SizedBox(),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(GlassMediaControls)).width, 128);
    await tester.tap(find.byType(GlassMediaControls));
    await tester.pumpAndSettle();
    expect(playing, isTrue);
    expect(
      tester.getSize(find.byType(GlassMediaControls)).width,
      closeTo(272, 0.1),
    );
  });

  testWidgets('glass outside a scope says what to do', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: MediaQueryData(),
          child: GlassGroup(child: SizedBox()),
        ),
      ),
    );
    expect(tester.takeException(), isFlutterError);
  });
}
