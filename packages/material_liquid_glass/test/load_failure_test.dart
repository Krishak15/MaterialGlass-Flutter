import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';

/// Inside the package's own tests the shader's `packages/...` key doesn't
/// exist, so loading it really fails here.
void main() {
  testWidgets('a shader that fails to load leaves the plain look', (
    tester,
  ) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(800, 600)),
          child: GlassScope(
            backdrop: const ColoredBox(color: Color(0xFFFFFFFF)),
            child: Center(
              child: GlassGroup(
                child: GlassShape(
                  spec: () =>
                      const GlassShapeSpec(corners: GlassCorners.all(8)),
                  child: const SizedBox(width: 80, height: 40),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    // Reported once, for the log.
    expect(tester.takeException(), isNotNull);
    expect(GlassProgram.instance.state, GlassProgramState.failed);

    await MaterialGlass.ensureInitialized();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byType(GlassShape), findsOneWidget);
  });
}
