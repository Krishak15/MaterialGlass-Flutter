import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../model/glass_appearance.dart';
import '../motion/glass_spring.dart';
import 'glass_sizes.dart';
import 'shared/glass_flow.dart';
import 'shared/glass_focus.dart';
import 'shared/glass_piece.dart';

/// The edge of the screen a toast drops out of.
enum GlassToastSide {
  /// Under the status bar.
  top,

  /// Over the home indicator, or a bar with `margin`.
  bottom,
}

/// The sizes and timing a toast is built from.
abstract final class GlassToastDefaults {
  /// How long it stays.
  static const Duration duration = Duration(seconds: 4);

  /// The most a toast is wide.
  static const double maxWidth = 420;

  /// The space between the toast and the edges of the screen.
  static const double margin = 12;

  /// The least height.
  static const double height = 52;

  /// The corner radius.
  static const double corner = 26;

  /// How much the backdrop is blurred behind the glass.
  static const double panelBlurRadius = 10;

  /// How stiff the spring is that brings it in and takes it away.
  static const double expansionStiffness = 240;

  /// The look of the glass.
  static final GlassAppearance appearance = kGlassButtonAppearance.sizedFor(
    height,
  );
}

/// A toast that is on the screen, or was.
class GlassToast {
  GlassToast._();

  final Completer<void> _closed = Completer<void>();
  VoidCallback? _close;

  /// Done once it is gone.
  Future<void> get closed => _closed.future;

  /// Takes it away now.
  void close() => _close?.call();
}

/// Drops a short message out of the edge of the screen.
///
/// It goes away by itself after [duration], or when it is swiped back. A mouse
/// over it or a finger on it makes it wait. One with an [actionLabel] stays until
/// it is closed for people who use a screen reader. A new toast takes the place
/// of the one that is there.
///
/// It lies on the [Overlay] and takes no touches outside its glass. Needs a
/// `GlassScope` around [context].
GlassToast showGlassToast({
  required BuildContext context,
  required String message,
  required Color panelColor,
  required Color contentColor,
  Widget? icon,
  String? actionLabel,
  VoidCallback? onAction,
  Color? actionColor,
  GlassToastSide side = GlassToastSide.top,
  double margin = GlassToastDefaults.margin,
  Duration duration = GlassToastDefaults.duration,
  double tintAlpha = 0.75,
  double panelBlurRadius = GlassToastDefaults.panelBlurRadius,
  double expansionStiffness = GlassToastDefaults.expansionStiffness,
  GlassAppearance? appearance,
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  _shown[overlay]?.close();
  final toast = GlassToast._();
  _shown[overlay] = toast;
  final around = glassSurroundings(context);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => around(
      _ToastHost(
        toast: toast,
        message: message,
        icon: icon,
        actionLabel: actionLabel,
        onAction: onAction,
        actionColor: actionColor,
        side: side,
        margin: margin,
        duration: duration,
        tint: glassTint(panelColor, tintAlpha),
        content: contentColor,
        blurRadius: panelBlurRadius,
        stiffness: expansionStiffness,
        appearance: appearance ?? GlassToastDefaults.appearance,
        onGone: () {
          if (_shown[overlay] == toast) _shown[overlay] = null;
          entry
            ..remove()
            ..dispose();
        },
      ),
    ),
  );
  overlay.insert(entry);
  return toast;
}

final Expando<GlassToast> _shown = Expando<GlassToast>('GlassToast');

class _ToastHost extends StatefulWidget {
  const _ToastHost({
    required this.toast,
    required this.message,
    required this.icon,
    required this.actionLabel,
    required this.onAction,
    required this.actionColor,
    required this.side,
    required this.margin,
    required this.duration,
    required this.tint,
    required this.content,
    required this.blurRadius,
    required this.stiffness,
    required this.appearance,
    required this.onGone,
  });

  final GlassToast toast;
  final String message;
  final Widget? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color? actionColor;
  final GlassToastSide side;
  final double margin;
  final Duration duration;
  final Color tint;
  final Color content;
  final double blurRadius;
  final double stiffness;
  final GlassAppearance appearance;
  final VoidCallback onGone;

  @override
  State<_ToastHost> createState() => _ToastHostState();
}

class _ToastHostState extends State<_ToastHost> with TickerProviderStateMixin {
  bool _open = true;
  Timer? _timer;

  /// How far a finger has pulled it into the screen. Less than 0 is out.
  late final SpringValue _pull = SpringValue.ofFinger(this);

  bool get _top => widget.side == GlassToastSide.top;

  @override
  void initState() {
    super.initState();
    widget.toast._close = _close;
  }

  bool _timed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_timed) return;
    _timed = true;
    _wait();
  }

  void _wait() {
    _timer?.cancel();
    final stays =
        widget.actionLabel != null &&
        (MediaQuery.maybeAccessibleNavigationOf(context) ?? false);
    if (!stays && _open) _timer = Timer(widget.duration, _close);
  }

  void _hold() => _timer?.cancel();

  void _close() {
    _timer?.cancel();
    if (mounted && _open) setState(() => _open = false);
  }

  void _gone() {
    // The springs end while a frame is made.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onGone();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pull.dispose();
    widget.toast._close = null;
    if (!widget.toast._closed.isCompleted) widget.toast._closed.complete();
    super.dispose();
  }

  void _drag(DragUpdateDetails details) {
    final into = _pull.value + details.delta.dy * (_top ? 1 : -1);
    _pull.jumpTo(math.min(into, 10));
  }

  void _drop(DragEndDetails details) {
    final speed = (details.primaryVelocity ?? 0) * (_top ? 1 : -1);
    if (_pull.value < -20 || speed < -300) {
      _close();
      return;
    }
    glideTo(context, _pull, 0, GlassStandardMotion.slowSpatial);
    _wait();
  }

  Rect _from(Rect room) {
    final insets = screenInsets(context);
    const height = GlassToastDefaults.height;
    // All of it is off the screen, so nothing of it stays behind.
    return Rect.fromLTWH(
      room.center.dx - height,
      _top
          ? room.top - insets.top - height - 14
          : room.bottom + insets.bottom + 14,
      2 * height,
      height,
    );
  }

  Rect _place(Size content, Rect room) => Rect.fromLTWH(
    room.center.dx - content.width / 2,
    _top
        ? room.top + widget.margin + _pull.value
        : room.bottom - widget.margin - content.height - _pull.value,
    content.width,
    content.height,
  );

  @override
  Widget build(BuildContext context) {
    return GlassFlow(
      open: _open,
      onClosed: _gone,
      neck: true,
      from: _from,
      place: _place,
      room: (room) => BoxConstraints(
        minHeight: GlassToastDefaults.height,
        maxWidth: math.max(
          0,
          math.min(
            GlassToastDefaults.maxWidth,
            room.width - 2 * GlassToastDefaults.margin,
          ),
        ),
        maxHeight: math.max(GlassToastDefaults.height, room.height / 2),
      ),
      insets: screenInsets(context),
      anchor: _top ? Alignment.topCenter : Alignment.bottomCenter,
      moves: _pull,
      corner: GlassToastDefaults.corner,
      tint: widget.tint,
      content: widget.content,
      textStyle: const TextStyle(
        fontSize: 15,
        height: 20 / 15,
        letterSpacing: 0.1,
        fontWeight: FontWeight.w500,
        decoration: TextDecoration.none,
      ),
      blurRadius: widget.blurRadius,
      appearance: widget.appearance,
      stiffness: widget.stiffness,
      damping: 0.66,
      travelMergeRadius: 72,
      child: MouseRegion(
        onEnter: (_) => _hold(),
        onExit: (_) => _wait(),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onVerticalDragDown: (_) => _hold(),
          onVerticalDragCancel: _wait,
          onVerticalDragUpdate: _drag,
          onVerticalDragEnd: _drop,
          child: Semantics(
            liveRegion: true,
            container: true,
            explicitChildNodes: true,
            onDismiss: _close,
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                start: 20,
                end: widget.actionLabel == null ? 20 : 6,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.icon case final icon?)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 12),
                      child: IconTheme.merge(
                        data: const IconThemeData(size: 22),
                        child: ExcludeSemantics(child: icon),
                      ),
                    ),
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(widget.message),
                    ),
                  ),
                  if (widget.actionLabel case final label?)
                    _Action(
                      label: label,
                      color: widget.actionColor,
                      onPressed: () {
                        if (!_open) return;
                        widget.onAction?.call();
                        _close();
                      },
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

class _Action extends StatelessWidget {
  const _Action({
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final Color? color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics.fromProperties(
      properties: const SemanticsProperties(button: true),
      child: GlassFocusable(
        onActivate: onPressed,
        outset: -3,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(color: color, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
