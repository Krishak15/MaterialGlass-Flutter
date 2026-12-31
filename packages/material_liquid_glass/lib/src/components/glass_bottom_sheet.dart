import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/widgets.dart';

import '../model/glass_appearance.dart';
import '../motion/glass_spring.dart';
import 'glass_popover.dart' show GlassPopoverDefaults;
import 'shared/glass_pane.dart';
import 'shared/glass_piece.dart';
import 'shared/glass_popup_route.dart';

/// The sizes and colors a bottom sheet is built from.
abstract final class GlassBottomSheetDefaults {
  /// The most a sheet is wide.
  static const double maxWidth = 560;

  /// The space between the sheet and the edges of the screen.
  static const double screenMargin = 8;

  /// The corner radius.
  static const double corner = 40;

  /// How much the backdrop is blurred behind the glass.
  static const double panelBlurRadius = 14;

  /// Over the screen behind the sheet.
  static const Color barrierColor = Color(0x3D000000);

  /// How stiff the spring is that opens and closes it.
  static const double expansionStiffness = 300;

  /// How fast a finger has to throw the sheet down to close it.
  static const double flingVelocity = 700;

  /// The look of the glass.
  static final GlassAppearance appearance = paneAppearance(96);
}

/// Shows a sheet of glass that slides up from the bottom of the screen, and that
/// a finger can drag and throw.
///
/// It is as high as what [builder] makes. With [stops], such as `[0.45, 0.9]`, it
/// rests at those shares of the screen's height instead, starts at the first,
/// and gives its content that much room, for a list to scroll in. A drag on
/// anything that doesn't scroll moves the sheet, and one below the lowest stop
/// closes it.
///
/// Returns what was given to `Navigator.pop`, or null if it was dismissed. Needs
/// a `GlassScope` around [context]. Glass components in it are painted, as in a
/// `GlassFlat`.
Future<T?> showGlassBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  required Color panelColor,
  required Color contentColor,
  required String label,
  List<double> stops = const [],
  bool dismissible = true,
  bool showHandle = true,
  String closeLabel = 'Close',
  double maxWidth = GlassBottomSheetDefaults.maxWidth,
  double corner = GlassBottomSheetDefaults.corner,
  double tintAlpha = 0.75,
  double panelBlurRadius = GlassBottomSheetDefaults.panelBlurRadius,
  Color barrierColor = GlassBottomSheetDefaults.barrierColor,
  double barrierBlur = 0,
  double expansionStiffness = GlassBottomSheetDefaults.expansionStiffness,
  GlassAppearance? appearance,
  bool useRootNavigator = true,
}) {
  assert(
    stops.every((stop) => stop > 0 && stop <= 1),
    'Stops are shares of the height, more than 0 and up to 1.',
  );
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  late final GlassPopupRoute<T> route;
  route = GlassPopupRoute<T>(
    context: context,
    dismissible: dismissible,
    closeLabel: closeLabel,
    dim: barrierColor,
    dimBlur: barrierBlur,
    builder: (context, open) => _Sheet(
      open: open,
      veil: route.veil,
      stops: [...stops]..sort(),
      dismissible: dismissible,
      showHandle: showHandle,
      label: label,
      maxWidth: maxWidth,
      corner: corner,
      tint: glassTint(panelColor, tintAlpha),
      content: contentColor,
      blurRadius: panelBlurRadius,
      stiffness: expansionStiffness,
      appearance: appearance ?? GlassBottomSheetDefaults.appearance,
      builder: builder,
    ),
  );
  return navigator.push<T>(route);
}

class _Sheet extends StatefulWidget {
  const _Sheet({
    required this.open,
    required this.veil,
    required this.stops,
    required this.dismissible,
    required this.showHandle,
    required this.label,
    required this.maxWidth,
    required this.corner,
    required this.tint,
    required this.content,
    required this.blurRadius,
    required this.stiffness,
    required this.appearance,
    required this.builder,
  });

  final bool open;

  /// Told how much of the sheet a finger has left on the screen.
  final ValueNotifier<double> veil;
  final List<double> stops;
  final bool dismissible;
  final bool showHandle;
  final String label;
  final double maxWidth;
  final double corner;
  final Color tint;
  final Color content;
  final double blurRadius;
  final double stiffness;
  final GlassAppearance appearance;
  final WidgetBuilder builder;

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> with TickerProviderStateMixin {
  static const double _margin = GlassBottomSheetDefaults.screenMargin;
  static const GlassSpring _settle = GlassSpring(damping: 0.8, stiffness: 320);

  /// The height as a share of the room, if there are stops.
  late final SpringValue _share = SpringValue.ofFinger(
    this,
    widget.stops.firstOrNull ?? 0,
  );

  /// How far a finger has pulled it down from there, in logical pixels.
  late final SpringValue _down = SpringValue.ofFinger(this);
  late final Listenable _moves = Listenable.merge([_share, _down]);

  // From the last layout.
  double _room = 1;
  double _height = 1;

  bool get _hasStops => widget.stops.isNotEmpty;

  /// How fast a finger threw it off the screen.
  double? _thrown;

  @override
  void initState() {
    super.initState();
    _down.addListener(_lift);
  }

  /// The screen lights up as the sheet leaves it.
  void _lift() =>
      widget.veil.value = 1 - 0.8 * (_down.value / _height).clamp(0.0, 1.0);

  @override
  void dispose() {
    _share.dispose();
    _down.dispose();
    super.dispose();
  }

  Rect _place(Size content, Rect room) {
    _room = math.max(1, room.height - _margin);
    _height = content.height;
    return Rect.fromLTWH(
      room.center.dx - content.width / 2,
      room.bottom - _margin - content.height + _down.value,
      content.width,
      content.height,
    );
  }

  BoxConstraints _constraints(Rect room) {
    final width = math.max(
      0.0,
      math.min(widget.maxWidth, room.width - 2 * _margin),
    );
    final most = math.max(0.0, room.height - _margin);
    if (!_hasStops) {
      return BoxConstraints(
        minWidth: width,
        maxWidth: width,
        maxHeight: most * 0.92,
      );
    }
    // It stretches a little past the highest stop.
    final height = math.max(widget.stops.first, _share.value) * most;
    return BoxConstraints.tightFor(
      width: width,
      height: math.max(0, math.min(height, most)),
    );
  }

  double _pulled = 0;
  double _from = 0;

  void _start(DragStartDetails details) {
    _pulled = 0;
    _from = _share.value * _room - _down.value;
    if (!_hasStops) _from = -_down.value;
  }

  void _update(DragUpdateDetails details) {
    _pulled += details.delta.dy;
    // How far up it would be.
    final up = _from - _pulled;
    if (!_hasStops) {
      _down.jumpTo(up > 0 ? -_give(up) : -up);
      return;
    }
    final least = widget.stops.first * _room;
    final most = widget.stops.last * _room;
    _down.jumpTo(math.max(0, least - up));
    _share.jumpTo(
      (up > most ? most + _give(up - most) : math.max(least, up)) / _room,
    );
  }

  /// A finger past the end pulls less and less.
  static double _give(double beyond) => 40 * (1 - math.exp(-beyond / 120));

  void _end(DragEndDetails details) {
    final speed = details.primaryVelocity ?? 0;
    final low = _down.value;
    // A drag also ends when the screen changes, and then there is nothing to
    // close, or something else.
    final closes =
        widget.dismissible &&
        widget.open &&
        (ModalRoute.of(context)?.isCurrent ?? true) &&
        low > 0 &&
        (speed > GlassBottomSheetDefaults.flingVelocity ||
            (speed > -100 && low + speed * 0.1 > _height * 0.4));
    if (closes) {
      _thrown = math.max(0, speed);
      Navigator.of(context).pop();
      return;
    }
    glideTo(context, _down, 0, _settle);
    if (!_hasStops) return;
    final at = _share.value - speed / _room * 0.16;
    final stop = widget.stops.reduce(
      (a, b) => (a - at).abs() <= (b - at).abs() ? a : b,
    );
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _share.jumpTo(stop);
    } else {
      _share.animateTo(stop, _settle, velocity: -speed / _room);
    }
  }

  /// For screen readers, which can't drag.
  void _step(int by) {
    final now = widget.stops.indexOf(_share.target);
    final next = (now + by).clamp(0, widget.stops.length - 1);
    glideTo(context, _share, widget.stops[next], _settle);
  }

  @override
  Widget build(BuildContext context) {
    final content = widget.builder(context);
    return GlassPane(
      open: widget.open,
      // All of it, with its shadow, is under the edge.
      away: (rest, screen) =>
          Offset(0, screen.height - rest.top + widget.appearance.shadowReach),
      thrown: () => _thrown,
      place: _place,
      room: _constraints,
      insets: screenInsets(context),
      moves: _moves,
      corner: widget.corner,
      tint: widget.tint,
      content: widget.content,
      textStyle: GlassPopoverDefaults.textStyle,
      blurRadius: widget.blurRadius,
      appearance: widget.appearance,
      enter: GlassSpring(damping: 0.84, stiffness: widget.stiffness),
      leave: GlassSpring(damping: 1, stiffness: widget.stiffness),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        dragStartBehavior: DragStartBehavior.down,
        onVerticalDragStart: _start,
        onVerticalDragUpdate: _update,
        onVerticalDragEnd: _end,
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: widget.label,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.showHandle)
                Semantics(
                  label: widget.label,
                  increasedValue: _hasStops ? '' : null,
                  decreasedValue: _hasStops ? '' : null,
                  value: _hasStops ? '' : null,
                  onIncrease: widget.stops.length > 1 ? () => _step(1) : null,
                  onDecrease: widget.stops.length > 1 ? () => _step(-1) : null,
                  child: const _Handle(),
                ),
              if (_hasStops)
                Expanded(child: content)
              else
                Flexible(child: content),
            ],
          ),
        ),
      ),
    );
  }
}

class _Handle extends StatelessWidget {
  const _Handle();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 24,
    child: Center(
      child: GlassInkBuilder(
        builder: (context, _, content, _) => DecoratedBox(
          decoration: BoxDecoration(
            color: content(DefaultTextStyle.of(context).style.color!)
                .withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(2),
          ),
          child: const SizedBox(width: 36, height: 4),
        ),
      ),
    ),
  );
}
