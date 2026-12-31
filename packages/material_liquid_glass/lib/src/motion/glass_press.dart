// Ported from PressSpring.kt.
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart' show TickerProvider;
import 'package:flutter/widgets.dart' show BuildContext, InheritedWidget, State;

import 'glass_spring.dart';

/// Hears of the presses of the components below it.
@internal
class GlassPressScope extends InheritedWidget {
  /// Calls [onPress] for each press in [child], also in those of a component.
  const GlassPressScope({
    super.key,
    required this.onPress,
    required super.child,
  });

  /// Told when a press begins, and when it lets go. Null keeps them from the
  /// scope further up.
  final void Function(Object press, {required bool down})? onPress;

  // It is only read when a press begins.
  @override
  bool updateShouldNotify(GlassPressScope oldWidget) => false;
}

/// Tells the [GlassPressScope] around a component of one press at a time.
@internal
class GlassPressNotice {
  /// Creates one for the component at what [context] returns.
  GlassPressNotice(this.context);

  /// Read when a press begins.
  final BuildContext Function() context;
  void Function(Object press, {required bool down})? _told;

  /// A press begins, or goes on.
  void begin() {
    _told ??= context()
        .getInheritedWidgetOfExactType<GlassPressScope>()
        ?.onPress;
    _told?.call(this, down: true);
  }

  /// It ends, if there is one.
  void end() {
    _told?.call(this, down: false);
    _told = null;
  }
}

/// One piece's press: how far it is pressed, how far its neighbors have given
/// way, and how far its corners have morphed.
///
/// A quick tap still plays most of the press: a release waits until the press
/// is [releaseThreshold] of the way in.
class GlassPress {
  /// Creates a press at rest. Dispose of it with the state that owns it.
  GlassPress(
    TickerProvider vsync, {
    this.pressSpring = GlassSpring.expressiveSlowSpatial,
    this.shoveSpring = GlassSpring.shove,
    this.morphSpring = GlassSpring.expressiveFastSpatial,
  }) : press = SpringValue(vsync),
       shove = SpringValue(vsync),
       morph = SpringValue(vsync),
       _notice = switch (vsync) {
         final State owner => GlassPressNotice(() => owner.context),
         _ => null,
       } {
    press.addListener(_checkRelease);
  }

  /// How far in a press has to be before a release lets it go, from 0 to 1.
  static const double releaseThreshold = 0.75;

  /// Moves [press].
  final GlassSpring pressSpring;

  /// Moves [shove].
  final GlassSpring shoveSpring;

  /// Moves [morph].
  final GlassSpring morphSpring;

  /// How far the piece is pressed. 0 at rest, 1 when held.
  final SpringValue press;

  /// How far the neighbors have given way.
  final SpringValue shove;

  /// How far the corners have squared off.
  final SpringValue morph;

  /// How far in a piece is while a mouse is over it.
  static const double hovered = 0.35;

  final GlassPressNotice? _notice;

  bool _releasing = false;
  double _rest = 0;
  bool _disposed = false;

  /// Tells when any of the three values changes.
  ///
  /// Each call makes a new object, so keep the result.
  Listenable get listenable => Listenable.merge([press, shove, morph]);

  /// Starts a press, for when a finger lands.
  void down() {
    if (_disposed) return;
    _releasing = false;
    press.animateTo(1, pressSpring);
    shove.animateTo(1, shoveSpring);
    morph.animateTo(1, morphSpring);
    _notice?.begin();
  }

  /// Lifts the piece a little, for when a mouse is over it.
  void hover({required bool inside}) {
    if (_disposed) return;
    _rest = inside ? hovered : 0;
    // A press goes there by itself when it ends.
    if (press.target != 1) press.animateTo(_rest, pressSpring);
  }

  /// Ends a press, for when the finger lifts or the tap is lost.
  void up() {
    // A piece that goes away under a finger loses its tap after its press.
    if (_disposed) return;
    // The corners follow the finger at once, as in the original.
    morph.animateTo(0, morphSpring);
    _releasing = true;
    _notice?.end();
    _checkRelease();
  }

  void _checkRelease() {
    if (!_releasing || press.value <= releaseThreshold) return;
    _releasing = false;
    shove.animateTo(0, shoveSpring);
    press.animateTo(_rest, pressSpring);
  }

  /// Frees the three springs.
  void dispose() {
    _disposed = true;
    _notice?.end();
    press.dispose();
    shove.dispose();
    morph.dispose();
  }
}
