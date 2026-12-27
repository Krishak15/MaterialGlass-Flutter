import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../model/glass_appearance.dart';
import '../model/glass_shape.dart';
import '../model/glass_style.dart';
import '../motion/glass_press.dart';
import '../motion/glass_spring.dart';
import '../motion/press_shape.dart';
import '../widgets/glass_group.dart';
import '../widgets/glass_ink.dart';
import 'shared/component_geometry.dart';
import 'shared/glass_focus.dart';
import 'shared/glass_piece.dart';
import 'shared/text_growth.dart';

/// One place a [GlassNavigationBar] goes to.
@immutable
class GlassNavigationItem {
  /// Creates a destination.
  const GlassNavigationItem({
    required this.icon,
    required this.label,
    this.selectedIcon,
  });

  /// The icon. It takes its color and size from the bar.
  final Widget icon;

  /// The icon while it is chosen, such as a filled one. [icon] if not given.
  final Widget? selectedIcon;

  /// The name under the icon, and for a screen reader.
  final String label;
}

/// A round button beside a [GlassNavigationBar], such as for search.
@immutable
class GlassNavigationAction {
  /// Creates a button.
  const GlassNavigationAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  /// The icon.
  final Widget icon;

  /// What a screen reader says for the button.
  final String label;

  /// Called when the button is tapped.
  final VoidCallback onPressed;
}

/// The colors of a [GlassNavigationBar].
@immutable
class GlassNavigationBarColors {
  /// Creates a set of colors.
  const GlassNavigationBarColors({
    required this.container,
    required this.content,
    required this.indicator,
    required this.selectedContent,
  });

  /// Tints the bar and the button beside it.
  final Color container;

  /// The icons and names.
  final Color content;

  /// The mark under the chosen item.
  final Color indicator;

  /// The icon and the name of the chosen item.
  final Color selectedContent;
}

/// The sizes and timing a [GlassNavigationBar] is built from.
abstract final class GlassNavigationBarDefaults {
  /// The height of the bar with text at its normal size.
  static const double height = 64;

  /// The space between the edge of the bar and the mark.
  static const double inset = 4;

  /// The space between the bar and the button beside it.
  static const double gap = 10;

  /// The size of the icons.
  static const double iconSize = 24;

  /// The most an item is wide.
  static const double maxItemWidth = 112;

  /// How much the lens grows past the mark on every side.
  static const double lensGrowth = 7;

  /// How much larger things look in the lens.
  static const double magnification = 1.14;

  /// The style of the names, without a color.
  static const TextStyle labelStyle = TextStyle(
    fontSize: 12,
    height: 16 / 12,
    letterSpacing: 0.5,
    fontWeight: FontWeight.w500,
    decoration: TextDecoration.none,
  );

  /// Has the lens follow a finger.
  static const GlassSpring follow = GlassSpring(damping: 0.9, stiffness: 900);

  /// Takes the lens to the item it was let go near.
  static const GlassSpring settle = GlassSpring(damping: 0.78, stiffness: 300);

  /// Turns the mark into a lens, and back.
  static const GlassSpring lift = GlassSpring(damping: 0.8, stiffness: 420);

  /// Folds the bar up, and opens it.
  static const GlassSpring fold = GlassSpring(damping: 0.82, stiffness: 260);

  /// The look of the lens.
  static const GlassAppearance lensAppearance = GlassAppearance(
    bevelWidth: 14,
    extrusion: 8,
    strength: 90,
    aberration: 40,
    blurRadius: 0,
    rimStrength: 1.2,
    rimFloor: 0.3,
    rimFalloff: 1.4,
    shadowColor: Color(0x33000000),
    shadowBlur: 10,
    shadowOffset: Offset(0, 3),
  );
}

/// A floating glass bar at the bottom of a screen, to go between its parts.
///
/// Tap an item, or put a finger down and slide: the mark rises into a clear
/// lens that follows the finger, stretches with its speed and shows the chosen
/// color in it. Let go and it falls on the nearest item.
///
/// Set [minimized] to fold it to a circle with the current item, such as while
/// the user scrolls down. It is as wide as its parent lets it, up to
/// [GlassNavigationBarDefaults.maxItemWidth] for each item.
class GlassNavigationBar extends StatefulWidget {
  /// Creates a bar. The caller keeps [selectedIndex] and changes it in
  /// [onSelected].
  const GlassNavigationBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.colors,
    this.action,
    this.showLabels = true,
    this.minimized = false,
    this.onMinimizedChanged,
    this.expandLabel = 'Show navigation',
    this.tintAlpha = 0.75,
    this.appearance,
    this.lensAppearance = GlassNavigationBarDefaults.lensAppearance,
    this.magnification = GlassNavigationBarDefaults.magnification,
  }) : assert(items.length >= 2, 'A navigation bar needs two items or more.');

  /// The places to go, from start to end. Three to five work best.
  final List<GlassNavigationItem> items;

  /// The place in [items] of the current one.
  final int selectedIndex;

  /// Called when another item is tapped or slid onto. Also called with the
  /// current one when it is tapped again, such as to scroll to the top.
  ///
  /// Null turns the bar off.
  final ValueChanged<int>? onSelected;

  /// The colors of the glass, the mark and the content.
  final GlassNavigationBarColors colors;

  /// A button beside the bar.
  final GlassNavigationAction? action;

  /// Whether the names are under the icons. A screen reader says them anyway.
  final bool showLabels;

  /// Whether the bar is folded to a circle.
  final bool minimized;

  /// Called with false when the folded bar is tapped.
  final ValueChanged<bool>? onMinimizedChanged;

  /// What a screen reader says for the folded bar, after the current item.
  final String expandLabel;

  /// The strength of the glass's tint, from 0 (clear) to 1 (solid).
  final double tintAlpha;

  /// The look of the glass. The component's own default if not given.
  final GlassAppearance? appearance;

  /// The look of the lens.
  final GlassAppearance lensAppearance;

  /// How much larger things look in the lens. 1 is as they are.
  final double magnification;

  @override
  State<GlassNavigationBar> createState() => _GlassNavigationBarState();
}

class _GlassNavigationBarState extends State<GlassNavigationBar>
    with TickerProviderStateMixin {
  /// Where the lens is, counted in items.
  late final SpringValue _at = SpringValue(
    this,
    widget.selectedIndex.toDouble(),
  )..addListener(_land);

  /// 0 = a mark, 1 = a lens.
  late final SpringValue _lift = SpringValue(this);

  /// How fast it goes, on a spring of its own, so it wobbles after a stop.
  late final SpringValue _stretch = SpringValue(this);

  /// 1 = folded.
  late final SpringValue _fold = SpringValue(this, widget.minimized ? 1 : 0);
  late final GlassPress _press = GlassPress(this);
  late final Listenable _motion = Listenable.merge([
    _at,
    _lift,
    _stretch,
    _fold,
    _press.listenable,
  ]);

  bool _held = false;
  double _width = 0;
  late double _height;

  @override
  void didUpdateWidget(GlassNavigationBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.minimized != oldWidget.minimized) {
      glideTo(
        context,
        _fold,
        widget.minimized ? 1 : 0,
        GlassNavigationBarDefaults.fold,
      );
      // The finger can't choose any more.
      if (widget.minimized) _cancel();
    }
    if (!_held && widget.selectedIndex != _at.target) {
      _goTo(widget.selectedIndex);
    }
  }

  @override
  void dispose() {
    _at.dispose();
    _lift.dispose();
    _stretch.dispose();
    _fold.dispose();
    _press.dispose();
    super.dispose();
  }

  void _goTo(int index, {double? velocity}) {
    final far = (index - _at.value).abs() > 0.05;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _at.jumpTo(index.toDouble());
      _lift.jumpTo(0);
      return;
    }
    // Glass while it travels.
    if (far && _fold.value < 0.5) {
      _lift.animateTo(1, GlassNavigationBarDefaults.lift);
    }
    _at.animateTo(
      index.toDouble(),
      GlassNavigationBarDefaults.settle,
      velocity: velocity,
    );
    _land();
  }

  /// Follows the speed, and lets the lens down once it has arrived.
  void _land() {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    final speed = (_at.velocity.abs() * 0.045).clamp(0.0, 0.32);
    if ((speed - _stretch.target).abs() > 0.02 || speed == 0) {
      _stretch.animateTo(
        speed,
        const GlassSpring(damping: 0.5, stiffness: 500),
      );
    }
    if (_held || _lift.target == 0) return;
    if ((_at.value - _at.target).abs() < 0.06) {
      _lift.animateTo(0, GlassNavigationBarDefaults.lift);
    }
  }

  // Where things go, in the space of the bar, left to right.

  int get _count => widget.items.length;

  double get _folded => _fold.value;

  double get _action =>
      widget.action == null ? 0 : _height + GlassNavigationBarDefaults.gap;

  double get _openWidth => math.max(
    _height,
    math.min(
      _width - _action,
      _count * GlassNavigationBarDefaults.maxItemWidth +
          2 * GlassNavigationBarDefaults.inset,
    ),
  );

  double get _barWidth => math.max(0, mix(_openWidth, _height, _folded));

  /// How much of the lens an item has.
  double _share(int index) => unit(1 - (index - _at.value).abs());

  /// Folding, the other items make way for the current one.
  double _cellWidth(int index) {
    const inset = 2 * GlassNavigationBarDefaults.inset;
    final folded = unit(_folded);
    final whole = mix((_openWidth - inset) / _count, _height - inset, folded);
    return whole * (1 - folded * (1 - _share(index)));
  }

  List<Rect> get _cells {
    var x = GlassNavigationBarDefaults.inset;
    return [
      for (var i = 0; i < _count; i++)
        () {
          final width = _cellWidth(i);
          final cell = Rect.fromLTWH(x, 0, width, _height);
          x += width;
          return cell;
        }(),
    ];
  }

  /// The mark or the lens.
  Rect get _lens {
    final cells = _cells;
    final at = _at.value.clamp(0.0, _count - 1.0);
    final low = at.floor();
    final high = math.min(low + 1, _count - 1);
    final spot = Rect.lerp(cells[low], cells[high], at - low)!;
    // Past the ends it gives a little.
    final over = (_at.value - at) * spot.width * 0.2;
    final lift = math.max(0.0, _lift.value);
    final grow = GlassNavigationBarDefaults.lensGrowth * lift;
    final stretch = math.max(-0.2, _stretch.value) * unit(lift);
    return Rect.fromCenter(
      center: spot.center.translate(over, 0),
      width: (spot.width + 2 * grow) * (1 + stretch),
      height:
          (_height - 2 * GlassNavigationBarDefaults.inset + 2 * grow) *
          (1 - 0.45 * stretch),
    );
  }

  double _along(Offset finger) {
    final x = Directionality.of(context) == TextDirection.ltr
        ? finger.dx
        : _barWidth - finger.dx;
    final cell = (_openWidth - 2 * GlassNavigationBarDefaults.inset) / _count;
    return (x - GlassNavigationBarDefaults.inset) / cell - 0.5;
  }

  int _nearest(double at) => at.round().clamp(0, _count - 1);

  bool get _isFolded => widget.minimized;

  void _down(Offset finger) {
    if (_isFolded) return;
    _held = true;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) return;
    _lift.animateTo(1, GlassNavigationBarDefaults.lift);
  }

  void _drag(Offset finger) {
    if (_isFolded || !_held) return;
    final to = _along(finger);
    final in_ = to.clamp(-0.4, _count - 0.6);
    final before = _nearest(_at.target);
    glideTo(context, _at, in_, GlassNavigationBarDefaults.follow);
    if (_nearest(in_) != before) HapticFeedback.selectionClick();
  }

  void _letGo({double velocity = 0}) {
    if (!_held) return;
    _held = false;
    // Where it would end up if it slid on for a moment.
    final next = _nearest(_at.target + velocity * 0.09);
    _goTo(next, velocity: velocity == 0 ? null : velocity);
    if (next != widget.selectedIndex) {
      widget.onSelected?.call(next);
      _checkAnswer();
    }
  }

  /// Goes back if the caller has kept the item it had.
  void _checkAnswer() {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted || _held || _at.target == widget.selectedIndex) return;
        _goTo(widget.selectedIndex);
      })
      ..ensureVisualUpdate();
  }

  void _tap(Offset finger) {
    _held = false;
    if (_isFolded) {
      widget.onMinimizedChanged?.call(false);
      return;
    }
    _pick(_nearest(_along(finger)));
  }

  void _pick(int index) {
    if (index != widget.selectedIndex) HapticFeedback.selectionClick();
    _goTo(index);
    widget.onSelected?.call(index);
    _checkAnswer();
  }

  void _cancel() {
    if (!_held) return;
    _held = false;
    _goTo(widget.selectedIndex);
  }

  /// A drag takes over from the tap that began it.
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.6);
    _height =
        GlassNavigationBarDefaults.height +
        (widget.showLabels
            ? textGrowth(GlassNavigationBarDefaults.labelStyle, scaler)
            : 0);
    final action = widget.action;
    final colors = widget.colors;
    final tint = glassTint(colors.container, widget.tintAlpha);
    return GlassUsable(
      when: widget.onSelected != null,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: scaler),
        child: GlassGroup(
          appearance:
              widget.appearance ?? const GlassAppearance().sizedFor(_height),
          child: SpringLayout(
            motion: _motion,
            arrange: (constraints, _) {
              _width = constraints.hasBoundedWidth
                  ? constraints.maxWidth
                  : _count * GlassNavigationBarDefaults.maxItemWidth + _action;
              final bar = Rect.fromLTWH(0, 0, _barWidth, _height);
              return PieceArrangement(Size(_openWidth + _action, _height), [
                bar,
                if (action != null)
                  Rect.fromLTWH(
                    _openWidth + GlassNavigationBarDefaults.gap,
                    0,
                    _height,
                    _height,
                  ),
                _lens,
                bar,
              ]);
            },
            children: [
              GlassShape(
                spec: () => GlassShapeSpec(
                  corners: GlassCorners.all(_height / 2),
                  tint: tint,
                ),
                listenable: _motion,
              ),
              if (action != null) _actionButton(action, tint),
              _lensGlass(tint),
              _content(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _actionButton(GlassNavigationAction action, Color tint) {
    return GlassPressable(
      press: _press,
      onTap: action.onPressed,
      semantics: SemanticsProperties(button: true, label: action.label),
      child: GlassShape(
        listenable: _motion,
        spec: () {
          final scale = PressShape.scale(_press.press.value);
          return GlassShapeSpec(
            corners: GlassCorners.all(
              mix(_height / 2, PressShape.corner(_height), _press.morph.value) /
                  scale,
            ),
            tint: tint,
            scale: scale,
          );
        },
        child: Center(
          child: GlassContentFade(
            listenable: _press.press,
            opacity: () => 1,
            scale: () => PressShape.scale(_press.press.value),
            child: GlassContentColor(
              color: () => widget.colors.content,
              iconSize: GlassNavigationBarDefaults.iconSize,
              child: action.icon,
            ),
          ),
        ),
      ),
    );
  }

  /// A surface of its own, as it lies on the bar and must not melt into it.
  Widget _lensGlass(Color tint) {
    return GlassTheme(
      style: const GlassStyle.tinted(),
      child: ListenableBuilder(
        listenable: _lift,
        builder: (context, child) {
          final lift = unit(_lift.value);
          final look = widget.lensAppearance;
          return GlassGroup(
            // Glass can't fade in, so it bends more and more.
            appearance: look.copyWith(
              strength: look.strength * lift,
              aberration: look.aberration * lift,
              rimStrength: look.rimStrength * lift,
              shadowColor: look.shadowColor.withValues(
                alpha: look.shadowColor.a * lift,
              ),
            ),
            child: child!,
          );
        },
        child: GlassShape(
          listenable: _motion,
          spec: () {
            final lift = unit(_lift.value);
            return GlassShapeSpec(
              corners: GlassCorners.all(_lens.height / 2),
              // Starts out as the bar around it.
              tint: tint.withValues(alpha: tint.a * mix(1, 0.35, lift)),
              scale: lift < 0.02 ? 0 : 1,
            );
          },
        ),
      ),
    );
  }

  Widget _content() {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final base = _row((i) => _item(i, selected: false));
    final chosen = ExcludeSemantics(
      child: IgnorePointer(
        child: ListenableBuilder(
          listenable: _motion,
          builder: (context, child) {
            final lens = _lens;
            final center = rtl ? _barWidth - lens.center.dx : lens.center.dx;
            return Transform(
              transform: _zoom(
                Offset(center, _height / 2),
                mix(1, widget.magnification, unit(_lift.value)),
              ),
              child: child,
            );
          },
          child: _row((i) => _item(i, selected: true)),
        ),
      ),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTapDown: (details) => _down(details.localPosition),
      onTapUp: (details) => _tap(details.localPosition),
      onTapCancel: () {
        if (!_dragging) _cancel();
      },
      onHorizontalDragDown: (_) => _dragging = false,
      onHorizontalDragStart: (details) {
        _dragging = true;
        _down(details.localPosition);
        _drag(details.localPosition);
      },
      onHorizontalDragUpdate: (details) => _drag(details.localPosition),
      onHorizontalDragEnd: (details) {
        _dragging = false;
        final cell =
            (_openWidth - 2 * GlassNavigationBarDefaults.inset) / _count;
        final speed = details.velocity.pixelsPerSecond.dx / cell;
        _letGo(velocity: rtl ? -speed : speed);
      },
      onHorizontalDragCancel: () {
        if (_dragging) _cancel();
        _dragging = false;
      },
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          GlassInkBuilder(
            builder: (context, mark, _, _) => CustomPaint(
              painter: _MarkPainter(this, mark(widget.colors.indicator), rtl),
            ),
          ),
          ExcludeSemantics(
            child: ClipPath(
              clipper: _LensClip(this, rtl, inside: false),
              child: base,
            ),
          ),
          ClipPath(clipper: _LensClip(this, rtl, inside: true), child: chosen),
          // On top, or the ring around the current item would be clipped.
          _row(_target),
        ],
      ),
    );
  }

  static Matrix4 _zoom(Offset about, double scale) => Matrix4.translationValues(
    about.dx * (1 - scale),
    about.dy * (1 - scale),
    0,
  )..scaleByDouble(scale, scale, 1, 1);

  Widget _row(Widget Function(int index) item) {
    return SpringLayout(
      motion: _motion,
      arrange: (constraints, _) =>
          PieceArrangement(Size(_barWidth, _height), _cells),
      children: [for (var i = 0; i < _count; i++) item(i)],
    );
  }

  Widget _item(int index, {required bool selected}) {
    final item = widget.items[index];
    final colors = widget.colors;
    return GlassRoomSpill(
      // As wide as it is when open, so a name isn't squeezed as it fades.
      room: () => math.max(
        0,
        (_openWidth - 2 * GlassNavigationBarDefaults.inset) / _count - 8,
      ),
      child: GlassContentFade(
        listenable: _motion,
        opacity: () => 1 - unit(_folded) * 2 * (1 - _share(index)),
        child: GlassContentColor(
          // Folded, there is no mark under the current item any more.
          listenable: _fold,
          color: () => selected
              ? Color.lerp(
                  colors.selectedContent,
                  colors.content,
                  unit(_folded),
                )!
              : colors.content,
          marked: () => selected ? 1 - unit(_folded) : 0,
          textStyle: GlassNavigationBarDefaults.labelStyle,
          iconSize: GlassNavigationBarDefaults.iconSize,
          child: _ItemColumn(
            fold: _fold,
            icon: selected ? item.selectedIcon ?? item.icon : item.icon,
            label: widget.showLabels ? item.label : null,
          ),
        ),
      ),
    );
  }

  /// What a finger, a key or a screen reader finds of an item.
  Widget _target(int index) {
    final item = widget.items[index];
    final usable = widget.onSelected != null && GlassEnabled.of(context);
    final current = index == widget.selectedIndex;
    return MergeSemantics(
      child: Semantics(
        container: true,
        button: true,
        enabled: usable ? null : false,
        selected: current,
        label: widget.minimized && current
            ? '${item.label}, ${widget.expandLabel}'
            : item.label,
        hidden: widget.minimized && !current,
        onTap: usable ? () => _activate(index) : null,
        child: ExcludeSemantics(
          child: GlassFocusable(
            enabled: !widget.minimized || current,
            onActivate: () => _activate(index),
            outset: -6,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }

  void _activate(int index) {
    if (widget.minimized) {
      widget.onMinimizedChanged?.call(false);
    } else {
      _pick(index);
    }
  }
}

/// An icon over its name. The name goes as the bar folds, and the icon moves to
/// the middle.
class _ItemColumn extends StatelessWidget {
  const _ItemColumn({
    required this.fold,
    required this.icon,
    required this.label,
  });

  final SpringValue fold;
  final Widget icon;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final label = this.label;
    final icon = SizedBox.square(
      dimension: GlassNavigationBarDefaults.iconSize,
      child: this.icon,
    );
    if (label == null) return icon;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        ListenableBuilder(
          listenable: fold,
          builder: (context, child) {
            final open = 1 - unit(fold.value);
            return ClipRect(
              clipper: open == 1 ? const _NoClip() : null,
              child: Align(
                heightFactor: open,
                child: Opacity(opacity: unit(2 * open - 1), child: child),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ],
    );
  }
}

class _NoClip extends CustomClipper<Rect> {
  const _NoClip();

  @override
  Rect getClip(Size size) => Rect.largest;

  @override
  bool shouldReclip(_NoClip oldClipper) => false;
}

/// The mark under the current item. It is gone while there is a lens.
class _MarkPainter extends CustomPainter {
  _MarkPainter(this.state, this.color, this.flipped)
    : super(repaint: state._motion);

  final _GlassNavigationBarState state;
  final Color color;
  final bool flipped;

  @override
  void paint(Canvas canvas, Size size) {
    final opacity = 1 - unit(state._lift.value);
    // The folded bar is the mark.
    final open = 1 - unit(state._folded);
    if (opacity * open <= 0) return;
    canvas.drawPath(
      state._outline(size, flipped),
      Paint()..color = color.withValues(alpha: color.a * opacity * open),
    );
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.flipped != flipped;
}

extension on _GlassNavigationBarState {
  Path _outline(Size size, bool flipped) {
    var lens = _lens;
    if (flipped) {
      lens = Rect.fromLTRB(
        size.width - lens.right,
        lens.top,
        size.width - lens.left,
        lens.bottom,
      );
    }
    return Path()..addRRect(
      RRect.fromRectAndRadius(lens, Radius.circular(lens.height / 2)),
    );
  }
}

/// Keeps the plain items out of the lens, and the chosen ones in it.
class _LensClip extends CustomClipper<Path> {
  _LensClip(this.state, this.flipped, {required this.inside})
    : super(reclip: state._motion);

  final _GlassNavigationBarState state;
  final bool flipped;
  final bool inside;

  @override
  Path getClip(Size size) {
    final lens = state._outline(size, flipped);
    if (inside) return lens;
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addRect((Offset.zero & size).inflate(40))
      ..addPath(lens, Offset.zero);
  }

  @override
  bool shouldReclip(_LensClip oldClipper) => oldClipper.flipped != flipped;
}
