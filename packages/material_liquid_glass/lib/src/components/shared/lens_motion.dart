// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../motion/glass_motion.dart';
import '../../motion/lens_machine.dart';

/// Runs a [LensMachine] on the frames of the screen, for as long as it moves.
class LensMotion extends ChangeNotifier {
  LensMotion(this._vsync, {required int selected})
    : machine = LensMachine(selected: selected) {
    _ticker = _vsync.createTicker(_tick);
  }

  final TickerProvider _vsync;
  final LensMachine machine;
  late final Ticker _ticker;
  Duration? _last;

  /// Its springs are in real time, so they run as written at the usual speed.
  /// What a finger holds keeps to the finger.
  double get _pace => machine.isHeld
      ? 1
      : GlassMotion.speedFor(_vsync) / GlassMotion.defaultSpeed;

  void _tick(Duration elapsed) {
    // The first frame counts, or it would answer a frame late.
    final since = elapsed - (_last ?? elapsed);
    _last = elapsed;
    final seconds = since == Duration.zero
        ? 1 / 60
        : since.inMicroseconds / Duration.microsecondsPerSecond;
    machine.advance(seconds * _pace);
    if (!machine.isMoving) _ticker.stop();
    notifyListeners();
  }

  /// Has [change] told to the machine, and sees to it that it moves. If [still]
  /// it is there at once.
  void tell(VoidCallback change, {required bool still}) {
    change();
    if (still) {
      machine.finish();
      if (_ticker.isActive) _ticker.stop();
      notifyListeners();
      return;
    }
    if (machine.isMoving && !_ticker.isActive) {
      _last = null;
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

/// Follows one finger from the moment it is down, and gives it up only to a
/// scroll that takes it.
class LensFingerRecognizer extends OneSequenceGestureRecognizer {
  LensFingerRecognizer({super.debugOwner})
    : super(allowedButtonsFilter: (buttons) => buttons == kPrimaryButton);

  /// How far a finger slides along before it can't be taken any more.
  static const double slop = 6;

  late ValueChanged<Offset> onDown;
  late ValueChanged<Offset> onMove;

  /// Whether it slid, or was no more than a tap.
  late ValueChanged<bool> onUp;
  late VoidCallback onLost;

  int? _pointer;
  Offset _from = Offset.zero;
  bool _slid = false;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      _pointer == null && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _pointer = event.pointer;
    _from = event.localPosition;
    _slid = false;
    onDown(event.localPosition);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _pointer) return;
    if (event is PointerMoveEvent) {
      final moved = event.localPosition - _from;
      if (!_slid && moved.distance > slop) {
        _slid = true;
        if (moved.dx.abs() > moved.dy.abs()) {
          resolvePointer(event.pointer, GestureDisposition.accepted);
        }
      }
      if (_pointer != null) onMove(event.localPosition);
    } else if (event is PointerUpEvent) {
      _pointer = null;
      resolvePointer(event.pointer, GestureDisposition.accepted);
      onUp(_slid);
    } else if (event is PointerCancelEvent) {
      _lose();
      resolvePointer(event.pointer, GestureDisposition.rejected);
    }
    stopTrackingIfPointerNoLongerDown(event);
  }

  void _lose() {
    if (_pointer == null) return;
    _pointer = null;
    onLost();
  }

  @override
  void rejectGesture(int pointer) {
    if (pointer == _pointer) _lose();
    super.rejectGesture(pointer);
    stopTrackingPointer(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) => _pointer = null;

  @override
  String get debugDescription => 'lens finger';
}

/// Paints and touches its child as if it filled another rect than it was laid
/// out in. It moves without a layout.
class Carried extends SingleChildRenderObjectWidget {
  const Carried({
    super.key,
    required this.motion,
    required this.place,
    super.child,
  });

  final Listenable motion;

  /// Where a child of this size goes. Mirrored from right to left.
  final Rect Function(Size size) place;

  bool _flipped(BuildContext context) =>
      Directionality.of(context) == TextDirection.rtl;

  @override
  RenderCarried createRenderObject(BuildContext context) =>
      RenderCarried(motion, place, _flipped(context));

  @override
  void updateRenderObject(BuildContext context, RenderCarried renderObject) =>
      renderObject.update(motion, place, _flipped(context));
}

class RenderCarried extends RenderProxyBox {
  RenderCarried(this._motion, this._place, this._flipped);

  Listenable _motion;
  Rect Function(Size size) _place;
  bool _flipped;
  Rect? _painted;

  void update(Listenable motion, Rect Function(Size) place, bool flipped) {
    if (!identical(motion, _motion)) {
      if (attached) _motion.removeListener(_moved);
      _motion = motion;
      if (attached) _motion.addListener(_moved);
    }
    _place = place;
    _flipped = flipped;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _motion.addListener(_moved);
  }

  @override
  void detach() {
    _motion.removeListener(_moved);
    super.detach();
  }

  Rect get _rect {
    final rect = _place(size);
    return _flipped
        ? Rect.fromLTWH(
            size.width - rect.right,
            rect.top,
            rect.width,
            rect.height,
          )
        : rect;
  }

  void _moved() {
    if (!hasSize || _rect == _painted) return;
    markNeedsPaint();
    // It comes back to where it was, so screen readers needn't follow it there.
    if (_rect == Offset.zero & size) markNeedsSemanticsUpdate();
  }

  Matrix4 get _transform {
    final rect = _rect;
    if (size.isEmpty) return Matrix4.identity();
    return Matrix4.translationValues(rect.left, rect.top, 0)
      ..scaleByDouble(rect.width / size.width, rect.height / size.height, 1, 1);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _painted = _rect;
    if (_painted == Offset.zero & size) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    layer = context.pushTransform(
      needsCompositing,
      offset,
      _transform,
      super.paint,
      oldLayer: layer is TransformLayer ? layer! as TransformLayer : null,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_transform);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(
        transform: _transform,
        position: position,
        hitTest: (result, position) =>
            super.hitTestChildren(result, position: position),
      );
}
