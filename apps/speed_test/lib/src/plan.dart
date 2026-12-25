import 'package:material_liquid_glass/material_liquid_glass.dart';

/// What is moving on screen during a run.
enum BenchScene {
  feed('One set of controls over a scrolling feed'),
  travel('Buttons shooting out and melting back'),
  lineup('Five glass groups moving together');

  const BenchScene(this.label);
  final String label;

  bool get toggles => this != feed;
  int get groups => this == lineup ? 5 : 1;
}

/// One way to draw the glass. No [config] means no glass at all, which is the
/// number to compare every other one with.
class BenchVariant {
  const BenchVariant(this.id, this.label, [this.config]);

  final String id;
  final String label;
  final GlassConfig? config;
}

const List<BenchVariant> kVariants = [
  BenchVariant('none', 'No glass'),
  BenchVariant('tint', 'Tint only', GlassConfig(engine: GlassEngineKind.tint)),
  BenchVariant(
    'frosted',
    'Plain blur',
    GlassConfig(engine: GlassEngineKind.frosted),
  ),
  BenchVariant('filter_pass', 'Filter, blur in its own pass', GlassConfig()),
  BenchVariant(
    'filter_shared',
    'Filter, blur pass, shared backdrop',
    GlassConfig(shareBackdrop: true),
  ),
  BenchVariant(
    'filter_shader',
    'Filter, blur in the shader',
    GlassConfig(blur: GlassBlur.shader),
  ),
  BenchVariant(
    'filter_sharp',
    'Filter, no blur',
    GlassConfig(blur: GlassBlur.none),
  ),
  BenchVariant(
    'capture_pass',
    'Capture, blur in its own pass',
    GlassConfig(engine: GlassEngineKind.capture),
  ),
  BenchVariant(
    'capture_shader',
    'Capture, blur in the shader',
    GlassConfig(engine: GlassEngineKind.capture, blur: GlassBlur.shader),
  ),
  BenchVariant(
    'capture_sharp',
    'Capture, no blur',
    GlassConfig(engine: GlassEngineKind.capture, blur: GlassBlur.none),
  ),
];

const Duration kGap = Duration(milliseconds: 300);
const Duration kFirstLook = Duration(milliseconds: 1000);
const Duration kSteady = Duration(milliseconds: 4000);

/// How long the whole test takes.
Duration get kTotal =>
    (kGap + kFirstLook + kSteady) *
    (kVariants.length * BenchScene.values.length);
