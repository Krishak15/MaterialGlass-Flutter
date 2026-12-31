import 'package:flutter/widgets.dart';

import 'component_pages.dart';
import 'overlay_pages.dart';
import 'palette.dart';
import 'progressive_blur_page.dart';

/// Every component, one page each, and one with them all.
class SandboxPage extends StatelessWidget {
  const SandboxPage({super.key});

  static const List<(String, String, Widget)> pages = [
    ('Icon button', 'Grows and squares off when pressed', IconButtonPage()),
    ('Button group', 'Neighbors make room for a press', ButtonGroupPage()),
    ('Split button', 'An action and a toggle, side by side', SplitButtonPage()),
    (
      'Floating toolbar',
      'A FAB that melts out of the pill',
      FloatingToolbarPage(),
    ),
    ('FAB menu', 'Actions that bead out of a FAB', FabMenuPage()),
    ('Popover', 'A panel that grows out of a button', PopoverPage()),
    ('Menu', 'Rows of actions in a popover', MenuPage()),
    ('Dialog', 'A question that comes up in the middle', DialogPage()),
    ('Bottom sheet', 'A pane to drag up and throw down', BottomSheetPage()),
    ('Toast', 'A bead that widens to a message', ToastPage()),
    ('Tool panel', 'Tools that slide up from behind a bar', ToolPanelPage()),
    ('Radial menu', 'Hold a picture for actions around it', RadialMenuPage()),
    (
      'Media controls',
      'Side buttons that shoot out of play',
      MediaControlsPage(),
    ),
    ('Magnet', 'Neighbors that pull and melt together', MagnetPage()),
    ('Button', 'A label, with or without an icon', ButtonPage()),
    ('Switch', 'The thumb stretches across', SwitchPage()),
    (
      'Segmented button',
      'One choice, with a mark that slides',
      SegmentedButtonPage(),
    ),
    ('Slider', 'Melts together while you hold it', SliderPage()),
    ('Search bar', 'A field that pours out of a button', SearchBarPage()),
    ('Morph', 'One button that splits into a row', MorphPage()),
    (
      'Navigation bar',
      'A lens that slides between the parts of an app',
      NavigationBarPage(),
    ),
    (
      'Petal wheel',
      'Petals to choose from, on a wheel that turns',
      PetalWheelPage(),
    ),
    (
      'Progressive blur',
      'Edges that blur away under the bars',
      ProgressiveBlurPage(),
    ),
    ('Clear glass', 'Glass without a color of its own', ClearGlassPage()),
    ('All together', 'Most of them on one screen', LineupPage()),
  ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: SandboxSettings.instance,
      builder: (context, _) {
        final palette = SandboxSettings.instance.palette;
        return ColoredBox(
          color: palette.surface,
          child: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  'Glass sandbox',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w600,
                    color: palette.onSurface,
                  ),
                ),
                const SizedBox(height: 20),
                for (final (title, detail, page) in pages)
                  _PageRow(
                    title: title,
                    detail: detail,
                    page: page,
                    palette: palette,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _PageRow extends StatelessWidget {
  const _PageRow({
    required this.title,
    required this.detail,
    required this.page,
    required this.palette,
  });

  final String title;
  final String detail;
  final Widget page;
  final SandboxPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).push(
              PageRouteBuilder<void>(
                transitionDuration: Duration.zero,
                reverseTransitionDuration: Duration.zero,
                pageBuilder: (context, animation, secondary) => page,
              ),
            ),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: palette.surfaceHigh,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: palette.onSurface,
                    ),
                  ),
                  Text(
                    detail,
                    style: TextStyle(
                      fontSize: 14,
                      color: palette.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
