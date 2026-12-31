import 'package:flutter/widgets.dart';

import '../sandbox/sandbox_page.dart';
import '../ui.dart';
import 'site_bridge.dart';

/// One sandbox page at a time, for the preview on the website.
class SiteApp extends StatelessWidget {
  const SiteApp({super.key, required this.bridge});

  final SiteBridge bridge;

  /// The name of a page in an address.
  static String slug(String title) => title.toLowerCase().replaceAll(' ', '-');

  @override
  Widget build(BuildContext context) {
    return SiteScope(
      bridge: bridge,
      child: Builder(builder: _buildPage),
    );
  }

  /// A new screen for each page, so that nothing of the last one stays over it:
  /// a toast, a dialog or a sheet lies on the screen, and not on its page.
  Widget _buildPage(BuildContext context) => WidgetsApp(
        key: ValueKey(SiteScope.maybeOf(context)!.page),
        // No title, which would replace that of the web page.
        color: kAccent,
        debugShowCheckedModeBanner: false,
        textStyle: kBody,
        pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder builder) =>
            PageRouteBuilder<T>(
          settings: settings,
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (context, animation, secondary) => builder(context),
        ),
        home: const _CurrentPage(),
      );
}

class _CurrentPage extends StatelessWidget {
  const _CurrentPage();

  @override
  Widget build(BuildContext context) {
    final current = SiteScope.maybeOf(context)!.page;
    for (final (title, _, page) in SandboxPage.pages) {
      if (SiteApp.slug(title) == current) {
        return KeyedSubtree(key: ValueKey(current), child: page);
      }
    }
    return const SizedBox();
  }
}
