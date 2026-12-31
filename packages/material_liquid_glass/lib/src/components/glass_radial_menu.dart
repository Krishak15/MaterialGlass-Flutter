// Ported from GlassRadialMenu.kt.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../model/glass_appearance.dart';
import '../model/glass_shape.dart';
import '../motion/glass_spring.dart';
import '../motion/press_shape.dart';
import '../widgets/glass_group.dart';
import 'shared/component_geometry.dart';
import 'shared/glass_piece.dart';
import '../widgets/glass_ink.dart';

import 'package:flutter/gestures.dart' show kTouchSlop;

/// The colors of a [GlassRadialMenu].
///
/// Container colors tint the glass, content colors go on top.
@immutable
class GlassRadialMenuColors {
  /// Creates a set of radial menu colors.
  const GlassRadialMenuColors({
    required this.container,
    required this.content,
    required this.selectedContainer,
    required this.selectedContent,
    required this.anchor,
  });

  /// Tints an item.
  final Color container;

  /// The icon of an item.
  final Color content;

  /// Tints the item under the finger.
  final Color selectedContainer;

  /// The icon of the item under the finger.
  final Color selectedContent;

  /// Tints the faint lens under the finger.
  final Color anchor;
}

/// One action in a radial menu.
@immutable
class GlassRadialMenuItem {
  /// Creates an action.
  const GlassRadialMenuItem({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  /// The item's icon.
  final Widget icon;

  /// What a screen reader says.
  final String label;

  /// Called when the finger lifts on the item.
  final VoidCallback onPressed;
}

/// The sizes, springs and timing a radial menu is built from.
abstract final class GlassRadialMenuDefaults {
  /// The most items a menu can have.
  static const int maxItems = 6;

  /// The size of an item's icon.
  static const double iconSize = 24;

  /// How far the pieces reach to melt into each other halfway through a move.
  static const double travelMergeRadius = 60;

  /// The part of closing spent sliding at full size, before the pieces shrink.
  static const double shrinkDelay = 0.35;

  /// The part of closing over which the content fades out, from 0 to 1.
  static const double contentFadeEnd = 0.2;

  /// The part of dismissing over which the content fades out, from 0 to 1.
  static const double dismissFadeEnd = 0.6;

  /// The wait between one item setting off and the next.
  static const Duration stagger = Duration(milliseconds: 30);

  /// The strength of the tint on the lens under the finger.
  static const double anchorTintAlpha = 0.3;

  /// How much the lifted content grows.
  static const double liftScale = 1.18;

  /// Dims the backdrop behind the lifted copy.
  static const Color scrim = Color(0xD9000000);

  /// Grows the lens and the lifted copy when the menu opens.
  static const GlassSpring openSpring = GlassSpring(
    damping: 0.65,
    stiffness: 400,
  );

  /// Clears the dimming and puts the lifted copy back.
  static const GlassSpring settleSpring = GlassSpring(
    damping: 1,
    stiffness: 400,
  );

  /// Shrinks the items and the lens away when the menu closes.
  static const GlassSpring dismissSpring = GlassSpring(
    damping: 1,
    stiffness: 600,
  );

  /// Sends the items out from the finger.
  static const GlassSpring expandSpring = GlassSpring(
    damping: 0.75,
    stiffness: 200,
  );

  /// Grows the item under the finger.
  static const GlassSpring selectSpring = GlassSpring(
    damping: 0.55,
    stiffness: 500,
  );

  /// Turns the neighbors of the selected item away.
  static const GlassSpring shoveSpring = GlassSpring(
    damping: 0.45,
    stiffness: 180,
  );

  /// The look of the glass, if none is given.
  static final GlassAppearance appearance = const GlassAppearance().sizedFor(
    RadialArc.anchorSize,
  );
}

/// Ties together the parts of a radial menu.
///
/// The parts sit in both halves of a `GlassScope`, because the glass has to
/// bend the dimmed screen and the lifted copy too:
///
/// - [GlassRadialMenuSource] wraps each thing a long press opens the menu on.
/// - [GlassRadialMenuLift] goes on top of the scope's backdrop.
/// - [GlassRadialMenu] goes in the scope's child.
///
/// The last two both fill the scope.
class GlassRadialMenuController extends ChangeNotifier {
  /// Creates a controller. Dispose of it when its widgets are gone.
  GlassRadialMenuController({
    required TickerProvider vsync,
    required this.items,
  }) : _progress = SpringValue.flowing(vsync),
       _anchorScale = SpringValue.flowing(vsync),
       _dismissal = SpringValue.flowing(vsync),
       _expansions = [
         for (var i = 0; i < GlassRadialMenuDefaults.maxItems; i++)
           SpringValue.flowing(vsync),
       ],
       _selections = _springs(vsync),
       _shoves = _springs(vsync) {
    for (final value in [_progress, _anchorScale, _dismissal]) {
      value.addListener(_finishClosing);
    }
  }

  static List<SpringValue> _springs(TickerProvider vsync) => [
    for (var i = 0; i < GlassRadialMenuDefaults.maxItems; i++)
      SpringValue(vsync),
  ];

  /// The actions, left to right. No more than
  /// [GlassRadialMenuDefaults.maxItems].
  List<GlassRadialMenuItem> items;

  /// 0 = closed, 1 = open: the dimming and the lift.
  final SpringValue _progress;

  /// The size of the lens under the finger.
  final SpringValue _anchorScale;

  /// 0 while open, 1 once every item has shrunk away where it was.
  final SpringValue _dismissal;

  final List<SpringValue> _expansions;
  final List<SpringValue> _selections;
  final List<SpringValue> _shoves;
  final List<Timer> _waiting = [];

  late final Listenable _itemMotion = Listenable.merge([
    this,
    _anchorScale,
    _dismissal,
    ..._expansions,
    ..._selections,
    ..._shoves,
  ]);

  _GlassRadialMenuState? _host;
  RadialArc _arc = const RadialArc([], Offset.zero, 1);

  // What it opened with.
  List<GlassRadialMenuItem> _opened = const [];
  int _openedLength = 0;

  /// The items on screen: [items], or the ones it opened with if those are no
  /// longer the same actions.
  List<GlassRadialMenuItem> get _shown {
    if (items.length != _openedLength) return _opened;
    for (var i = 0; i < _opened.length; i++) {
      if (items[i].label != _opened[i].label) return _opened;
    }
    return items;
  }

  /// Open from the long press until the finger lifts.
  bool get isOpen => _isOpen;
  bool _isOpen = false;

  /// The source that is lifted, until the menu has finished closing. Its own
  /// copy is hidden meanwhile.
  Object? get liftedKey => _liftedKey;
  Object? _liftedKey;

  /// Where the source is, in the menu's coordinates.
  Rect get liftedRect => _liftedRect;
  Rect _liftedRect = Rect.zero;

  /// The item under the finger, or -1.
  int get selected => _selected;
  int _selected = -1;

  /// Whether the finger has left where it began. Near a corner an item can come
  /// out right under it.
  bool _moved = false;

  Offset _anchor = Offset.zero;

  /// Opens on [source], fanned out around [finger] in global coordinates.
  void _open(Object key, RenderBox source, Offset finger) {
    final host = _host;
    final box = host?._box;
    if (_isOpen || host == null || box == null || items.isEmpty) return;
    assert(() {
      if (items.length <= GlassRadialMenuDefaults.maxItems) return true;
      throw FlutterError(
        'GlassRadialMenuController has ${items.length} items, but can show no '
        'more than ${GlassRadialMenuDefaults.maxItems}.\n'
        'Release builds leave out the rest.',
      );
    }());
    _openedLength = items.length;
    _opened = items.take(GlassRadialMenuDefaults.maxItems).toList();
    _cancelWaiting();
    _isOpen = true;
    _liftedKey = key;
    _liftedRect =
        box.globalToLocal(source.localToGlobal(Offset.zero)) & source.size;
    _anchor = box.globalToLocal(finger);
    _selected = -1;
    _moved = false;
    _arc = RadialArc.around(
      anchor: _anchor,
      count: _opened.length,
      width: box.size.width,
      topLimit: host._topInset,
      height: box.size.height - host._bottomInset,
    );
    for (final value in [
      _anchorScale,
      _dismissal,
      ..._expansions,
      ..._selections,
      ..._shoves,
    ]) {
      value.jumpTo(0);
    }

    final still = host._still;
    _to(_progress, 1, GlassRadialMenuDefaults.openSpring, still);
    _to(_anchorScale, 1, GlassRadialMenuDefaults.openSpring, still);
    for (var i = 0; i < _opened.length; i++) {
      void launch() =>
          _to(_expansions[i], 1, GlassRadialMenuDefaults.expandSpring, still);
      if (i == 0 || still) {
        launch();
      } else {
        _waiting.add(
          Timer(
            GlassRadialMenuDefaults.stagger * (i / _expansions[i].speed),
            launch,
          ),
        );
      }
    }
    HapticFeedback.mediumImpact();
    notifyListeners();
  }

  static void _to(
    SpringValue value,
    double target,
    GlassSpring spring,
    bool still,
  ) {
    if (still) {
      value.jumpTo(target);
    } else {
      value.animateTo(target, spring);
    }
  }

  void _moveTo(Offset finger) {
    final box = _host?._box;
    if (!_isOpen || box == null) return;
    final spot = box.globalToLocal(finger);
    _moved = _moved || (spot - _anchor).distance > kTouchSlop;
    if (!_moved) return;
    final next = _arc.pick(spot, _selected);
    if (next == _selected) return;
    _selected = next;
    for (var i = 0; i < _opened.length; i++) {
      final target = i == next ? 1.0 : 0.0;
      _selections[i].animateTo(target, GlassRadialMenuDefaults.selectSpring);
      _shoves[i].animateTo(target, GlassRadialMenuDefaults.shoveSpring);
    }
    if (next >= 0) HapticFeedback.selectionClick();
    notifyListeners();
  }

  /// The finger lifted: closes, and runs the selected item.
  void _release() {
    if (!_isOpen) return;
    final chosen = _selected;
    dismiss();
    if (chosen >= 0) {
      HapticFeedback.lightImpact();
      _shown[chosen].onPressed();
    }
  }

  /// Closes without running anything. The items shrink away where they are.
  void dismiss() {
    if (!_isOpen) return;
    _isOpen = false;
    _cancelWaiting();
    for (final expansion in _expansions) {
      expansion.jumpTo(expansion.value);
    }
    final still = _host?._still ?? true;
    _to(_dismissal, 1, GlassRadialMenuDefaults.dismissSpring, still);
    _to(_anchorScale, 0, GlassRadialMenuDefaults.dismissSpring, still);
    _to(_progress, 0, GlassRadialMenuDefaults.settleSpring, still);
    notifyListeners();
  }

  void _finishClosing() {
    if (_isOpen || _liftedKey == null) return;
    if (_progress.isAnimating ||
        _anchorScale.isAnimating ||
        _dismissal.isAnimating ||
        _progress.target != 0) {
      return;
    }
    _liftedKey = null;
    _selected = -1;
    notifyListeners();
  }

  void _cancelWaiting() {
    for (final timer in _waiting) {
      timer.cancel();
    }
    _waiting.clear();
  }

  @override
  void dispose() {
    _cancelWaiting();
    for (final value in [
      _progress,
      _anchorScale,
      _dismissal,
      ..._expansions,
      ..._selections,
      ..._shoves,
    ]) {
      value.dispose();
    }
    super.dispose();
  }
}

/// Opens the menu when its child is held.
///
/// The same press then drives the menu: slide to an item and lift to run it,
/// or lift anywhere else to close. Until then a list below still scrolls.
/// Screen readers get each item as an action, which the original lacks.
class GlassRadialMenuSource extends StatelessWidget {
  /// Creates a source that opens the menu of [controller].
  const GlassRadialMenuSource({
    super.key,
    required this.controller,
    required this.liftKey,
    required this.child,
  });

  /// The menu this is a part of.
  final GlassRadialMenuController controller;

  /// Tells [GlassRadialMenuLift] which source to draw. Unique for each one.
  final Object liftKey;

  /// What can be held.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final enabled = GlassEnabled.of(context);
    return Semantics(
      customSemanticsActions: {
        if (enabled)
          for (final item in controller.items)
            CustomSemanticsAction(label: item.label): item.onPressed,
      },
      child: Listener(
        // A call or another app can take the finger away.
        onPointerCancel: (_) {
          if (controller.liftedKey == liftKey) controller.dismiss();
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onLongPressStart: enabled
              ? (details) {
                  final box = context.findRenderObject();
                  if (box is RenderBox && box.hasSize) {
                    controller._open(liftKey, box, details.globalPosition);
                  }
                }
              : null,
          onLongPressMoveUpdate: (details) =>
              controller._moveTo(details.globalPosition),
          onLongPressEnd: (_) => controller._release(),
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, child) => Opacity(
              opacity: controller.liftedKey == liftKey ? 0 : 1,
              alwaysIncludeSemantics: true,
              child: child,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Dims the backdrop and draws a copy of the held source above it.
///
/// Put it last in the scope's backdrop, filling it.
class GlassRadialMenuLift extends StatelessWidget {
  /// Creates the dimming and the lifted copy for [controller].
  const GlassRadialMenuLift({
    super.key,
    required this.controller,
    required this.builder,
    this.scrim = GlassRadialMenuDefaults.scrim,
  });

  /// The menu this is a part of.
  final GlassRadialMenuController controller;

  /// Builds the copy of the source with this key.
  final Widget Function(BuildContext context, Object liftKey) builder;

  /// Dims everything behind the copy, at its own strength when fully open.
  final Color scrim;

  @override
  Widget build(BuildContext context) {
    final progress = controller._progress;
    return IgnorePointer(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final key = controller.liftedKey;
          if (key == null) return const SizedBox.expand();
          return Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: [
              ListenableBuilder(
                listenable: progress,
                builder: (context, _) => ColoredBox(
                  color: scrim.withValues(
                    alpha: scrim.a * unit(progress.value),
                  ),
                ),
              ),
              Positioned.fromRect(
                rect: controller.liftedRect,
                child: ListenableBuilder(
                  listenable: progress,
                  builder: (context, child) => Transform.scale(
                    scale: mix(
                      1,
                      GlassRadialMenuDefaults.liftScale,
                      progress.value,
                    ),
                    child: child,
                  ),
                  child: ExcludeSemantics(child: builder(context, key)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The glass of a radial menu: the lens under the finger and the items.
///
/// Put it in the scope's child, filling it. It never takes touches itself.
class GlassRadialMenu extends StatefulWidget {
  /// Creates the glass for [controller].
  const GlassRadialMenu({
    super.key,
    required this.controller,
    required this.colors,
    this.tintAlpha = 0.75,
    this.appearance,
  });

  /// The menu this is a part of.
  final GlassRadialMenuController controller;

  /// The colors of the items and the lens.
  final GlassRadialMenuColors colors;

  /// The strength of the tints, from 0 (clear) to 1 (solid).
  final double tintAlpha;

  /// The look of the glass. The component's own default if not given.
  final GlassAppearance? appearance;

  @override
  State<GlassRadialMenu> createState() => _GlassRadialMenuState();
}

class _GlassRadialMenuState extends State<GlassRadialMenu> {
  double _topInset = 0;
  double _bottomInset = 0;
  bool _still = false;

  RenderBox? get _box {
    if (!mounted) return null;
    final box = context.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize ? box : null;
  }

  @override
  void initState() {
    super.initState();
    widget.controller._host = this;
  }

  @override
  void didUpdateWidget(GlassRadialMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller == oldWidget.controller) return;
    if (oldWidget.controller._host == this) oldWidget.controller._host = null;
    widget.controller._host = this;
  }

  @override
  void dispose() {
    if (widget.controller._host == this) widget.controller._host = null;
    super.dispose();
  }

  Rect _itemRect(int index) {
    final c = widget.controller;
    return c._arc.place(
      index: index,
      anchor: c._anchor,
      expansion: c._expansions[index].value,
      selection: c._selections[index].value,
      shoves: [for (final shove in c._shoves) shove.value],
    );
  }

  PieceArrangement _arrange(
    BoxConstraints constraints,
    int count, {
    bool settled = false,
  }) {
    final c = widget.controller;
    return PieceArrangement(
      Size(
        constraints.hasBoundedWidth ? constraints.maxWidth : 0,
        constraints.hasBoundedHeight ? constraints.maxHeight : 0,
      ),
      [
        if (count > 0)
          Rect.fromCenter(
            center: c._anchor,
            width: RadialArc.anchorSize,
            height: RadialArc.anchorSize,
          ),
        for (var i = 0; i < count; i++)
          settled
              ? Rect.fromCenter(
                  center: c._arc.centers[i],
                  width: RadialArc.itemSize,
                  height: RadialArc.itemSize,
                )
              : _itemRect(i),
      ],
    );
  }

  double _itemScale(int index) {
    const delay = GlassRadialMenuDefaults.shrinkDelay;
    final c = widget.controller;
    final collapse = 1 - c._expansions[index].value;
    return (1 - unit((collapse - delay) / (1 - delay))) *
        (1 - unit(c._dismissal.value));
  }

  double _itemOpacity(int index) {
    final c = widget.controller;
    final collapse = 1 - c._expansions[index].value;
    return unit(1 - collapse / GlassRadialMenuDefaults.contentFadeEnd) *
        unit(1 - c._dismissal.value / GlassRadialMenuDefaults.dismissFadeEnd);
  }

  /// How far every piece melts now: as far as the item that melts most.
  ///
  /// The shader joins a pixel by the radius of its nearest shape. With a
  /// radius for each item, the edge breaks where the nearest one changes.
  double get _merge {
    final c = widget.controller;
    var most = 0.0;
    for (final value in c._expansions) {
      most = math.max(most, unit(4 * value.value * (1 - value.value)));
    }
    // The reach goes with the size: a shape shrunk to nothing would still
    // swell its neighbors.
    return GlassRadialMenuDefaults.travelMergeRadius *
        most *
        (1 - unit(c._dismissal.value));
  }

  GlassShapeSpec _itemSpec(int index) {
    final c = widget.controller;
    final selection = unit(c._selections[index].value);
    final side = _itemRect(index).height;
    return GlassShapeSpec(
      corners: GlassCorners.all(
        mix(side / 2, PressShape.corner(side), selection),
      ),
      tint: glassTint(
        Color.lerp(
          widget.colors.container,
          widget.colors.selectedContainer,
          selection,
        )!,
        widget.tintAlpha,
      ),
      emphasis: selection,
      scale: _itemScale(index),
      mergeRadius: _merge,
    );
  }

  GlassShapeSpec _anchorSpec() {
    return GlassShapeSpec(
      corners: const GlassCorners.all(RadialArc.anchorSize / 2),
      tint: glassTint(
        widget.colors.anchor,
        GlassRadialMenuDefaults.anchorTintAlpha,
      ),
      scale: widget.controller._anchorScale.value,
      mergeRadius: _merge,
    );
  }

  @override
  Widget build(BuildContext context) {
    _topInset = MediaQuery.paddingOf(context).top;
    _bottomInset = MediaQuery.paddingOf(context).bottom;
    _still = MediaQuery.disableAnimationsOf(context);
    final c = widget.controller;
    return IgnorePointer(
      child: GlassGroup(
        evensMelt: true,
        appearance: widget.appearance ?? GlassRadialMenuDefaults.appearance,
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            final count = c.liftedKey == null ? 0 : c._arc.centers.length;
            return PopScope<Object?>(
              canPop: !c.isOpen,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop) c.dismiss();
              },
              child: SpringLayout(
                motion: c._itemMotion,
                // Placed by where the finger is, so nothing to mirror.
                mirror: false,
                arrange: (constraints, _) => _arrange(constraints, count),
                settled: (constraints, _) =>
                    _arrange(constraints, count, settled: true),
                children: [
                  if (count > 0)
                    GlassShape(
                      key: const ValueKey('anchor'),
                      spec: _anchorSpec,
                      listenable: c._itemMotion,
                      child: const SizedBox(),
                    ),
                  for (var i = 0; i < count; i++) _item(i),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _item(int index) {
    final c = widget.controller;
    return GlassShapeInk(
      key: ValueKey(index),
      builder: (context, ink) => GlassShape(
        spec: () => _itemSpec(index),
        listenable: c._itemMotion,
        ink: ink,
        child: GlassSpill(
          child: GlassContentFade(
            listenable: c._itemMotion,
            opacity: () => _itemOpacity(index),
            scale: () => _itemScale(index),
            child: GlassContentColor(
              listenable: c._selections[index],
              color: () => Color.lerp(
                widget.colors.content,
                widget.colors.selectedContent,
                unit(c._selections[index].value),
              )!,
              iconSize: GlassRadialMenuDefaults.iconSize,
              child: SizedBox.square(
                dimension: GlassRadialMenuDefaults.iconSize,
                child: c._shown[index].icon,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
