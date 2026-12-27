<p align="center">
  <img src="https://raw.githubusercontent.com/Krishak15/MaterialGlass-Flutter/main/packages/material_liquid_glass/doc/media/banner_dark.webp" alt="Material Glass: liquid glass components for Flutter" width="100%">
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-6A35D9" alt="License: MIT"></a>
  <img src="https://img.shields.io/badge/Flutter-3.47%2B-6A35D9?logo=flutter&logoColor=white" alt="Flutter 3.47 or newer">
  <img src="https://img.shields.io/badge/shader%20glass-Android%20%7C%20iOS%20%7C%20web%20%7C%20desktop-6A35D9" alt="Shader glass on Android, iOS, web and desktop">
</p>

<p align="center">
  Material liquid glass for Flutter: surfaces and Material 3 Expressive components.
</p>

<p align="center">
  <a href="#examples">Examples</a> ·
  <a href="#install">Install</a> ·
  <a href="#quick-start">Quick start</a> ·
  <a href="#components">Components</a> ·
  <a href="#change-the-look">Change the look</a> ·
  <a href="#performance">Performance</a> ·
  <a href="#known-limits">Known limits</a> ·
  <a href="#credits">Credits</a>
</p>

The glass bends, blurs and tints what is behind it. Pieces that come close melt
into one surface and pinch off again. Every component moves on springs, follows
right-to-left layouts, speaks to screen readers and respects the phone's
reduced-motion setting.

This package is a Flutter port of
**[MaterialGlass](https://github.com/Rahkeen/MaterialGlass) by Rikin Marfatia**.
See [Credits](#credits).

> **Status: 0.4.0, early.** Android, iOS, the web, macOS, Windows and Linux get
> the shader glass. The web and desktop are new. The API can still change.

## Examples

**[Try every component in your browser](https://krishak15.github.io/MaterialGlass-Flutter/).**

Screen recordings of the components running on a phone.

| Floating toolbar | FAB menu |
| :---: | :---: |
| <img src="https://raw.githubusercontent.com/Krishak15/MaterialGlass-Flutter/main/packages/material_liquid_glass/doc/media/floating_toolbar.webp" alt="A glass toolbar tucks its FAB in and shoots it back out, then the selection slides across the icons" width="440"> | <img src="https://raw.githubusercontent.com/Krishak15/MaterialGlass-Flutter/main/packages/material_liquid_glass/doc/media/fab_menu.webp" alt="A glass FAB opens into three actions, changes color and closes again" width="260"> |
| The FAB melts out of the pill, and the selection slides across the icons | A FAB opens into a stack of glass actions |

## Install

You need Flutter 3.47 or newer.

```sh
flutter pub add material_liquid_glass
```

```dart
import 'package:material_liquid_glass/material_liquid_glass.dart';
```

The shader ships with the package. There is nothing to add to your own assets.

## Quick start

Glass needs a `GlassScope`. Its `backdrop` is what the glass bends, and its
`child` holds the glass.

```dart
GlassScope(
  backdrop: Image.asset('assets/photo.jpg', fit: BoxFit.cover),
  child: Center(
    child: GlassIconButton(
      onPressed: () {},
      icon: const Icon(Icons.favorite),
      label: 'Favorite',
      containerColor: Theme.of(context).colorScheme.primaryContainer,
      contentColor: Theme.of(context).colorScheme.onPrimaryContainer,
    ),
  ),
)
```

Three rules cover most of it:

1. **Put anything the glass should bend in `backdrop`.** Lists there still
   scroll, because touches pass through where there is no glass.
2. **You keep the state.** Components show the value you pass and tell you what
   the user asks for, as Flutter's own `Switch` does.
3. **Colors are plain.** `container` colors tint the glass and `content` colors
   go on top. Take them from your `ColorScheme`, or from anywhere else.

A complete app is in [example](example/lib/main.dart). To run it, clone the
repository and call `flutter run` in `packages/material_liquid_glass/example`.

## Warm up the shader

The first time a shader draws, the phone may have to prepare it, and that can
drop frames. `MaterialGlass.ensureInitialized` does that work early: it loads
the shader and draws it once offscreen.

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await MaterialGlass.ensureInitialized();
  runApp(const MyApp());
}
```

| | With `await` | Without `await` |
| --- | --- | --- |
| First frame | Waits for the warm-up | Comes at once |
| First glass | Full glass | Plain look until the shader is ready |
| Use it when | Glass is on the first screen | Glass comes later |

Good to know:

- **It is optional.** A `GlassScope` loads the shader by itself. You only lose
  the head start.
- **It never throws.** If the shader can't load, the error goes to
  `FlutterError.reportError` and glass keeps its plain look.
- **The draw gives up after two seconds**, so a stuck one can't hold up your
  app. Loading the shader has no such limit.
- **Call it once for each isolate.** Later calls load nothing new, but draw
  again.

To follow the shader yourself, listen to `GlassProgram.instance`:

```dart
ListenableBuilder(
  listenable: GlassProgram.instance,
  builder: (context, _) => Text(switch (GlassProgram.instance.state) {
    GlassProgramState.cold => 'Not asked for yet',
    GlassProgramState.loading => 'Loading',
    GlassProgramState.ready => 'Ready',
    GlassProgramState.failed => 'Failed: ${GlassProgram.instance.error}',
  }),
)
```

`GlassProgram.instance.loadTime` tells how long the load took.

## Components

Every parameter of every component is in
[doc/components.md](doc/components.md), and in the API docs your editor shows.

| Component | What it does | From |
| --- | --- | --- |
| `GlassButton` | A label, with an icon if you like | This port |
| `GlassIconButton` | A round button that squares off when pressed | Original |
| `GlassButtonGroup` | Toggles in a row that make room for each other | Original |
| `GlassSegmentedButton` | One choice, with a mark that stretches to it | This port |
| `GlassSplitButton` | An action and a toggle, side by side | Original |
| `GlassSwitch` | On or off, with a thumb that stretches across | This port |
| `GlassSlider` | A value, with a handle to drag or throw that melts in while held | This port |
| `GlassSearchBar` | A round button that a text field pours out of | This port |
| `GlassFloatingToolbar` | A pill of icons that a FAB shoots out of | Original |
| `GlassFabMenu` | A FAB that opens into a stack of actions | Original |
| `GlassPopover` | A button that grows a panel with anything in it | This port |
| `GlassMenu` | A button that opens into rows of actions | This port |
| `GlassRadialMenu` | Actions around a held finger | Original |
| `GlassMediaControls` | Play and pause, with replay and forward | Original |

### Popover and menu

```dart
GlassMenu(
  expanded: _open,
  onExpandedChanged: (value) => setState(() => _open = value),
  label: 'More',
  icon: const Icon(Icons.more_vert),
  colors: GlassPopoverColors(
    button: scheme.primaryContainer,
    buttonContent: scheme.onPrimaryContainer,
    panel: scheme.primaryContainer,
    panelContent: scheme.onPrimaryContainer,
  ),
  items: [
    GlassMenuItem(
      icon: const Icon(Icons.edit),
      label: 'Edit',
      onPressed: _edit,
    ),
    GlassMenuItem(
      icon: const Icon(Icons.share),
      label: 'Share',
      onPressed: _share,
    ),
  ],
)
```

For anything other than a list of actions, use `GlassPopover` and put your own
widgets in its `child`. Both take `side` and `align`. With `coversButton: true` the
button turns into the panel, and with `attached: true` a neck of glass keeps the two
together.

### Search bar

```dart
GlassSearchBar(
  expanded: _searching,
  onExpandedChanged: (value) => setState(() => _searching = value),
  onChanged: _filter,
  onSubmitted: _search,
  colors: GlassSearchBarColors(
    button: scheme.primaryContainer,
    buttonContent: scheme.onPrimaryContainer,
    field: scheme.surface,
    text: scheme.onSurface,
    hint: scheme.onSurfaceVariant,
  ),
  // The long-press menu with paste, from the Material library.
  contextMenuBuilder: (context, field) =>
      AdaptiveTextSelectionToolbar.editableText(editableTextState: field),
)
```

It needs an `Overlay` above it, which every `MaterialApp` and `Navigator` has.

### Switch, segmented button and slider

```dart
GlassSwitch(
  value: _wifi,
  onChanged: (value) => setState(() => _wifi = value),
  label: 'Wi-Fi',
  colors: switchColors,
)

GlassSegmentedButton<Period>(
  segments: const [
    GlassSegment(value: Period.day, child: Text('Day')),
    GlassSegment(value: Period.week, child: Text('Week')),
  ],
  selected: _period,
  onSelected: (value) => setState(() => _period = value),
  colors: segmentColors,
)

GlassSlider(
  value: _volume,
  onChanged: (value) => setState(() => _volume = value),
  onChangeEnd: _saveVolume,
  label: 'Volume',
  colors: sliderColors,
)
```

### Radial menu

It has three parts that share a `GlassRadialMenuController`, because the glass
also bends the dimmed screen and the lifted picture:

| Part | Where it goes |
| --- | --- |
| `GlassRadialMenuSource` | Around each thing that can be held, in `backdrop` |
| `GlassRadialMenuLift` | Last in `backdrop`, filling it |
| `GlassRadialMenu` | In `child`, filling it |

## Change the look

Pass a `GlassAppearance` to a component, a `GlassGroup` or the whole
`GlassScope`. The nearest one wins, and components bring their own.

| Parameter | Default | What it does |
| --- | --- | --- |
| `bevelWidth` | 20 | How far in from the edge the surface curves |
| `extrusion` | 6 | How tall the surface is |
| `strength` | 100 | How hard the bevel bends what is behind it |
| `aberration` | 32 | How far the colors split at the edge |
| `blurRadius` | 2 | How much the backdrop is blurred. 0 is sharp |

`sizedFor(height)` returns the same look with a bevel that suits glass of that
height. `tintAlpha`, on each component, sets how much the tint covers.

## Make your own glass

Any widget can be glass. Shapes in one `GlassGroup` are one surface, and melt
together when they are closer than `mergeRadius`:

```dart
GlassGroup(
  mergeRadius: 24,
  child: Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    children: [
      for (final icon in [Icons.add, Icons.remove])
        GlassShape(
          spec: () => const GlassShapeSpec(
            corners: GlassCorners.all(28),
            tint: Color(0x40FFFFFF),
          ),
          child: SizedBox.square(dimension: 56, child: Icon(icon)),
        ),
    ],
  ),
)
```

`spec` is read on every paint. To animate a shape without rebuilding it, pass
the animation as `listenable` and read its value inside `spec`. The first eight
shapes of a group melt together. Any more draw on their own.

## Choose how glass is drawn

`GlassScope.config` takes a `GlassConfig`. Most apps can leave it alone.

| Parameter | Default | What it does |
| --- | --- | --- |
| `engine` | `filter` | The engine to use where it can run. See below |
| `blur` | `pass` | Where the blur happens: `none`, `pass` or `shader` |
| `shareBackdrop` | `false` | Lets surfaces that don't overlap share one backdrop. Filter engine only |
| `origin` | `auto` | Lines up the filter engine while testing |
| `allowUntestedPlatforms` | `false` | Tries shader glass where it isn't switched on yet |

| Engine | What it draws | Where |
| --- | --- | --- |
| `filter` | The shader, over whatever is on screen | Phones and desktops, with Impeller |
| `capture` | The shader, over a picture of `backdrop` | Everywhere. Browsers always use it |
| `frosted` | A tint over a plain blur | Everywhere |
| `tint` | A tint and a border | Everywhere |

If an engine can't run, the next best one takes over by itself. Glass is never
blank.

### In a browser

Browsers can't run a shader as a filter, so the glass is drawn over a copy of
`backdrop`. Two things follow:

- Glass bends `backdrop` only, not other widgets in `child`.
- Platform views in `backdrop`, such as maps, videos and web pages, don't show
  through the glass.

To save time, a small blur happens in the shader, and a larger one works on a
copy at half the size.

## Performance

- Use one `GlassScope` for each screen, not one for each component.
- Each component is a surface of its own, with its own pass over the screen.
  Put shapes that belong together in one `GlassGroup`.
- `blurRadius: 0` or `GlassBlur.none` saves the blur pass.
- In a browser each group copies its part of `backdrop` on every frame, so keep
  the number of groups on screen low.
- Measure in profile mode on a real phone. Debug builds and emulators say
  nothing about speed.

## Test an app that uses it

Taps, layout and semantics test as usual. The test renderer doesn't draw glass
as a phone does, so ask for the plain look to keep tests steady:

```dart
GlassScope(
  config: const GlassConfig(engine: GlassEngineKind.tint),
  backdrop: backdrop,
  child: child,
)
```

## Known limits

- On macOS every component was checked on one Mac with Apple silicon. Intel Macs
  are unchecked.
- On Windows the glass hasn't been tried on a real computer yet. The same desktop
  engine was checked on Linux and macOS.
- In browsers every component was checked in Chromium, with both of Flutter's web
  renderers. Safari, Firefox and phone browsers are unchecked.
- On iOS the glass was compared with Android's, pixel by pixel, on a simulator.
- Speed was measured on one iPhone, an iPhone 13 at 60 Hz. In one run through
  the sandbox, 12 of 2,212 frames took longer than 16.7 ms.
- In Chromium on one Mac with an M5 chip, both web renderers kept up with 60 Hz.
  With several components moving, a typical frame took about 14.5 ms with
  CanvasKit, the default, and 4.4 ms with WebAssembly (`flutter build web
  --wasm`). Slower computers are unchecked and may drop frames with CanvasKit.
- Components have no disabled state, apart from the rows of a `GlassMenu`, and
  can't be reached with a keyboard. They don't react to a mouse hovering over them.
- A radial menu that is opened very near a corner can put an item partly off the
  screen.
- Glass inside a scaled or rotated parent, such as a `FittedBox` or a
  `ScaleTransition`, can be cut off or bend the wrong place.
- The search bar has no paste menu unless you pass `contextMenuBuilder`.
- Colors don't come from a `ColorScheme` by themselves.
- The original's `GlassShrink`, for screen transitions, isn't ported.

## Credits

The glass is the work of **Rikin Marfatia**, who made
[MaterialGlass](https://github.com/Rahkeen/MaterialGlass) for Jetpack Compose
and shared it under the MIT License. The shader, the shape and spring math, and
the components marked "Original" above are ported from it. This port is based on
commit `b7e7b6789a5365057dfdd83413ad056561f81bfe`, taken from the fork at
[Krishak15/MaterialGlass-Flutter](https://github.com/Krishak15/MaterialGlass-Flutter).

The components marked "This port" are not part of the original. They are built on
its glass. Please send problems with them here, not to Rikin.

## License

MIT. See [LICENSE](LICENSE), which keeps the original's copyright notice. Keep
it with any copy you share.
