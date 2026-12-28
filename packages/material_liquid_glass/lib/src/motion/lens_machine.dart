// The motion of a tab bar's lens, ported from TypeScript.
//
// From https://github.com/unzoid/liquid-glass at commit 34a4e2a, the files
// lens, lift, deform, press and spring, which build on UiUi. MIT License:
//   Copyright (c) 2026 Glass HQ
//   Copyright (c) 2026 unzoid
//   Copyright (c) 2026 ktiays (UiUi)
//   Copyright (c) 2025-2026 ktiays (IPR)
//   Copyright (c) 2024-Present ktiays (Respring)
// The full text is in LICENSE.
//
// Lengths are in logical pixels and times in seconds. The numbers are theirs:
// test/lens_machine_test.dart compares the two frame by frame.

import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

/// A spring given by its damping ratio and the seconds one swing takes.
class LensSpring {
  /// Creates a spring.
  const LensSpring(this.damping, this.response);

  /// How fast it stops swinging. Below 1 it bounces.
  final double damping;

  /// How long a swing without damping takes.
  final double response;
}

/// One value on a [LensSpring], stepped by hand. A step is exact, however long.
class _Channel {
  _Channel([this.value = 0]) : target = value;

  double value;
  double velocity = 0;
  double target;
  LensSpring? _spring;
  bool active = false;

  void to(double target, LensSpring spring, [double? velocity]) {
    this.target = target;
    _spring = spring;
    active = true;
    if (velocity != null) this.velocity = velocity;
  }

  void jump(double value) {
    this.value = target = value;
    velocity = 0;
    active = false;
  }

  void step(double dt) {
    final spring = _spring;
    if (!active || spring == null || dt <= 0) return;
    final from = value - target;
    final omega = 2 * math.pi / spring.response;
    final zeta = spring.damping;
    final double offset;
    if (zeta < 1) {
      final pace = zeta * omega;
      final swing = omega * math.sqrt(1 - zeta * zeta);
      final decay = math.exp(-pace * dt);
      final b = (velocity + pace * from) / swing;
      final cos = math.cos(swing * dt);
      final sin = math.sin(swing * dt);
      offset = decay * (from * cos + b * sin);
      velocity =
          decay *
          ((b * swing - pace * from) * cos - (from * swing + pace * b) * sin);
    } else {
      final b = velocity + omega * from;
      final decay = math.exp(-omega * dt);
      offset = (from + b * dt) * decay;
      velocity = (b - omega * (from + b * dt)) * decay;
    }
    if (offset.abs() < 1e-4 && velocity.abs() < 1e-3) {
      jump(target);
    } else {
      value = target + offset;
    }
  }
}

/// Raises the lens, and lets it down no sooner than a moment later.
class _Lift {
  static const _size = LensSpring(1, 0.25);
  static const _fade = LensSpring(1, 0.4);

  /// How long even the quickest tap shows the lens.
  static const _hang = 0.22;

  final _Channel size = _Channel();
  final _Channel material = _Channel();
  double _time = 0;
  double _raisedAt = 0;
  double? _lowerAt;

  bool get raised => size.target == 1;
  bool get moving => _lowerAt != null || size.active || material.active;

  /// How far the lens has grown.
  double get expansion => size.value;

  /// How much of a lens it is, from 0 to 1.
  double get progress => material.value.clamp(0.0, 1.0);

  void _step(double now) {
    final dt = math.max(0.0, now - _time);
    size.step(dt);
    material.step(dt);
    _time = math.max(_time, now);
  }

  void advance(double now) {
    final lowerAt = _lowerAt;
    if (lowerAt != null && now >= lowerAt) {
      _step(lowerAt);
      _lowerAt = null;
      size.to(0, _size);
      material.to(0, _fade);
    }
    _step(now);
  }

  void press(double now) {
    advance(now);
    _lowerAt = null;
    _raisedAt = now;
    if (raised) return;
    size.to(1, _size);
    material.to(1, _size);
  }

  void release(double now) {
    if (raised) _lowerAt = math.max(now, _raisedAt + _hang);
    advance(now);
  }

  void reset() {
    _lowerAt = null;
    size.jump(0);
    material.jump(0);
  }
}

double _softLimit(double x, double low, double high) {
  final edge = x.clamp(low, high);
  final tail = (high - low) / 3;
  if (tail <= 0) return edge;
  final past = 0.55 * (x - edge) / tail;
  final bent = math.exp(2 * past.clamp(-20.0, 20.0));
  return edge + tail * (bent - 1) / (bent + 1);
}

/// Stretches the lens as it speeds up, and squashes it as it brakes.
class _Flex {
  final _Channel width = _Channel(1);
  final _Channel height = _Channel(1);
  final _Channel drift = _Channel();
  double? _position;
  double _velocity = 0;
  double _acceleration = 0;
  bool _sampled = false;
  double _elapsed = 0;

  double get offset => drift.value * width.value;
  bool get moving => width.active || height.active || drift.active;

  void reset() {
    _position = null;
    _sampled = false;
    _velocity = _acceleration = _elapsed = 0;
    width.jump(1);
    height.jump(1);
    drift.jump(0);
  }

  void advance(double dt, double x, double w, double h) {
    if (w <= 0 || h <= 0) return reset();
    _elapsed += dt;
    // Where it is drawn, with the drift of the frame before.
    final drawn = x + offset;
    final position = _position;
    if (position == null || _elapsed > 0.05 + 1e-9) {
      _sampled = false;
      _position = drawn;
      _velocity = _acceleration = _elapsed = 0;
    } else if (_elapsed >= 0.4 / 120) {
      final next = position + 0.3 * (drawn - position);
      final weight = _sampled ? 0.3 : 1.0;
      final speed =
          _velocity + weight * ((next - position) / _elapsed - _velocity);
      final change = (speed.abs() - _velocity.abs()) / _elapsed;
      _acceleration += weight * (change - _acceleration);
      _velocity = speed;
      _position = next;
      _sampled = true;
      _elapsed = 0;
    }
    width.step(dt);
    height.step(dt);
    drift.step(dt);
    final t = ((math.min(w, h) - 37) / 33).clamp(0.0, 1.0);
    final movement = 10 + 90 * t;
    final low = 0.9 - 0.15 * t;
    final high = 1.1 + 0.05 * t;
    final a = _acceleration.abs() < 0.001
        ? 0.0
        : _acceleration / (2000 + 500 * t);
    final maxX = math.min(high, 1 + movement / w);
    final minY = math.max(low, 1 - movement / h);
    final sx = _softLimit(
      1 + a * (maxX - 1),
      math.max(low, 1 - movement / w),
      maxX,
    );
    final sy = _softLimit(
      1 + a * (minY - 1),
      minY,
      math.min(high, 1 + movement / h),
    );
    final dx = (1 - sx) * w / 2 * (_velocity < -0.001 ? -1 : 1);
    final spring = LensSpring(0.56 + 0.34 * t, 0.444 + 0.056 * t);
    if (width.target != sx || width.active) width.to(sx, spring);
    if (height.target != sy || height.active) height.to(sy, spring);
    if (drift.target != dx || drift.active) drift.to(dx, spring);
  }
}

/// The bar under a finger: it grows, and leans after the finger.
class _Platter {
  static const double _pullLimit = 32;

  Size _size = Size.zero;
  bool held = false;
  bool _sampled = false;
  Offset _origin = Offset.zero;
  final _Channel growth = _Channel(1);
  final _Channel x = _Channel();
  final _Channel y = _Channel();
  final _Channel strain = _Channel();

  late double _scale;
  late double _threshold;
  late LensSpring _tracking;
  late LensSpring _release;

  bool get moving => growth.active || x.active || y.active || strain.active;

  void size(Size size) {
    if (size == _size) return;
    _size = size;
    final long = math.max(size.width, size.height);
    final compact = long < 120;
    final t = compact
        ? 0.0
        : ((math.min(size.width, size.height) - 44) / 116).clamp(0.0, 1.0);
    final reach = compact ? 0.0 : ((long - 44) / 116).clamp(0.0, 1.0);
    _scale = long > 0 ? 1 + (16 - 12 * t) / long : 1;
    _threshold = compact ? 2000 : 6000 + 18000 * t;
    _tracking = LensSpring(0.625, 0.262 + 0.052 * reach);
    _release = LensSpring(0.375 + 0.225 * reach, 0.4 - 0.04 * reach);
    if (held) _aim(_origin);
  }

  double _pull(double at, double start, double length) {
    final travel = at - start;
    final inside = at.clamp(0.0, length) - start.clamp(0.0, length);
    return travel.sign *
        math.min(
          _pullLimit / math.max(1, length),
          (travel.abs() - 0.75 * inside.abs()) / _threshold,
        );
  }

  void _aim(Offset finger) {
    final spring = held ? _tracking : _release;
    final dx = _pull(finger.dx, _origin.dx, _size.width);
    final dy = _pull(finger.dy, _origin.dy, _size.height);
    growth.to(held ? _scale : 1, spring);
    x.to(dx * _size.width, spring);
    y.to(dy * _size.height, spring);
    strain.to(dx.abs() - dy.abs(), spring);
  }

  void press(Offset finger) {
    _origin = finger;
    _sampled = false;
    held = true;
    _aim(finger);
  }

  void move(Offset finger) {
    if (held) _aim(finger);
  }

  void release() {
    if (!held) return;
    held = false;
    if (_sampled) _aim(_origin);
  }

  void rest() {
    growth.jump(1);
    x.jump(0);
    y.jump(0);
    strain.jump(0);
  }

  void _settle(_Channel axis, double unit) {
    if ((axis.value - axis.target).abs() * unit < 0.01 &&
        axis.velocity.abs() * unit < 0.2) {
      axis.jump(axis.target);
    }
  }

  Rect advance(double dt) {
    growth.step(dt);
    x.step(dt);
    y.step(dt);
    strain.step(dt);
    if (!_sampled && dt > 0) {
      _sampled = true;
      if (!held && growth.target != 1) _aim(_origin);
    }
    if (!held && _sampled) {
      final extent = math.max(_size.width, _size.height);
      _settle(x, 1);
      _settle(y, 1);
      _settle(growth, extent);
      _settle(strain, extent);
    }
    final sx = math.max(0.01, growth.value + strain.value);
    final sy = math.max(0.01, growth.value - strain.value);
    return Rect.fromCenter(
      center: Offset(
        _size.width / 2 + x.value * sx,
        _size.height / 2 + y.value * sy,
      ),
      width: _size.width * sx,
      height: _size.height * sy,
    );
  }
}

/// Moves the lens of a tab bar. It is told of the finger and of time, and says
/// where the bar and the lens are.
class LensMachine {
  /// Creates a machine at rest on [selected].
  LensMachine({required int selected}) : _selected = selected;

  /// How much wider and higher than the mark the lens is.
  static const double outset = 16;

  /// Takes the lens to an item.
  static const LensSpring settle = LensSpring(0.85, 0.4);

  /// Takes the lens after a finger.
  static const LensSpring follow = LensSpring(0.85, 0.2);

  /// The lens goes down once it is this close to its item.
  static const double releaseDistance = 8;

  Size _bar = Size.zero;
  List<Rect> _marks = const [];
  int _selected;
  final _Channel _x = _Channel();
  final _Lift _lift = _Lift();
  final _Flex _flex = _Flex();
  final _Platter _platter = _Platter();
  ({int index, double origin})? _contact;
  int _highlighted = 0;
  bool _dragged = false;
  bool _arriving = false;
  double _now = 0;

  /// Where the bar is now. At rest it is at zero, as large as it was laid out.
  Rect bar = Rect.zero;

  /// The item it rests on, or goes to.
  int get selected => _selected;

  /// The item under the finger, if one is down, or else [selected].
  int get highlighted => _contact == null ? _selected : _highlighted;

  /// Whether a finger is down.
  bool get isHeld => _contact != null;

  /// How far the lens has grown, from 0. It can go past 1.
  double get expansion => _lift.expansion;

  /// How much of a lens it is, and not a mark, from 0 to 1.
  double get progress => _lift.progress;

  /// Where the middle of the lens is along the bar at rest.
  double get x => _x.value;

  /// How far the lens is ahead of [x], as it speeds up or brakes.
  double get drift => _flex.offset;

  /// How much longer it is for its change of speed. 1 is as it is.
  double get stretch => _flex.width.value;

  /// How much higher it is for its change of speed. 1 is as it is.
  double get squash => _flex.height.value;

  /// Whether anything still moves.
  bool get isMoving =>
      _platter.moving || _x.active || _lift.moving || _flex.moving || _arriving;

  /// Where the lens is, in the space of the bar at rest.
  Rect get lens {
    final mark = _marks[_selected];
    final sx = bar.width / _bar.width;
    final sy = bar.height / _bar.height;
    return Rect.fromCenter(
      center: Offset(
        bar.left + (x + drift) * sx,
        bar.top + mark.center.dy * sy,
      ),
      width: (mark.width + outset * expansion) * stretch * sx,
      height: (mark.height + outset * expansion) * squash * sy,
    );
  }

  double _centerOf(int index) => _marks[index].center.dx;

  /// Takes the size of the bar and the places of the marks, which are all the
  /// same size.
  void layout(Size size, List<Rect> marks) {
    final first = _marks.isEmpty;
    _bar = size;
    _marks = marks;
    _platter.size(size);
    _selected = _selected.clamp(0, marks.length - 1);
    if (first) {
      _x.jump(_centerOf(_selected));
      bar = Offset.zero & size;
      return;
    }
    if (_contact case final contact? when contact.index >= marks.length) {
      cancel();
    }
    if (_contact != null) return;
    if (_x.active) {
      _travel(_centerOf(_selected), settle);
    } else {
      _x.jump(_centerOf(_selected));
    }
    if (!isMoving) bar = Offset.zero & size;
  }

  void _travel(double target, LensSpring spring) {
    if (_x.target != target || _x.active) _x.to(target, spring);
  }

  /// The item at [x]. Marks overlap a little, and the current one goes first.
  int? hit(double x) {
    bool holds(int i) => x >= _marks[i].left && x < _marks[i].right;
    if (holds(_selected)) return _selected;
    for (var i = 0; i < _marks.length; i++) {
      if (holds(i)) return i;
    }
    return null;
  }

  /// A finger went down on the item at [index].
  void press(int index, Offset finger) {
    _arriving = false;
    _contact = (index: index, origin: finger.dx);
    _highlighted = index;
    _dragged = false;
    _platter.press(finger);
    _travel(_centerOf(index), settle);
    _lift.press(_now);
  }

  /// The finger moved.
  void move(Offset finger) {
    final contact = _contact;
    if (contact == null) return;
    _highlighted = hit(finger.dx) ?? _highlighted;
    _platter.move(finger);
    final delta = finger.dx - contact.origin;
    if (delta == 0 && !_dragged) return;
    _dragged = true;
    final half = _marks[_highlighted].width / 2;
    _travel(
      (_centerOf(contact.index) + delta).clamp(
        half,
        math.max(half, _bar.width - half),
      ),
      follow,
    );
  }

  /// The finger went up. With [commit] the lens goes to the item under it, or
  /// else back. Says which item it goes to.
  int release({required bool commit}) {
    if (_contact == null) return _selected;
    _contact = null;
    _platter.release();
    if (commit) _selected = _highlighted;
    _travel(_centerOf(_selected), settle);
    _leave();
    return _selected;
  }

  void _leave() {
    _arriving = _lift.raised && (_x.value - _x.target).abs() >= releaseDistance;
    if (!_arriving) _lift.release(_now);
  }

  /// Another item was chosen without a finger. With [raise] the lens flies there.
  void select(int index, {bool raise = false}) {
    if (_contact != null) return;
    if (raise) _lift.press(_now);
    _selected = index;
    _travel(_centerOf(index), settle);
    if (raise) _leave();
  }

  /// Goes back to [selected].
  void cancel() => release(commit: false);

  /// Has everything arrive at once, for reduced motion. The mark stays with the
  /// finger, but no lens rises.
  void finish() {
    _arriving = false;
    _lift.reset();
    _flex.reset();
    _platter.rest();
    _x.jump(_x.target);
    bar = Offset.zero & _bar;
  }

  /// Moves on by [dt] seconds.
  void advance(double dt) {
    if (_marks.isEmpty) return;
    _now += dt;
    _x.step(dt);
    if (_arriving && (_x.value - _x.target).abs() < releaseDistance) {
      _arriving = false;
      _lift.release(_now);
    }
    _lift.advance(_now);
    bar = _platter.advance(dt);
    final sx = bar.width / _bar.width;
    if (_lift.raised || _lift.moving) {
      final grown = _lift.raised ? outset : 0.0;
      final mark = _marks[_selected];
      _flex.advance(
        dt,
        bar.left + _x.value * sx,
        mark.width + grown,
        mark.height + grown,
      );
    } else {
      _flex.reset();
    }
  }
}
