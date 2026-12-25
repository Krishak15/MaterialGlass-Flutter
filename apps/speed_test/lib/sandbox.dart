// Opens the sandbox on its own:
//
//   flutter run --profile -t lib/sandbox.dart
import 'package:flutter/widgets.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';

import 'src/sandbox/sandbox_page.dart';
import 'src/ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await MaterialGlass.ensureInitialized();
  runApp(const SandboxApp());
}

class SandboxApp extends StatelessWidget {
  const SandboxApp({super.key});

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      title: 'Glass sandbox',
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
      home: const SandboxPage(),
    );
  }
}
