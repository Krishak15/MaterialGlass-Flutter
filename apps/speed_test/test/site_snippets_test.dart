import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:speed_test/src/sandbox/sandbox_page.dart';
import 'package:speed_test/src/site/site_app.dart';

import 'site_snippets.dart';

void main() {
  for (final (title, _, _) in SandboxPage.pages) {
    final page = SiteApp.slug(title);
    // It shows several components, which have pages of their own.
    if (page == 'all-together' || page == 'clear-glass') continue;
    testWidgets('the code sample for $page runs', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: SiteSnippets(page))),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    });
  }
}
