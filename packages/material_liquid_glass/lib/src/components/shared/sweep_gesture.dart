// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Follows one finger from the moment it lands until it lifts, so a press can
/// slide from one piece to the next. It wins over anything that scrolls.
class SweepGesture extends StatelessWidget {
  const SweepGesture({
    super.key,
    required this.canStart,
    required this.onDown,
    required this.onMove,
    required this.onUp,
    required this.onCancel,
    required this.child,
  });

  /// Whether a finger landing here, in global coordinates, starts a sweep.
  /// If not, the touch is left to whatever is below.
  final bool Function(Offset global) canStart;

  final ValueChanged<Offset> onDown;
  final ValueChanged<Offset> onMove;
  final VoidCallback onUp;
  final VoidCallback onCancel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return RawGestureDetector(
      excludeFromSemantics: true,
      gestures: {
        SweepGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<SweepGestureRecognizer>(
              () => SweepGestureRecognizer(debugOwner: this),
              (recognizer) => recognizer
                ..canStart = canStart
                ..onDown = onDown
                ..onMove = onMove
                ..onUp = onUp
                ..onCancel = onCancel,
            ),
      },
      child: child,
    );
  }
}

class SweepGestureRecognizer extends OneSequenceGestureRecognizer {
  SweepGestureRecognizer({super.debugOwner});

  bool Function(Offset global)? canStart;
  ValueChanged<Offset>? onDown;
  ValueChanged<Offset>? onMove;
  VoidCallback? onUp;
  VoidCallback? onCancel;

  int? _pointer;

  @override
  bool isPointerAllowed(PointerDownEvent event) {
    // One finger at a time.
    return _pointer == null &&
        (canStart?.call(event.position) ?? false) &&
        super.isPointerAllowed(event);
  }

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _pointer = event.pointer;
    resolve(GestureDisposition.accepted);
    onDown?.call(event.position);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _pointer) return;
    if (event is PointerMoveEvent) {
      onMove?.call(event.position);
    } else if (event is PointerUpEvent) {
      _pointer = null;
      onUp?.call();
    } else if (event is PointerCancelEvent) {
      _pointer = null;
      onCancel?.call();
    }
    stopTrackingIfPointerNoLongerDown(event);
  }

  @override
  void rejectGesture(int pointer) {
    if (pointer == _pointer) {
      _pointer = null;
      onCancel?.call();
    }
    super.rejectGesture(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  String get debugDescription => 'sweep';
}
