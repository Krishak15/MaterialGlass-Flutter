import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../model/glass_appearance.dart';
import '../motion/glass_spring.dart';
import 'shared/glass_pane.dart';
import 'shared/glass_piece.dart';
import 'shared/glass_popup_route.dart';
import 'shared/panel_button.dart';

/// The colors of a dialog. Its [panel] tints the glass, the rest is painted on
/// it.
@immutable
class GlassDialogColors {
  /// Creates a set of dialog colors.
  const GlassDialogColors({
    required this.panel,
    required this.panelContent,
    required this.action,
    required this.actionContent,
    this.destructive = const Color(0xFFBA1A1A),
    this.destructiveContent = const Color(0xFFFFFFFF),
  });

  /// Tints the glass.
  final Color panel;

  /// The icon, the title, the text, and the labels of plain actions.
  final Color panelContent;

  /// The main action.
  final Color action;

  /// The label of the main action.
  final Color actionContent;

  /// An action that can't be undone.
  final Color destructive;

  /// The label of an action that can't be undone.
  final Color destructiveContent;
}

/// What an action of a dialog is for, which sets its color.
enum GlassDialogActionKind {
  /// Any other action, such as Cancel.
  plain,

  /// What people most likely want to do.
  main,

  /// Something that can't be undone.
  destructive,
}

/// A button at the bottom of a dialog. It closes the dialog.
@immutable
class GlassDialogAction<T> {
  /// Creates an action that answers with [value].
  const GlassDialogAction({
    required this.label,
    this.value,
    this.onPressed,
    this.kind = GlassDialogActionKind.plain,
  });

  /// What it says on the button.
  final String label;

  /// What `showGlassDialog` returns.
  final T? value;

  /// Called for a tap, before the dialog closes.
  final VoidCallback? onPressed;

  /// What it is for.
  final GlassDialogActionKind kind;
}

/// The sizes and colors a dialog is built from.
abstract final class GlassDialogDefaults {
  /// The most a dialog is wide.
  static const double maxWidth = 320;

  /// The least space between the dialog and the edges of the screen.
  static const double screenMargin = 24;

  /// The corner radius.
  static const double corner = 40;

  /// How much the backdrop is blurred behind the glass.
  static const double panelBlurRadius = 14;

  /// Over the screen behind the dialog.
  static const Color barrierColor = Color(0x52000000);

  /// How much the screen behind the dialog is blurred.
  static const double barrierBlur = 4;

  /// How large the dialog is when it starts to come up, as a share of its size.
  static const double startScale = 0.82;

  /// How stiff the spring is that opens and closes it.
  static const double expansionStiffness = 320;

  /// The style of the title, without a color.
  static const TextStyle titleStyle = TextStyle(
    fontSize: 22,
    height: 28 / 22,
    fontWeight: FontWeight.w500,
    decoration: TextDecoration.none,
  );

  /// The style of the text, without a color.
  static const TextStyle textStyle = TextStyle(
    fontSize: 16,
    height: 23 / 16,
    letterSpacing: 0.2,
    fontWeight: FontWeight.w400,
    decoration: TextDecoration.none,
  );

  /// The look of the glass.
  static final GlassAppearance appearance = paneAppearance(96);
}

/// Shows a dialog on one pane of glass, over a screen that blurs and dims.
///
/// The glass comes up in the middle of the screen: it bends what is behind it
/// more and more, takes on its color and grows to its size with a small bounce.
/// Without an [icon], its text lines up at the start.
///
/// Returns the `value` of the action that closed it, or what was given to
/// `Navigator.pop`. Null if it was dismissed.
///
/// Needs a `GlassScope` around [context]. The buttons on it are painted, so it
/// costs as much as one piece of glass.
Future<T?> showGlassDialog<T>({
  required BuildContext context,
  required GlassDialogColors colors,
  String? title,
  String? message,
  Widget? icon,
  Widget? content,
  List<GlassDialogAction<T>> actions = const [],
  bool dismissible = true,
  String closeLabel = 'Close',
  double maxWidth = GlassDialogDefaults.maxWidth,
  double corner = GlassDialogDefaults.corner,
  double tintAlpha = 0.75,
  double panelBlurRadius = GlassDialogDefaults.panelBlurRadius,
  Color barrierColor = GlassDialogDefaults.barrierColor,
  double barrierBlur = GlassDialogDefaults.barrierBlur,
  double expansionStiffness = GlassDialogDefaults.expansionStiffness,
  GlassAppearance? appearance,
  bool useRootNavigator = true,
}) {
  assert(
    title != null || message != null || content != null,
    'Give the dialog a title, a message or content.',
  );
  assert(
    dismissible || actions.isNotEmpty || content != null,
    'Nothing could close this dialog. Give it an action or make it dismissible.',
  );
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  return navigator.push<T>(
    GlassPopupRoute<T>(
      context: context,
      dismissible: dismissible,
      closeLabel: closeLabel,
      dim: barrierColor,
      dimBlur: barrierBlur,
      builder: (context, open) => GlassPane(
        open: open,
        appearsBy: () => 0.85,
        awayScale: GlassDialogDefaults.startScale,
        place: (content, room) => Rect.fromCenter(
          center: room.center,
          width: content.width,
          height: content.height,
        ),
        room: (room) {
          const margin = 2 * GlassDialogDefaults.screenMargin;
          return BoxConstraints(
            minWidth: math.max(0, math.min(maxWidth, room.width - margin)),
            maxWidth: math.max(0, math.min(maxWidth, room.width - margin)),
            maxHeight: math.max(0, room.height - margin),
          );
        },
        insets: screenInsets(context),
        corner: corner,
        tint: glassTint(colors.panel, tintAlpha),
        content: colors.panelContent,
        textStyle: GlassDialogDefaults.textStyle,
        blurRadius: panelBlurRadius,
        appearance: appearance ?? GlassDialogDefaults.appearance,
        enter: GlassSpring(damping: 0.62, stiffness: expansionStiffness),
        leave: GlassSpring(damping: 1, stiffness: 1.6 * expansionStiffness),
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: title ?? message,
          child: _DialogContent<T>(
            title: title,
            message: message,
            icon: icon,
            content: content,
            actions: actions,
            colors: colors,
          ),
        ),
      ),
    ),
  );
}

class _DialogContent<T> extends StatelessWidget {
  const _DialogContent({
    required this.title,
    required this.message,
    required this.icon,
    required this.content,
    required this.actions,
    required this.colors,
  });

  final String? title;
  final String? message;
  final Widget? icon;
  final Widget? content;
  final List<GlassDialogAction<T>> actions;
  final GlassDialogColors colors;

  static const double _gap = 8;

  /// Around an icon in the middle, or from the start as text is read.
  TextAlign get _align => icon == null ? TextAlign.start : TextAlign.center;

  /// Whether the labels fit next to each other.
  bool _fits(BuildContext context, double width) {
    if (actions.length > 2) return false;
    final room = (width - _gap * (actions.length - 1)) / actions.length;
    for (final action in actions) {
      final painter = TextPainter(
        text: TextSpan(
          text: action.label,
          style: DefaultTextStyle.of(context).style.merge(PanelButton.style),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final needed = painter.width + 2 * PanelButton.padding;
      painter.dispose();
      if (needed > room) return false;
    }
    return true;
  }

  Widget _button(BuildContext context, GlassDialogAction<T> action) =>
      PanelButton(
        label: action.label,
        fill: switch (action.kind) {
          GlassDialogActionKind.plain => null,
          GlassDialogActionKind.main => colors.action,
          GlassDialogActionKind.destructive => colors.destructive,
        },
        content: switch (action.kind) {
          GlassDialogActionKind.plain => null,
          GlassDialogActionKind.main => colors.actionContent,
          GlassDialogActionKind.destructive => colors.destructiveContent,
        },
        onPressed: () {
          final route = ModalRoute.of(context);
          // A second tap while it closes would close what is under it.
          if (route != null && !route.isCurrent) return;
          action.onPressed?.call();
          if (context.mounted && (route?.isCurrent ?? true)) {
            Navigator.of(context).pop(action.value);
          }
        },
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              primary: false,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  if (icon case final icon?)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Center(
                        child: IconTheme.merge(
                          data: const IconThemeData(size: 32),
                          child: icon,
                        ),
                      ),
                    ),
                  if (title case final title?)
                    Text(
                      title,
                      textAlign: _align,
                      style: GlassDialogDefaults.titleStyle,
                    ),
                  if (message case final message?)
                    Text(message, textAlign: _align),
                  ?content,
                ],
              ),
            ),
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final row = _fits(context, constraints.maxWidth);
                final buttons = [
                  // The last one is the main one, which a thumb finds first.
                  for (final action in row ? actions : actions.reversed)
                    _button(context, action),
                ];
                return row
                    ? Row(
                        spacing: _gap,
                        children: [
                          for (final button in buttons) Expanded(child: button),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: _gap,
                        children: buttons,
                      );
              },
            ),
          ],
        ],
      ),
    );
  }
}
