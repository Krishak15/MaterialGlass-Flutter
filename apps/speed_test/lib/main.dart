import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';

import 'src/look_page.dart';
import 'src/plan.dart';
import 'src/sandbox/sandbox_page.dart';
import 'src/speed_test_page.dart';
import 'src/ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Off with --dart-define=WARM_UP=false, to see what it saves.
  if (const bool.fromEnvironment('WARM_UP', defaultValue: true)) {
    await MaterialGlass.ensureInitialized();
  }
  runApp(const SpeedTestApp());
}

class SpeedTestApp extends StatelessWidget {
  const SpeedTestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      title: 'Glass speed test',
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
      home: const HomePage(),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (context, animation, secondary) => page,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: kPaper,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Glass speed test',
              style: kBody.copyWith(fontSize: 26, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            if (kDebugMode)
              Text(
                'This is a debug build, so its numbers mean nothing. '
                'Run it again with --profile.',
                style: kBody.copyWith(color: const Color(0xFFB3261E)),
              ),
            const SizedBox(height: 16),
            PlainButton(
              '1. Check the alignment',
              onTap: () => _open(context, const AlignmentPage()),
            ),
            const SizedBox(height: 12),
            PlainButton(
              '2. Try the glass',
              onTap: () => _open(context, const LookPage()),
            ),
            const SizedBox(height: 12),
            PlainButton(
              '3. Run the speed test (${kTotal.inSeconds} seconds)',
              onTap: () => _open(context, const SpeedTestPage()),
            ),
            const SizedBox(height: 12),
            PlainButton(
              '4. Open the sandbox',
              onTap: () => _open(context, const SandboxPage()),
            ),
            const SizedBox(height: 16),
            const Text(
              'Leave the phone alone while the speed test runs. '
              'Use the back gesture to leave a page.',
              style: kBody,
            ),
          ],
        ),
      ),
    );
  }
}
