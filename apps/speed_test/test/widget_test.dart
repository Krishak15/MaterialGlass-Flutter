import 'package:flutter_test/flutter_test.dart';
import 'package:speed_test/main.dart';
import 'package:speed_test/src/stats.dart';

void main() {
  testWidgets('opens on the menu', (tester) async {
    await tester.pumpWidget(const SpeedTestApp());
    expect(find.text('Glass speed test'), findsOneWidget);
  });

  test('percentiles', () {
    final values = [for (var i = 1; i <= 100; i++) i.toDouble()];
    expect(RunStats.percentile(values, 50), 50);
    expect(RunStats.percentile(values, 95), 95);
    expect(RunStats.percentile(values, 100), 100);
    expect(RunStats.percentile(const [], 95), 0);
  });
}
