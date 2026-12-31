import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';
import 'package:speed_test/src/sandbox/overlay_pages.dart';
import 'package:speed_test/src/sandbox/palette.dart';
import 'package:speed_test/src/sandbox/sandbox_backdrops.dart';
import 'package:speed_test/src/sandbox/sandbox_page.dart';
import 'package:speed_test/src/site/site_app.dart';
import 'package:speed_test/src/site/site_bridge.dart';

void main() {
  late Map<String, Object?> state;
  late SiteBridge bridge;

  setUp(() {
    state = {};
    bridge = SiteBridge(
      (json) => state = jsonDecode(json) as Map<String, Object?>,
    );
  });
  tearDown(() {
    bridge.dispose();
    SandboxSettings.instance
      ..dark = false
      ..seed = 0
      ..photo = SandboxPhoto.peaks
      ..material = null;
  });

  List<Map<String, Object?>> controls(String group) =>
      (state[group]! as List).cast<Map<String, Object?>>();

  testWidgets('every page shows without its sheet, and sends its settings', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(700, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(SiteApp(bridge: bridge));
    for (final (title, _, _) in SandboxPage.pages) {
      bridge.open(SiteApp.slug(title));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: title);
      expect(state['page'], SiteApp.slug(title));
      expect(controls('glass'), isNotEmpty, reason: title);
      expect(find.text('Settings').hitTestable(), findsNothing, reason: title);

      // Every setting takes every kind of value it says it does.
      List<Map<String, Object?>> all() => [
        ...controls('component'),
        ...controls('glass'),
      ];
      // One can bring others along.
      for (var i = 0; i < all().length; i++) {
        final control = all()[i];
        switch (control['kind']) {
          case 'choice':
            bridge.pick(i, (control['options']! as List).length - 1);
          case 'switch':
            bridge.pick(i, !(control['value']! as bool));
          case 'slider':
            bridge.pick(i, control['max']!);
        }
        await tester.pump();
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$title $control');
      }
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('a pick changes the component and comes back', (tester) async {
    await tester.pumpWidget(SiteApp(bridge: bridge));
    bridge.open('button');
    await tester.pump();
    await tester.pump();
    // The material comes first.
    final size = controls('component')[1];
    expect(size['title'], 'Size');
    expect(tester.getSize(find.byType(GlassButton)).height, 56);
    bridge.pick(1, 3);
    await tester.pump();
    await tester.pump();
    expect(tester.getSize(find.byType(GlassButton)).height, 96);
    expect(controls('component')[1]['value'], 3);
  });

  testWidgets('a material stays from page to page', (tester) async {
    await tester.pumpWidget(SiteApp(bridge: bridge));
    Future<Object?> materialOf(String page) async {
      bridge.open(page);
      await tester.pump();
      await tester.pump();
      return controls('component').first['value'];
    }

    expect(await materialOf('button'), GlassMaterial.tinted.index);
    // Best seen in clear glass.
    expect(await materialOf('clear-glass'), GlassMaterial.clear.index);
    bridge.pick(0, GlassMaterial.frosted.index);
    await tester.pump();
    expect(await materialOf('button'), GlassMaterial.frosted.index);
  });

  testWidgets('photos show up with the photo backdrop only', (tester) async {
    await tester.pumpWidget(SiteApp(bridge: bridge));
    bridge.open('button');
    await tester.pump();
    await tester.pump();
    expect(state['photos'], hasLength(SandboxPhoto.values.length));
    bridge.setBackdrop(SandboxBackdrop.dots.index);
    await tester.pump();
    await tester.pump();
    expect(state['photos'], isEmpty);
    bridge.setBackdrop(SandboxBackdrop.photo.index);
    await tester.pump();
    await tester.pump();
    expect(state['photos'], hasLength(SandboxPhoto.values.length));
    expect(state['photo'], SandboxPhoto.peaks.index);
    SandboxSettings.instance.dark = true;
    await tester.pump();
    await tester.pump();
    expect(state['photo'], SandboxPhoto.peaks.index);
    SandboxSettings.instance.photo = SandboxPhoto.lake;
    SandboxSettings.instance.dark = false;
    await tester.pump();
    await tester.pump();
    expect(state['photo'], SandboxPhoto.lake.index);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the look can be reset', (tester) async {
    await tester.pumpWidget(SiteApp(bridge: bridge));
    bridge.open('button');
    await tester.pump();
    await tester.pump();
    expect(state['canReset'], isFalse);
    final all = [...controls('component'), ...controls('glass')];
    final tint = all.indexWhere((control) => control['title'] == 'Tint');
    bridge.pick(tint, 0.1);
    await tester.pump();
    await tester.pump();
    expect(state['canReset'], isTrue);
    bridge.reset();
    await tester.pump();
    await tester.pump();
    expect(state['canReset'], isFalse);
  });

  testWidgets('it says when the colors or the backdrop change', (tester) async {
    await tester.pumpWidget(SiteApp(bridge: bridge));
    bridge.open('switch');
    await tester.pump();
    await tester.pump();
    SandboxSettings.instance.dark = true;
    bridge.setBackdrop(2);
    await tester.pump();
    await tester.pump();
    expect(state['dark'], isTrue);
    expect(state['backdrop'], 2);
    expect((state['seeds']! as List).first, startsWith('#'));
    // The radial menu lifts a picture, so it brings its own backdrop.
    bridge.open('radial-menu');
    await tester.pump();
    await tester.pump();
    expect(state['backdrops'], isEmpty);
  });

  testWidgets('a page that is not there shows nothing', (tester) async {
    await tester.pumpWidget(SiteApp(bridge: bridge));
    bridge.open('nothing');
    await tester.pump();
    expect(tester.takeException(), isNull);
    bridge.pick(99, true);
  });

  // A toast, a dialog and a sheet lie on the screen, and not on their page.
  testWidgets('nothing of a page stays over the next one', (tester) async {
    await tester.pumpWidget(SiteApp(bridge: bridge));
    for (final (page, button, shown) in const [
      ('toast', 'Save', 'Saved to your library'),
      ('dialog', 'Remove', 'Remove from Saved?'),
      ('bottom-sheet', 'Up next', 'Low Tide'),
    ]) {
      bridge.open(page);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text(button));
      await tester.pump();
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.text(shown), findsOneWidget, reason: page);
      bridge.open('tool-panel');
      await tester.pump();
      await tester.pump();
      expect(find.text(shown), findsNothing, reason: page);
      expect(find.text('Brightness'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a toast goes along with its page in the app', (tester) async {
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: const Text('Home'),
      ),
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      PageRouteBuilder<void>(pageBuilder: (_, _, _) => const ToastPage()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Saved to your library'), findsOneWidget);
    navigator.pop();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('Saved to your library'), findsNothing);
    expect(find.text('Home'), findsOneWidget);
  });
}
