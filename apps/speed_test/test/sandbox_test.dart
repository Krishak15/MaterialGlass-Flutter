import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';
import 'package:speed_test/sandbox.dart';
import 'package:speed_test/src/sandbox/palette.dart';
import 'package:speed_test/src/sandbox/sandbox_backdrops.dart';
import 'package:speed_test/src/sandbox/sandbox_page.dart';

void main() {
  testWidgets('every page opens, shows its settings and goes back', (
    tester,
  ) async {
    await tester.pumpWidget(const SandboxApp());
    for (final (title, _, _) in SandboxPage.pages) {
      final row = find.text(title);
      await tester.ensureVisible(row);
      await tester.tap(row);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Back'), findsOneWidget, reason: title);
      await tester.tap(find.text('Settings'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Glass'), findsOneWidget, reason: title);
      await tester.tap(find.text('Back'));
      await tester.pump(const Duration(milliseconds: 500));
      // Not the heading: ensureVisible scrolls it off the screen.
      expect(find.text('Back'), findsNothing, reason: title);
      expect(row, findsOneWidget, reason: title);
    }
  });

  testWidgets('dragging empty space moves the dots both ways', (tester) async {
    for (final title in ['Icon button', 'All together']) {
      await tester.pumpWidget(SandboxApp(key: ValueKey(title)));
      await tester.scrollUntilVisible(find.text(title), 200);
      await tester.ensureVisible(find.text(title));
      await tester.pump();
      await tester.tap(find.text(title));
      await tester.pump(const Duration(milliseconds: 500));
      // It starts with a photo.
      await tester.tap(find.text('Settings'));
      await tester.pump(const Duration(milliseconds: 500));
      await Scrollable.ensureVisible(
        tester.element(find.text('Dots')),
        alignment: 0.5,
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Dots'));
      await tester.pump();
      await tester.tap(find.text('Close'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final dots = find.byType(PaletteDots);
      expect(dots, paints..circle(x: 12, y: 12), reason: title);
      await tester.dragFrom(const Offset(20, 300), const Offset(8, 5));
      await tester.pump();
      expect(dots, paints..circle(x: 20, y: 17), reason: title);
      // Further than one step wraps, so the dots never run out.
      await tester.dragFrom(const Offset(60, 300), const Offset(-30, 0));
      await tester.pump();
      expect(dots, paints..circle(x: 14, y: 17), reason: title);
    }
  });

  testWidgets('a new hint never moves the page', (tester) async {
    // A phone's width, where a long hint doesn't fit.
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    Future<void> open(String title) async {
      await tester.pumpWidget(SandboxApp(key: ValueKey(title)));
      final row = find.text(title);
      await tester.scrollUntilVisible(row, 200);
      await tester.ensureVisible(row);
      await tester.pump();
      await tester.tap(row);
      await tester.pump(const Duration(milliseconds: 500));
    }

    await open('Media controls');
    final media = find.byType(GlassMediaControls);
    await tester.tap(media);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    final before = tester.getRect(media);
    await tester.tapAt(Offset(before.right - 30, before.center.dy));
    await tester.pump();
    expect(find.text('Pressed: Forward'), findsOneWidget);
    expect(tester.getRect(media).center.dy, before.center.dy);

    await open('Slider');
    final slider = find.byType(GlassSlider);
    final rest = tester.getRect(slider);
    for (final value in [0.0, 0.05, 0.62, 1.0]) {
      tester.widget<GlassSlider>(slider).onChanged!(value);
      await tester.pump();
      expect(find.textContaining('${(value * 100).round()}%.'), findsOneWidget);
      expect(tester.getRect(slider), rest);
    }

    await open('Search bar');
    final title = find.text('Search bar');
    final top = tester.getRect(title);
    tester.widget<GlassSearchBar>(find.byType(GlassSearchBar)).onSubmitted!(
      'a very long thing to look for, ' * 5,
    );
    await tester.pump();
    expect(find.textContaining('Searched: a very'), findsOneWidget);
    expect(tester.getRect(title), top);
  });

  test('palettes keep text readable', () {
    for (final hue in SandboxSettings.seeds) {
      for (final dark in [false, true]) {
        final palette = SandboxPalette(hue: hue, dark: dark);
        for (final role in ColorRole.values) {
          final colors = palette.role(role);
          final a = colors.container.computeLuminance() + 0.05;
          final b = colors.onContainer.computeLuminance() + 0.05;
          expect(a > b ? a / b : b / a, greaterThan(4.5));
        }
      }
    }
  });
}
