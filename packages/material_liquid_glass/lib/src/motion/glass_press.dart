// Ported from PressSpring.kt.
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart' show TickerProvider;

import 'glass_spring.dart';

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
       morph = SpringValue(vsync) {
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
    press.dispose();
    shove.dispose();
    morph.dispose();
  }
}
