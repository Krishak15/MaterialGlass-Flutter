import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';

import 'package:material_liquid_glass_example/main.dart';

void main() {
  testWidgets('the example runs and its controls work', (tester) async {
    await tester.pumpWidget(const ExampleApp());
    expect(tester.takeException(), isNull);
    await tester.tap(find.byType(GlassSwitch));
    await tester.tap(find.byType(GlassSlider));
    await tester.tap(find.byType(GlassSearchBar));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(GlassSearchBar), 'color 7');
    await tester.pumpAndSettle();
    expect(find.text('Color 7'), findsOneWidget);
    expect(find.text('Color 0'), findsNothing);
  });
}
