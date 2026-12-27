// Not part of the public API.
// ignore_for_file: public_member_api_docs
import 'package:flutter/widgets.dart';

import '../../widgets/glass_ink.dart';

/// Turns a component off along with its glass if it has nothing to call, or if
/// a [GlassEnabled] above it says so. Goes around the component's `GlassGroup`.
class GlassUsable extends StatelessWidget {
  const GlassUsable({super.key, required this.when, required this.child});

  final bool when;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final enabled = when && GlassEnabled.of(context);
    return GlassEnabled(
      enabled: enabled,
      child: ExcludeFocus(
        excluding: !enabled,
        child: AbsorbPointer(absorbing: !enabled, child: child),
      ),
    );
  }
}

/// Lets a keyboard and a mouse reach a piece of glass.
///
/// Tab goes to it, and Enter and Space use it. A ring shows where the focus is,
/// but only while a keyboard is in use.
class GlassFocusable extends StatefulWidget {
  const GlassFocusable({
    super.key,
    required this.onActivate,
    this.enabled = true,
    this.onHover,
    this.focusNode,
    this.onKeyEvent,
    this.corner,
    this.outset = 3,
    required this.child,
  });

  final VoidCallback? onActivate;
  final bool enabled;
  final ValueChanged<bool>? onHover;
  final FocusNode? focusNode;

  /// For keys besides Enter and Space.
  final KeyEventResult Function(KeyEvent event)? onKeyEvent;

  /// The corner of the ring's inside. Round if not given.
  final double? corner;

  /// How far outside the child the ring is. Below 0 is inside.
  final double outset;

  final Widget child;

  @override
  State<GlassFocusable> createState() => _GlassFocusableState();
}

class _GlassFocusableState extends State<GlassFocusable> {
  bool _focused = false;

  late final Map<Type, Action<Intent>> _actions = {
    ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: _activate),
    ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
      onInvoke: _activate,
    ),
  };

  void _activate(Intent intent) => widget.onActivate?.call();

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && GlassEnabled.of(context);
    Widget child = CustomPaint(
      foregroundPainter: _focused && enabled
          ? _RingPainter(widget.corner, widget.outset)
          : null,
      child: widget.child,
    );
    child = FocusableActionDetector(
      enabled: enabled,
      focusNode: widget.focusNode,
      // The components say what they are to screen readers by themselves.
      includeFocusSemantics: false,
      actions: widget.onActivate == null ? const {} : _actions,
      onShowFocusHighlight: (shows) => setState(() => _focused = shows),
      child: child,
    );
    if (widget.onKeyEvent case final onKey?) {
      // Around the one with the focus, which passes on what it has no use for.
      child = Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onKeyEvent: (_, event) => onKey(event),
        child: child,
      );
    }
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: enabled ? (_) => widget.onHover?.call(true) : null,
      onExit: (_) => widget.onHover?.call(false),
      child: child,
    );
  }
}

/// A light ring in a dark one, to show on any backdrop.
class _RingPainter extends CustomPainter {
  _RingPainter(this.corner, this.outset);

  final double? corner;
  final double outset;

  @override
  void paint(Canvas canvas, Size size) {
    final inside = corner ?? size.shortestSide / 2;
    void ring(double at, double width, Color color) {
      final box = (Offset.zero & size).inflate(at);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          box,
          Radius.circular((inside + at).clamp(0, box.shortestSide / 2)),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = color,
      );
    }

    ring(outset, 5, const Color(0xB3000000));
    ring(outset, 2.5, const Color(0xFFFFFFFF));
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.corner != corner || oldDelegate.outset != outset;
}
