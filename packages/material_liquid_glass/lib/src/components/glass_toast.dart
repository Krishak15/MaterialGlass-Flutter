import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../model/glass_appearance.dart';
import '../motion/glass_spring.dart';
import 'shared/component_geometry.dart';
import 'shared/glass_focus.dart';
import 'shared/glass_pane.dart';
import 'shared/glass_piece.dart';

/// The edge of the screen a toast comes from.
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
  static const double expansionStiffness = 340;

  /// The look of the glass.
  static final GlassAppearance appearance = paneAppearance(height);
}

/// A toast that is on the screen, or was.
class GlassToast {
  GlassToast._();

  final Completer<void> _closed = Completer<void>();
  VoidCallback? _close;
  VoidCallback? _remove;

  void _finish() {
    if (!_closed.isCompleted) _closed.complete();
  }

  /// Done once it is gone.
  Future<void> get closed => _closed.future;

  /// Takes it away now.
  void close() {
    // Nothing of it is on the screen yet, or it is gone.
    if (_close case final close?) {
      close();
    } else {
      remove();
    }
  }

  /// Takes it away at once, without a move. A toast stays when its screen goes,
  /// so that it can be shown on the way out of one. Call this if it should not.
  void remove() => _remove?.call();
}

/// Shows a short message at an edge of the screen.
///
/// It drops in as a bead of glass, with the [icon] in it, and then widens to show
/// the message. It goes away the same way.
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
  toast._remove = () {
    toast._remove = null;
    if (_shown[overlay] == toast) _shown[overlay] = null;
    // The springs end while a frame is made, and a screen goes during one.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        entry
          ..remove()
          ..dispose();
        toast._finish();
      })
      ..scheduleFrame();
  };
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

  @override
  State<_ToastHost> createState() => _ToastHostState();
}

class _ToastHostState extends State<_ToastHost> with TickerProviderStateMixin {
  static const double _iconSize = 22;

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

  /// Whether a mouse is over it.
  bool _hovered = false;

  void _wait() {
    _timer?.cancel();
    if (_hovered) return;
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

  @override
  void dispose() {
    _timer?.cancel();
    _pull.dispose();
    widget.toast._close = null;
    widget.toast._finish();
    super.dispose();
  }

  void _drag(DragUpdateDetails details) {
    final into = _pull.value + details.delta.dy * (_top ? 1 : -1);
    _pull.jumpTo(math.min(into, 10));
  }

  void _drop(DragEndDetails details) {
    final speed = (details.primaryVelocity ?? 0) * (_top ? 1 : -1);
    if (_pull.value < -20 || speed < -300) {
      _thrown = math.max(0, -speed);
      _close();
      return;
    }
    glideTo(context, _pull, 0, GlassStandardMotion.slowSpatial);
    _wait();
  }

  /// All of it, with its shadow, is over the edge.
  Offset _away(Rect rest, Size screen) {
    final reach = widget.appearance.shadowReach;
    return Offset(
      0,
      _top ? -rest.bottom - reach : screen.height - rest.top + reach,
    );
  }

  /// How fast a finger threw it off the screen.
  double? _thrown;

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
    return GlassPane(
      open: _open,
      onClosed: widget.toast.remove,
      away: _away,
      bead: GlassToastDefaults.height,
      thrown: () => _thrown,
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
      enter: GlassSpring(damping: 0.7, stiffness: widget.stiffness),
      leave: GlassSpring(damping: 1, stiffness: 1.4 * widget.stiffness),
      child: MouseRegion(
        onEnter: (_) {
          _hovered = true;
          _hold();
        },
        onExit: (_) {
          _hovered = false;
          _wait();
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onVerticalDragDown: (_) => _hold(),
          onVerticalDragCancel: _wait,
          onVerticalDragUpdate: _drag,
          onVerticalDragEnd: _drop,
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            onDismiss: _close,
            child: LayoutBuilder(builder: _buildContent),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, BoxConstraints room) {
    final action = widget.actionLabel;
    // A long label, or a large one, would leave the message no room.
    final below =
        action != null &&
        _Action.widthOf(context, action) > 0.4 * room.maxWidth;
    final button = action == null
        ? null
        : _Unrolled(
            from: 0.7,
            child: _Action(
              label: action,
              color: widget.actionColor,
              onPressed: () {
                if (!_open) return;
                widget.onAction?.call();
                _close();
              },
            ),
          );
    final line = Padding(
      padding: EdgeInsetsDirectional.only(
        // An icon is in the middle of the bead.
        start: widget.icon == null
            ? 20
            : (GlassToastDefaults.height - _iconSize) / 2,
        end: button == null || below ? 20 : 6,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.icon case final icon?)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: IconTheme.merge(
                data: const IconThemeData(size: _iconSize),
                child: ExcludeSemantics(child: icon),
              ),
            ),
          Flexible(
            child: _Unrolled(
              from: 0.3,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                // The label has to be on the live node itself to be read out.
                child: Semantics(
                  container: true,
                  liveRegion: true,
                  child: Text(widget.message),
                ),
              ),
            ),
          ),
          if (!below) ?button,
        ],
      ),
    );
    if (!below) return line;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Flexible(child: line),
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 6, bottom: 4),
          child: button,
        ),
      ],
    );
  }
}

/// Comes up as the glass gets to it.
class _Unrolled extends StatelessWidget {
  const _Unrolled({required this.from, required this.child});

  final double from;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final unroll = PaneUnroll.of(context);
    return GlassContentFade(
      listenable: unroll,
      opacity: () => unit((unroll.value - from) / 0.3),
      child: child,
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

  static const double _padding = 14;
  static const TextStyle _style = TextStyle(fontWeight: FontWeight.w700);

  /// How wide it is on one line.
  static double widthOf(BuildContext context, String label) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: DefaultTextStyle.of(context).style.merge(_style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width + 2 * _padding;
    painter.dispose();
    return width;
  }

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
              padding: const EdgeInsets.symmetric(horizontal: _padding),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(label, style: _style.copyWith(color: color)),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
