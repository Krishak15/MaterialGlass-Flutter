import 'package:flutter/widgets.dart';

import '../engine/glass_engine.dart';
import 'glass_scope.dart';

/// Paints the glass below it, instead of bending what is behind it.
///
/// For controls that lie on a pane of glass. Each piece of real glass reads the
/// screen again, and glass on glass is hard to make out. Painted ones cost about
/// as much as a rounded rectangle, and look and move the same otherwise. They
/// don't melt into each other.
///
/// Dialogs, sheets, toasts and tool panels do this for what is in them.
class GlassFlat extends StatelessWidget {
  /// Paints the glass in [child] if [flat] is true.
  const GlassFlat({super.key, this.flat = true, required this.child});

  /// Whether to paint it. If false, glass in [child] is real again, also in
  /// another [GlassFlat].
  final bool flat;

  /// Holds the glass.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = GlassScopeData.of(context);
    final real = scope.real ?? scope.config;
    return GlassScopeData(
      source: scope.source,
      backdropId: scope.backdropId,
      appearance: scope.appearance,
      real: real,
      config: flat ? const GlassConfig(engine: GlassEngineKind.tint) : real,
      child: child,
    );
  }
}
