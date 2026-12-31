# The glass sandbox

One page for each of the twenty-two components, one for clear glass, and one with most
of them together.
Every page has settings for the component, the glass, the colors and what is
behind it.

**Compiles and passes its tests** on Flutter 3.47.7. The places of the pieces
were compared with the original's formulas in 20,000 random states for each
component that moves them, and they match. How it all looks and moves on a phone
is unchecked.

## In your browser

The [live demo](https://krishak15.github.io/MaterialGlass-Flutter/) has a page for
each component: the sandbox as a preview, the code, and every parameter.
`.github/workflows/demo.yml` builds it again after each change on `main`.

To run only the sandbox, in `apps/speed_test`:

    flutter run -d chrome --wasm -t lib/sandbox.dart

To build the whole website:

    flutter build web --wasm -t lib/site.dart \
      --base-href /MaterialGlass-Flutter/ --no-web-resources-cdn
    dart run tool/build_site.dart

Then serve `build/web` as `/MaterialGlass-Flutter/`. The text comes from the
package's `README.md` and `doc/components.md`, and the code samples from
`test/site_snippets.dart`, so change them there.

## On a phone

In `apps/speed_test`, on an Android phone or an iPhone:

    flutter pub get
    flutter analyze
    flutter test
    flutter run --profile -t lib/sandbox.dart

An iPhone needs your Apple team set in Xcode first. The iOS simulator only runs
debug builds, so leave out `--profile` there.

`flutter run --profile` still opens the speed test. Its menu has the sandbox as
number 4.

## What to try

| Page | Try |
| --- | --- |
| Icon button | Press and hold. It squares off and grows |
| Button group | Hold one. The neighbors make room and the width stays |
| Split button | Toggle the arrow. Fold it into one button in the settings |
| Floating toolbar | Drag across the icons. Tap Home to move the FAB |
| FAB menu | Open it, land on an item and slide to another before you lift |
| Popover | Open it, then switch how it opens from inside the panel |
| Menu | Slide across the rows. Pick 24 rows to see it scroll |
| Dialog | Tap Remove. The glass comes up in the middle of the screen |
| Bottom sheet | Drag it up to its second stop, then throw it down |
| Toast | Swipe it back, or tap Undo |
| Tool panel | Change the photo. Tap a tool again to close its panel |
| Magnet | Hold a button. Its neighbors melt into it |
| Radial menu | Hold a picture, slide to an action, lift |
| Media controls | Play and pause, and tap again halfway |
| Button | Press it, and try every size |
| Morph | Open it, and tap again halfway |
| Navigation bar | Slide across it and let go. Fold it up in the settings |
| Petal wheel | Tap a petal. Turn the wheel and throw it |
| Clear glass | Watch the text turn light and dark |
| Switch | Tap, or drag across. The thumb stretches |
| Segmented button | Tap the far one and watch the mark stretch |
| Slider | Hold the handle. It melts into the track, then pinches off |
| Search bar | Tap it. The field pours out of the button |
| All together | Everything moves from one switch |

Tap **Settings** on a page to change the glass. **Drawn by** switches between
the two shader engines and the two plain looks, so a problem in one is easy to
tell from a problem in the component.

## Adding it to a copy you have changed

`material_glass_sandbox_add_on.zip` holds only new files. Add them from a
terminal, in the folder that has `apps` and `packages`:

    unzip -n ~/Downloads/material_glass_sandbox_add_on.zip

`-n` never overwrites a file. Don't drag the folders over in Finder, since that
can replace whole folders and your fixes with them. If your browser has already
unpacked the zip, use this instead:

    cp -Rn ~/Downloads/material_glass_sandbox_add_on/ .

The sandbox then runs with the command above right away.

Five files from the first version changed too. They aren't needed to run the
sandbox. `sandbox_edits.patch` has these edits, and
`patch -p1 < sandbox_edits.patch` applies them:

| File | Change |
| --- | --- |
| `packages/material_liquid_glass/lib/material_liquid_glass.dart` | One line: `export 'components.dart';` |
| `apps/speed_test/lib/main.dart` | One import, and the button that opens the sandbox |
| `README.md` | Mentions the sandbox |
| `tool/upstream/` | `upstream.json` and `UPSTREAM.md` list the new ports |

The speed test and the glass engines are as they were.

## Not in yet

- Ripples on the toolbar's icons, which need the Material library.
- Melting distance and speed settings for the media controls.
- Material color schemes. The sandbox makes its own colors.
