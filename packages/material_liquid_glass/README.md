<p align="center">
  <img src="https://raw.githubusercontent.com/Krishak15/MaterialGlass-Flutter/main/packages/material_liquid_glass/doc/media/banner_dark.webp" alt="Material Glass: liquid glass components for Flutter" width="100%">
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-6A35D9" alt="License: MIT"></a>
  <img src="https://img.shields.io/badge/Flutter-3.47%2B-6A35D9?logo=flutter&logoColor=white" alt="Flutter 3.47 or newer">
  <img src="https://img.shields.io/badge/shader%20glass-Android%20%7C%20iOS%20%7C%20web%20%7C%20desktop-6A35D9" alt="Shader glass on Android, iOS, web and desktop">
</p>

<p align="center">
  Material liquid glass components for Flutter, in the style of Material 3 Expressive.<br>
  Real-time refraction, chromatic aberration, rim light and progressive blur, on mobile, web and desktop.
</p>

<p align="center">
  <a href="https://krishak15.github.io/MaterialGlass-Flutter/"><img src="https://raw.githubusercontent.com/Krishak15/MaterialGlass-Flutter/main/packages/material_liquid_glass/doc/media/live_demo.webp" alt="Go on, touch the glass. A finger opens a wheel of clear glass petals over a mountain, picks one and spins it. Open the playground." width="100%"></a>
</p>

<p align="center">
  <b><a href="https://krishak15.github.io/MaterialGlass-Flutter/">Press it, drag it, spin it: all 19 components are live in your browser →</a></b>
</p>

<p align="center">
  <a href="#examples">Examples</a> ·
  <a href="#install">Install</a> ·
  <a href="#quick-start">Quick start</a> ·
  <a href="#components">Components</a> ·
  <a href="#clear-glass">Clear glass</a> ·
  <a href="#change-the-look">Change the look</a> ·
  <a href="#performance">Performance</a> ·
  <a href="#known-limits">Known limits</a> ·
  <a href="#credits">Credits</a>
</p>

The glass bends, blurs and tints what is behind it, in the colors of your Material
theme or [clear](#clear-glass). Pieces that come close melt into one surface and
pinch off again. Every component moves on springs, follows
right-to-left layouts, speaks to screen readers and respects the phone's
reduced-motion setting.

This package is a Flutter port of
**[MaterialGlass](https://github.com/Rahkeen/MaterialGlass) by Rikin Marfatia**.
The navigation bar moves as the tab bar of
[liquid-glass](https://github.com/unzoid/liquid-glass) by unzoid does.
See [Credits](#credits).

> **Status: 0.8.0, early.** Android, iOS, the web, macOS, Windows and Linux get
> the shader glass. The web and desktop are new. The API can still change.

## Examples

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
| `GlassMorph` | A button that splits into a row of them | This port |
| `GlassMagnet` | Neighbors that pull at each other and melt together while one is pressed | This port |
| `GlassSwitch` | On or off, with a thumb that stretches across | This port |
| `GlassSlider` | A value, with a handle to drag or throw that melts in while held | This port |
| `GlassSearchBar` | A round button that a text field pours out of | This port |
| `GlassNavigationBar` | The parts of an app, with a lens that slides between them | This port |
| `GlassFloatingToolbar` | A pill of icons that a FAB shoots out of | Original |
| `GlassFabMenu` | A FAB that opens into a stack of actions | Original |
| `GlassPopover` | A button that grows a panel with anything in it | This port |
| `GlassMenu` | A button that opens into rows of actions | This port |
| `GlassRadialMenu` | Actions around a held finger | Original |
| `GlassMediaControls` | Play and pause, with replay and forward | Original |
| `GlassPetalWheel` | Petals to choose from, on a wheel that turns | This port |
| `GlassText` | A line of glass text whose letters melt into the next ones | This port |

And one that isn't glass: [`ProgressiveBlur`](#progressive-blur) blurs what scrolls toward
the top and the bottom, for an app bar and a bottom bar without a panel.

### Progressive blur

```dart
Stack(
  children: [
    ProgressiveBlur(
      top: MediaQuery.paddingOf(context).top + 110,
      bottom: MediaQuery.paddingOf(context).bottom + 130,
      color: scheme.surface,
      child: ListView(children: photos),
    ),
    const SafeArea(child: Text('Gallery')),
  ],
)
```

The blur is strongest at the edge and fades to nothing on the way in. `color` fades in
with it, so text there can be read. `hold` keeps a part of the reach fully blurred, for a
caption on a photo, and `falloff` sets how softly the rest fades. It needs no
`GlassScope`. For glass bars on it, make it the `backdrop` of one, and the glass bends
what is blurred.

### Magnet

```dart
GlassMagnet(
  children: [
    GlassIconButton(/* ... */),
    GlassIconButton(/* ... */),
    GlassIconButton(/* ... */),
  ],
)
```

Hold one, and its neighbors come over and melt into it. Any components work, also a
`GlassMorph` that opens. They share one surface, so a row of them is cheaper to draw than
the same ones apart.

### Navigation bar

```dart
GlassNavigationBar(
  items: const [
    GlassNavigationItem(
      icon: Icon(Icons.home_outlined),
      selectedIcon: Icon(Icons.home),
      label: 'Home',
    ),
    GlassNavigationItem(icon: Icon(Icons.person), label: 'You'),
  ],
  selectedIndex: _tab,
  onSelected: (index) => setState(() => _tab = index),
  minimized: _scrollingDown,
  onMinimizedChanged: (value) => setState(() => _scrollingDown = value),
  colors: GlassNavigationBarColors(
    container: scheme.primaryContainer,
    content: scheme.onPrimaryContainer,
    indicator: scheme.primary,
    selectedContent: scheme.onPrimary,
  ),
)
```

Touch it and the mark rises into a lens of clear glass, which bends the bar and the
icons under it and follows the finger. Its look is `lensAppearance`. Set a part of it to 0,
such as `GlassLensAppearance(dispersion: 0)`, to leave it out. `minimized`
folds the bar into a circle with the current item. You decide when, such as from a
`ScrollController`.

For a search, add a `GlassNavigationSearch`. Its round button sits beside the bar. A
tap folds the bar into a circle, and the button grows into a text field:

```dart
GlassNavigationBar(
  // The items and colors as above, and:
  search: GlassNavigationSearch(
    active: _searching,
    onActiveChanged: (value) => setState(() => _searching = value),
    hintText: 'Search your music',
    onChanged: _filter,
  ),
)
```

The circle, the back button and Escape all close it. Two things are up to you: keep
the bar above the keyboard, and show the results in the page while `_searching` is
true. The body of a `Scaffold` makes room for the keyboard by itself, but its
`bottomNavigationBar` doesn't.

### Petal wheel

```dart
GlassPetalWheel(
  open: _open,
  onOpenChanged: (value) => setState(() => _open = value),
  button: const GlassPetalWheelButton(
    icon: Icon(Icons.auto_awesome),
    label: 'Open the wheel',
    shape: GlassPetalButtonShape.squircle,
  ),
  petals: const [
    GlassPetal(icon: Icon(Icons.home), label: 'Home'),
    GlassPetal(icon: Icon(Icons.favorite), label: 'Saved'),
    GlassPetal(icon: Icon(Icons.person), label: 'You'),
  ],
  // An int?. Null for none chosen yet.
  selectedIndex: _petal,
  onSelected: (index) => setState(() => _petal = index),
  colors: GlassPetalWheelColors(
    container: scheme.primaryContainer,
    content: scheme.onPrimaryContainer,
    selectedContainer: scheme.primary,
    selectedContent: scheme.onPrimary,
  ),
)
```

The button melts into the petals and is gone while the wheel is open. A tap outside
closes the wheel, and with `closesOnSelected: true` so does a choice. Without a
`button`, the wheel stays open, or you open and close it with `open`.

### Text

```dart
GestureDetector(
  onTap: () => setState(() => _evening = !_evening),
  child: GlassText(
    _evening ? 'Good evening' : 'Good morning',
    font: GlassTextFont.script,
    fontSize: 72,
    entrance: GlassTextEntrance.write,
  ),
)
```

One line of text, bent from a clear glass tube. Change the text and only the letters that
change melt. The others slide over. With `entrance` it is written by a pen, or poured
from drops, when it first shows.

Use it for a few large words: a greeting, a clock, a score. For sentences, use a `Text`.

| Font | What it looks like | Based on |
| --- | --- | --- |
| `GlassTextFont.script` | Round handwriting that joins. The default | Borel |
| `GlassTextFont.cursive` | Thin school handwriting that joins | Playwrite IN |
| `GlassTextFont.neon` | Plain separate letters, like a neon sign | Tilt Neon |
| `GlassTextFont.deco` | Fine separate letters with wide circles | Poiret One |

These are not the fonts themselves. Only the center lines of their strokes were taken, and
the glass is drawn around those. They are under the
[SIL Open Font License 1.1](LICENSE), as the fonts are. You can't use a font of your own.

Good to know:

- **One line.** It never wraps. With too little room it gets smaller.
- **English letters, digits and signs.** A letter with an accent loses it, and a character
  the font doesn't have leaves a space. `GlassTextFont.neon.supports(text)` tells whether
  all of it is there.
- **An app carries only the fonts it names.** Each is about 15 to 70 KB of code.
- **Keep it to one or two on a screen.** Each has a pass over the screen of its own, and
  works out its glass again in every frame while it melts.
- **Taps.** It takes touches as a `Text` does, so a `GestureDetector` around it is enough.
- **Without the shader** the letters keep their shape and move the same, as a light tube
  with an edge and a highlight that doesn't bend what is behind it.
- **Less motion.** When the user has asked for that, the text changes at once.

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

## Clear glass

Glass takes the colors of your theme unless you say otherwise. A `GlassStyle`
changes what it is made of, for a whole screen or for part of one:

```dart
GlassScope(
  style: const GlassStyle.clear(),
  backdrop: photo,
  child: Column(
    children: [
      toolbar,
      // One component in another style.
      GlassTheme(style: const GlassStyle.tinted(), child: playButton),
    ],
  ),
)
```

| Style | What it is |
| --- | --- |
| `GlassStyle.tinted()` | The colors you give each component. The default |
| `GlassStyle.clear()` | No color of its own. It bends and splits the light at its edge and hardly blurs |
| `GlassStyle.frosted()` | Clear with a strong blur and richer colors. Easier to read on |

Every component works in every style. In clear and frosted glass a chosen piece
glows from the inside instead of taking the accent color. A switch and a slider keep
their accent color, as it says that they are on.

### Glass in the colors of a photo

`GlassStyle.ambient()` tints the glass with the color of what is behind it, in place
of the colors you give the components. Plain glass is a soft shade of it, and marks
and chosen pieces a strong one:

```dart
GlassScope(
  style: const GlassStyle.ambient(backdropTint: 0.6),
  backdrop: photo,
  child: controls,
)
```

Each piece looks at its own part of the backdrop, and its color fades over when that
changes. A colorless backdrop gives gray glass.

To keep clear or frosted glass and take only the color of what is chosen from the
photo, use `backdropAccent`:

```dart
const GlassStyle.clear(backdropAccent: true)
```

### Text that stays readable

On clear and frosted glass, text and icons turn light or dark with what is behind
them, and turn back when that changes. Each piece looks at its own place, and glass that
opens looks at where it is going to be. A `Text` or an `Icon` with a color of its own
keeps that color.

Clear glass gets no tint for this. Over a busy picture that can be hard to read. Then set
`veil`, and the glass itself gets a little darker or lighter where it has to, by no more
than that. Frosted glass does so by default, with 0.35. If the device asks for more
contrast, clear glass does as well.

| Parameter | Clear | What it does |
| --- | --- | --- |
| `content` | `adaptive` | `adaptive`, `light`, `dark`, or `themed` for the component's own colors |
| `lightContent`, `darkContent` | white, black | The two colors to choose from |
| `minimumContrast` | 4.5 | The contrast to reach. 4.5 is what WCAG asks for text |
| `veil` | 0 | The most the glass darkens or lightens for it. 0 is never |
| `tint` | 5% white | A color for all the glass |
| `tintStrength` | 0 | How much of each component's own tint is left |
| `selectedTint`, `selectedGlow` | 30% white, 0.6 | How a chosen piece looks |
| `appearance` | `GlassStyle.clearAppearance` | How the glass bends the light. See [Change the look](#change-the-look) |

The measuring happens on a tiny copy of `backdrop`, at most eight times a second and
only when `backdrop` changes. It can't see platform views, such as maps and videos,
and takes the average of the piece for a busy picture. Over those, choose `light` or
`dark` yourself, or use frosted glass.

For glass of your own, wrap what is on it in a `GlassContent`.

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
| `refractiveIndex` | 1.5 | How dense the glass is. 1 is air, 1.33 water, 1.5 glass. Below 1 bends the other way |
| `lightAngle` | π / 4 | Where the light on the edge comes from, clockwise from the right |
| `rimStrength` | 1 | How bright that light is |
| `rimSharpness` | 4 | How tightly it keeps to its angle |
| `rimFloor` | 0.15 | How much of it goes all the way around |
| `rimFalloff` | 1 | How thin the line of light is. Higher is thinner |
| `saturation` | 1 | How strong the colors behind the glass are |
| `contrast` | 1 | How far apart light and dark are behind the glass |
| `brightness` | 0 | Makes what is behind the glass lighter or darker, from -1 to 1 |
| `glowWidth` | 14 | How far in the glow of a chosen piece reaches |
| `shadowColor` | clear | The shadow around the glass, with `shadowBlur` and `shadowOffset` |

`sizedFor(height)` returns the same look with a bevel that suits glass of that
height. `tintAlpha`, on each component, sets how much the tint covers.

A style with an `appearance` of its own, such as `GlassStyle.clear()`, goes before the
components' looks. To change it, use `GlassStyle.clear(appearance: ...)`.

## Animation speed

Each component has the speed that suits it:

| Speed | What |
| --- | --- |
| 100% | Every press, and buttons, media controls, toolbars, the navigation bar, the FAB menu, switches, sliders, segmented buttons and the search bar |
| 75% | Glass that opens up: popovers, menus, morphs, petal wheels and the radial menu |

`GlassMotion` sets one speed for all that is in it. 1 is 100%, 2 is twice that and 0.5
is half. The bounce stays the same, and what a finger drags stays with it:

```dart
GlassMotion(speed: 1, child: MyApp())
```

When the user has asked for less motion, components still go to their new place at once.

## Keyboard, mouse and disabled

- **Keyboard.** Tab goes from one control to the next, with a ring around it. Enter
  and Space press it, and the arrow keys move a slider. The radial menu has no keys,
  as it opens under a held finger.
- **Mouse.** A control rises a little under the pointer.
- **Disabled.** Pass null for the callback of a button, switch, slider, segmented
  button, split button, morph, navigation bar or petal wheel. To turn off any other
  component, or a whole form, wrap it in `GlassEnabled(enabled: false, child: form)`.

`GlassShrink` shrinks glass away and back, such as when one screen makes way for
another. Don't fade glass with an `Opacity`, which hides the backdrop from it:

```dart
GlassShrink(scale: animation, child: toolbar)
```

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
  Put shapes that belong together in one `GlassGroup`, and components that do in one
  `GlassMagnet`.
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

- On macOS every component but `GlassMagnet` and `GlassText` was checked on one Mac with
  Apple silicon. Intel Macs are unchecked.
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
- `GlassMagnet` was checked in Chromium and with Impeller on Linux. It hasn't been tried
  on a real phone.
- `GlassText` was checked in Chromium and with Impeller, both on Linux and without a
  graphics chip. It hasn't been tried on a real phone, and its speed hasn't been measured.
- Clear glass, the colors of text on it, and the components new in 0.5.0 were checked
  in Chromium and with Impeller on Linux. They haven't been tried on a real phone.
- The radial menu can't be used with a keyboard. Screen readers can use it.
- Glass inside a parent that tilts it in depth, with a perspective, is not supported.
  Scaled, turned and mirrored parents are fine.
- The search bar has no paste menu unless you pass `contextMenuBuilder`.
- Colors don't come from a `ColorScheme` by themselves.

## Credits

The glass is the work of **Rikin Marfatia**, who made
[MaterialGlass](https://github.com/Rahkeen/MaterialGlass) for Jetpack Compose.
The navigation bar's lens and motion come from
[liquid-glass](https://github.com/unzoid/liquid-glass) by **unzoid**, which builds
on work by Glass HQ and **ktiays**. Both are under the MIT License.

The strokes of `GlassText` come from four open fonts:
[Borel](https://github.com/RosaWagner/Borel),
[Playwrite](https://github.com/TypeTogether/Playwrite),
[Tilt](https://github.com/googlefonts/Tilt-Fonts) and
[Poiret One](https://github.com/alexeiva/poiretone) by Denis Masharov. They are under the
SIL Open Font License 1.1.

Found a problem? Please report it here, not to them.

## License

MIT, except for the strokes of the fonts in `lib/src/text/fonts`, which are under the
SIL Open Font License 1.1. See [LICENSE](LICENSE), which has both licenses and the
copyright notices of the originals. Keep it with any copy you share.
