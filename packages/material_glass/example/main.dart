import 'package:flutter/material.dart';
import 'package:material_glass/material_glass.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Glass is on the first screen, so wait for the shader.
  await MaterialGlass.ensureInitialized();
  runApp(const ExampleApp());
}

/// A search bar, a switch and a slider over a list that scrolls.
class ExampleApp extends StatelessWidget {
  /// Creates the example.
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'material_glass',
        theme: ThemeData(colorSchemeSeed: Colors.teal),
        home: const _Home(),
      );
}

class _Home extends StatefulWidget {
  const _Home();

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  bool _searching = false;
  bool _bright = true;
  double _size = 0.5;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final names = [
      for (final color in Colors.primaries.indexed)
        if ('color ${color.$1}'.contains(_query.toLowerCase())) color,
    ];
    return Scaffold(
      body: GlassScope(
        // What the glass bends.
        backdrop: ListView(
          children: [
            for (final (index, color) in names)
              Container(
                height: 60 + 120 * _size,
                color: _bright ? color : color.shade900,
                alignment: Alignment.center,
                child: Text(
                  'Color $index',
                  style: const TextStyle(color: Colors.white, fontSize: 20),
                ),
              ),
          ],
        ),
        // The glass.
        child: SafeArea(
          minimum: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassSearchBar(
                expanded: _searching,
                onExpandedChanged: (value) =>
                    setState(() => _searching = value),
                onChanged: (text) => setState(() => _query = text),
                contextMenuBuilder: (context, field) =>
                    AdaptiveTextSelectionToolbar.editableText(
                  editableTextState: field,
                ),
                colors: GlassSearchBarColors(
                  button: scheme.primaryContainer,
                  buttonContent: scheme.onPrimaryContainer,
                  field: scheme.surface,
                  text: scheme.onSurface,
                  hint: scheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              Row(
                spacing: 16,
                children: [
                  GlassSwitch(
                    value: _bright,
                    onChanged: (value) => setState(() => _bright = value),
                    label: 'Bright colors',
                    colors: GlassSwitchColors(
                      track: scheme.surface,
                      thumb: scheme.outline,
                      checkedTrack: scheme.primary,
                      checkedThumb: scheme.onPrimary,
                    ),
                  ),
                  Expanded(
                    child: GlassSlider(
                      value: _size,
                      onChanged: (value) => setState(() => _size = value),
                      label: 'Row height',
                      colors: GlassSliderColors(
                        active: scheme.primary,
                        inactive: scheme.primaryContainer,
                        handle: scheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
