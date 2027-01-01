import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';
import 'package:speed_test/sandbox.dart';
import 'package:speed_test/src/sandbox/controls.dart';
import 'package:speed_test/src/sandbox/palette.dart';
import 'package:speed_test/src/sandbox/sandbox_backdrops.dart';
import 'package:speed_test/src/site/site_app.dart';
import 'package:speed_test/src/site/site_bridge.dart';

void main() {
  // What takes the taps is around it.
  final glass = find.byType(GlassText);
  GlassText text(WidgetTester tester) => tester.widget<GlassText>(glass);

  Future<void> run(WidgetTester tester, int milliseconds) async {
    for (var t = 0; t < milliseconds; t += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    bool still = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: still);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const SandboxApp());
    final row = find.text('Text');
    await tester.scrollUntilVisible(row, 200);
    await tester.ensureVisible(row);
    await tester.pump();
    await tester.tap(row);
    await tester.pump();
    await tester.pump();
    expect(glass, findsOneWidget);
  }

  Future<void> settings(WidgetTester tester) async {
    await tester.tap(find.text('Settings'));
    await run(tester, 400);
  }

  Future<void> tapControl(WidgetTester tester, String label) async {
    // Two settings have a None. The entrance is the last.
    final control = find.widgetWithText(SandboxChip, label).last;
    await tester.ensureVisible(control);
    await tester.pump();
    await tester.tap(control);
    await tester.pump();
  }

  testWidgets('it writes itself, then goes from word to word', (tester) async {
    await open(tester);
    expect(text(tester).text, 'hello');
    expect(text(tester).entrance, GlassTextEntrance.write);
    expect(text(tester).font, GlassTextFont.script);
    Future<int> untilNext() async {
      final now = text(tester).text;
      var time = 0;
      while (text(tester).text == now && time < 9000) {
        await run(tester, 100);
        time += 100;
      }
      return time;
    }

    // The entrance takes 2.2 seconds and the wait for the shader at most 0.6.
    expect(await untilNext(), inInclusiveRange(4200, 5000));
    expect(text(tester).text, 'hola');
    // From then on a melt of 1.6 seconds and a rest of 2.
    expect(await untilNext(), closeTo(3600, 200));
    expect(text(tester).text, 'bonjour');
    await tester.tap(glass, warnIfMissed: false);
    await tester.pump();
    expect(text(tester).text, 'ciao');
  });

  testWidgets('it goes on without motion too', (tester) async {
    await open(tester, still: true);
    await run(tester, 5000);
    expect(text(tester).text, isNot('hello'));
  });

  testWidgets('a text of your own stops the words, and clearing it starts them '
      'again', (tester) async {
    await open(tester);
    await settings(tester);
    final field = find.byType(EditableText);
    await tester.ensureVisible(field);
    await tester.enterText(field, 'a text that is too long');
    await tester.pump();
    expect(text(tester).text, 'a text that is');
    await run(tester, 9000);
    expect(text(tester).text, 'a text that is');
    await tester.tap(glass, warnIfMissed: false);
    await tester.pump();
    expect(text(tester).text, 'a text that is');
    // The word that was there before, so nothing melts.
    await tester.enterText(field, 'hello');
    await run(tester, 9000);
    expect(text(tester).text, 'hello');
    await tester.enterText(field, '');
    await tester.pump();
    expect(text(tester).text, 'hello');
    await run(tester, 2200);
    expect(text(tester).text, 'hola');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a font says what it has no letters for', (tester) async {
    await open(tester);
    await settings(tester);
    await tester.enterText(find.byType(EditableText), 'Привет');
    await tester.pump();
    expect(find.textContaining("This font hasn't"), findsOneWidget);
  });

  testWidgets('the clock waits for the entrance and then ticks', (
    tester,
  ) async {
    await open(tester);
    await settings(tester);
    await tapControl(tester, 'Clock');
    expect(text(tester).text, matches(RegExp(r'^\d\d:\d\d:\d\d$')));
    expect(text(tester).duration, lessThan(const Duration(seconds: 1)));
    expect(find.byType(EditableText), findsNothing);
    await run(tester, 4000);
    final controls = find.widgetWithText(SandboxChip, 'Play again');
    await tester.ensureVisible(controls);
    await tester.pump();
    final before = tester.state(glass);
    await tester.tap(controls);
    await tester.pump();
    expect(tester.state(glass), isNot(same(before)));
    final written = text(tester).text;
    // The clock of the device goes on by itself in a test.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await run(tester, 1500);
    expect(text(tester).text, written);
    await run(tester, 3000);
    expect(text(tester).text, isNot(written));
  });

  testWidgets('the counter counts', (tester) async {
    await open(tester);
    await settings(tester);
    await tapControl(tester, 'Counter');
    expect(text(tester).text, '128');
    await tapControl(tester, '+100');
    await tapControl(tester, '+10');
    await tapControl(tester, '-1');
    expect(text(tester).text, '237');
    await tester.tap(glass, warnIfMissed: false);
    await tester.pump();
    expect(text(tester).text, '238');
    await run(tester, 9000);
    expect(text(tester).text, '238');
  });

  testWidgets('every setting reaches the glass', (tester) async {
    await open(tester);
    await settings(tester);
    expect(text(tester).tint, isNull);
    await tapControl(tester, 'Primary');
    final accent = SandboxSettings.instance.palette.primary.accent;
    expect(text(tester).tint!.withValues(alpha: 1), accent);
    expect(text(tester).tint!.a, lessThan(1));
    for (final (label, font) in const [
      ('Cursive', GlassTextFont.cursive),
      ('Neon', GlassTextFont.neon),
      ('Deco', GlassTextFont.deco),
    ]) {
      await tapControl(tester, label);
      expect(text(tester).font, same(font));
      // No word of ours may miss a letter.
      for (var i = 0; i < 9; i++) {
        expect(font.supports(text(tester).text), isTrue);
        await tester.tap(glass, warnIfMissed: false);
        await tester.pump();
      }
    }
    for (final (title, value) in [
      ('Size', () => text(tester).fontSize),
      ('Weight', () => text(tester).weight),
      ('Melt time', () => text(tester).duration.inMilliseconds),
    ]) {
      final slider = find.byWidgetPredicate(
        (widget) => widget is SliderControl && widget.title == title,
      );
      final before = value();
      tester.widget<SliderControl>(slider).pick(1.5);
      await tester.pump();
      expect(value(), isNot(before), reason: title);
    }
    await tapControl(tester, 'Pour');
    expect(text(tester).entrance, GlassTextEntrance.pour);
    await tapControl(tester, 'None');
    expect(text(tester).entrance, GlassTextEntrance.none);
    expect(find.text('Play again'), findsNothing);
    // Without an entrance the words go on all the same.
    final word = text(tester).text;
    await run(tester, 2200);
    expect(text(tester).text, isNot(word));
    expect(tester.takeException(), isNull);
  });

  testWidgets('it starts on the lake, until a photo is chosen', (tester) async {
    addTearDown(() => SandboxSettings.instance.photo = null);
    await open(tester);
    String shown() {
      final image = tester.widget<Image>(
        find.descendant(
          of: find.byType(GlassScope),
          matching: find.byType(Image),
        ),
      );
      return (image.image as AssetImage).assetName;
    }

    expect(shown(), SandboxPhoto.lake.asset);
    SandboxSettings.instance.photo = SandboxPhoto.night;
    await tester.pump();
    expect(shown(), SandboxPhoto.night.asset);
  });

  testWidgets('it fits a small phone, with the settings and a keyboard open', (
    tester,
  ) async {
    await open(tester, size: const Size(320, 568));
    await run(tester, 3000);
    Rect room() => Offset.zero & const Size(320, 568);
    void expectInside() {
      final rect = tester.getRect(glass);
      expect(room().contains(rect.topLeft), isTrue, reason: '$rect');
      expect(room().contains(rect.bottomRight), isTrue, reason: '$rect');
    }

    expectInside();
    await settings(tester);
    final field = find.byType(EditableText);
    await tester.ensureVisible(field);
    await tester.showKeyboard(field);
    await tester.enterText(field, 'mmmmmmmmmmmmmm');
    await run(tester, 2500);
    expectInside();
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    await run(tester, 1000);
    expect(tester.takeException(), isNull);
    expectInside();
    expect(tester.getRect(glass).bottom, lessThan(318));
    expect(tester.getRect(field).bottom, lessThan(318));
    expect(tester.getRect(field).top, greaterThan(0));
  });

  testWidgets('on the website it takes a text and its buttons work', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(280, 380);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var state = <String, Object?>{};
    final bridge = SiteBridge(
      (json) => state = jsonDecode(json) as Map<String, Object?>,
    );
    addTearDown(bridge.dispose);
    List<Map<String, Object?>> controls() =>
        (state['component']! as List).cast<Map<String, Object?>>();
    int place(String? title, String kind) => controls().indexWhere(
      (control) => control['title'] == title && control['kind'] == kind,
    );
    Future<void> pick(int index, Object value) async {
      bridge.pick(index, value);
      await tester.pump();
      await tester.pump();
    }

    await tester.pumpWidget(SiteApp(bridge: bridge));
    bridge.open('text');
    await tester.pump();
    await tester.pump();
    expect(state['photo'], SandboxPhoto.lake.index);
    expect(state['backdrops'], hasLength(SandboxBackdrop.values.length));
    await pick(place('Your text', 'text'), 'hi there, all of you');
    expect(text(tester).text, 'hi there, all');
    expect(controls()[place('Your text', 'text')]['value'], 'hi there, all ');
    final before = tester.state(glass);
    await pick(place(null, 'actions'), 0);
    expect(tester.state(glass), isNot(same(before)));
    await pick(place('Show', 'choice'), 2);
    expect(place('Your text', 'text'), -1);
    await pick(place('Count', 'actions'), 3);
    expect(text(tester).text, '228');
    await run(tester, 2000);
    final rect = tester.getRect(glass);
    expect(rect.left, greaterThanOrEqualTo(24));
    expect(rect.right, lessThanOrEqualTo(256));
    expect(tester.takeException(), isNull);
  });
}
