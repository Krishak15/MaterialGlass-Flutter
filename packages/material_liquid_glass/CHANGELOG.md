# Changelog

## 0.8.0

### Added

- `GlassMagnet`: lines up components that pull at each other and melt together while one is
  pressed or grows. They share one surface, which is also cheaper to draw.
- `GlassText`: a line of text bent from a clear glass tube. When its text changes, the
  letters that change melt and set as the new ones, and the others slide over. It comes
  in four fonts, as `GlassTextFont`, and can be written or poured when it first shows.
  Their strokes come from open fonts under the SIL Open Font License 1.1, whose text is
  now in `LICENSE`.

### Fixed

- The outline of glass no longer tears for a moment while several pieces come out of one
  another, as in a `GlassMorph` that opens.
- With Flutter 3.50 and newer, bent edges are smooth again on phones and desktops. The glass
  there read only the nearest pixel behind it, which made them jagged.

## 0.7.1

- Updated the documentation. No changes to the code.

## 0.7.0

### Added

- `ProgressiveBlur`: blurs what scrolls toward the top and the bottom, for an app bar and
  a bottom bar without a panel of their own. `hold` and `falloff` shape how it fades.

## 0.6.0

### Breaking

- `lensAppearance` of `GlassNavigationBar` is a `GlassLensAppearance` now, with a
  `refraction`, `dispersion`, `outline` and `shadow`.
- Removed `lensTint`, `follow`, `settle`, `lift` and `stretch` of
  `GlassNavigationBarDefaults`, and `firstRow` and `lastRow` of `GlassMenuDefaults`.

### Added

- `backdropAccent` for `GlassStyle.clear()` and `GlassStyle.frosted()`: marks, chosen
  pieces and whatever is on take the color of what is behind them, while the rest of the
  glass stays clear.
- `iconAtEnd` for `GlassPopover` and `GlassMenu`, for a button that drops down.
- `contentBlur` for `GlassPopover` and `GlassMenu`: how blurred what is in them starts.
- `SpringValue.flowing`, for glass of your own that opens at the speed of the components.
- Escape closes a `GlassFabMenu`, and the focus goes back to where it was.
- `GlassAppearance.refractiveIndex` can go below 1, for a shape that bends the other way
  and squeezes together what is around it.

### Changed

- Clear glass takes no tint to keep text readable: the `veil` of `GlassStyle.clear()` is 0
  instead of 0.4. For the old look, set `veil: 0.4`. Devices that ask for more contrast
  still get one.
- Text and icons on clear and frosted glass turn light or dark by all that is behind them,
  and not by the brightest and darkest spots.
- Glass that opens takes its time, at 0.75 times the speed before: `GlassPopover`,
  `GlassMenu`, `GlassMorph`, `GlassPetalWheel` and the radial menu. All else is as fast as
  it was. For the old speed everywhere, put a `GlassMotion(speed: 1)` around your app.
- What is in a `GlassPopover` or `GlassMenu` grows along with the glass and comes into
  focus as it lands. The rows of a menu come in together.
- The lens of `GlassNavigationBar` is clear glass that bends the bar, the icons and the
  names under it. Before, it was a solid color. How it looks and moves is ported from
  [liquid-glass](https://github.com/unzoid/liquid-glass) by unzoid.
- That lens rises and follows as soon as a finger is down, gets longer as it speeds up,
  and lets go on the item under the finger. The bar grows and leans along, and gives a
  little when it is pulled past its end.
- The items of `GlassNavigationBar` are at most 96 wide instead of 112.
- Less work in every frame: glass that moves over a still backdrop copies it far less
  often in browsers, and content on the glass is a layer of its own only while it fades.

### Fixed

- Clear and frosted glass that opens changed the color of its button, and got a tint
  after it landed. Every piece of `GlassFabMenu`, `GlassMorph`, `GlassPopover`,
  `GlassMenu`, `GlassPetalWheel` and the radial menu now reads its own part of the
  backdrop, at the place where it comes to rest.
- A `GlassSwitch` that is off was hard to tell from one that is on, on glass that takes
  its color from the backdrop.
- A closed `GlassPetalWheel` with a `button` kept Tab from going on.

## 0.5.0

- Added clear glass: `GlassStyle.clear()`, `GlassStyle.frosted()` and
  `GlassStyle.tinted()`, for a `GlassScope` or a `GlassTheme`. On clear glass, text and
  icons turn light or dark with what is behind them.
- Added `GlassStyle.ambient()`: glass tinted with the color of what is behind it.
- Glass that is drawn from a copy of the backdrop, as in browsers, reuses that copy while
  the backdrop stands still.
- Added `GlassNavigationBar`: a floating bar with a lens that follows the finger. It
  folds into a circle. With `search`, a `GlassNavigationSearch`, the button beside it
  grows into a text field while the bar folds away.
- Added `GlassMorph`: a button that splits into a row or column of them.
- Added `GlassPetalWheel`: petals or circles to choose from, on a wheel that turns. The
  chosen one takes its tint, moves out and tugs at its neighbors. With `button`, a
  `GlassPetalWheelButton`, it opens out of a circle or a squircle, and a tap outside
  closes it.
- Added `GlassMotion`, which sets how fast every component in it moves.
- Added to `GlassAppearance`: `refractiveIndex`, `lightAngle`, `rimStrength`,
  `rimSharpness`, `rimFloor`, `rimFalloff`, `saturation`, `contrast`, `brightness`,
  `glowWidth` and a shadow. The defaults look as before.
- Added keyboard use, a focus ring and hover to every component but the radial menu.
- Added disabled components. Buttons, switches, sliders and the like take null for
  their callback, whose type is now nullable. `GlassEnabled` turns off any component.
- Added `GlassShrink`, ported from the original.
- Added petals to `GlassShapeSpec`, with `form`, `bulge` and `turn`, and `glow`.
- `GlassPopover` and `GlassMenu` open much faster, and in a new way: a drop leaves the
  button and unrolls, and the rows of a menu come one after the other. For the old
  speed, set `expansionStiffness: 50`.
- Fixed glass in a scaled or turned parent, such as a `FittedBox`, which was cut off or
  bent the wrong place.
- Fixed a radial menu near a corner, which put items off the screen.

## 0.4.0

- Added `GlassPopover`: a button that grows a panel with anything in it. The panel
  opens above or below, stays on the screen and scrolls if it is too tall. It can
  cover its button, or stay attached to it with a neck of glass.
- Added `GlassMenu`: rows of actions in a popover. A press slides from row to row.
- Fixed the field of `GlassSearchBar` in browsers: with a screen reader on, it took
  no text.

## 0.3.0

- Glass with text on it now grows when the user asks for larger text. Before, the
  height was fixed and letters were cut off at large sizes. This covers
  `GlassButton`, `GlassButtonGroup`, `GlassSegmentedButton`, `GlassSplitButton`,
  `GlassSearchBar` and the items of `GlassFabMenu`. Nothing changes at the normal
  text size or below. A parent with a fixed height, such as an `AppBar`, limits
  the growth.
- Added `GlassButtonSize.heightFor`, `GlassSearchBarDefaults.heightFor` and
  `GlassSearchBarDefaults.minWidthFor`, for layouts that need to know the size.

## 0.2.1

- Components with too little room now show Flutter's overflow stripes and an
  error that says what to do, in debug builds. Before, they ran off the screen
  without a word. This covers `GlassFloatingToolbar`, `GlassButtonGroup`,
  `GlassSplitButton`, `GlassSegmentedButton`, `GlassMediaControls`,
  `GlassSearchBar` and `GlassFabMenu`.
- Added `GlassFloatingToolbarDefaults.widthFor`, to check that a toolbar fits,
  and `GlassSearchBarDefaults.minWidth`.
- `GlassFabMenu` keeps its close button on screen with a long label or too
  little height.
- Changing items under a finger no longer goes wrong. `GlassRadialMenu` and
  `GlassButtonGroup` don't crash, `GlassRadialMenu` runs the action it shows,
  and `GlassFloatingToolbar` doesn't select an item that is gone.
- From right to left, a component with too little room keeps its start on screen,
  not its end, and one with too much room sits at its start.
- `GlassMediaControls` now has a size in an `IntrinsicWidth` or
  `IntrinsicHeight`.
- Clear errors in debug builds, and no crash in release builds, for: too many
  menu items, a `selectedIndex` out of range, no items or segments, and a slider
  value that is not a number.
- A `GlassButtonGroup` told to be wide no longer gets too wide with one long
  label.
- Documented how many items suit a toolbar, and how to use SVG icons.

## 0.2.0

- Switched on the shader glass for the web, macOS, Windows and Linux. It hasn't
  been tried on a real Windows PC yet.
- Fixed the capture engine erasing the backdrop from the page in browsers.
- Made the blur cheaper in browsers.
- Added web, macOS and Windows to the example app.

## 0.1.1

- Gave the README a clearer layout, with captions on the examples.
- Fixed the README's images not showing on pub.dev right after a release.

## 0.1.0

- Added `GlassButton`, `GlassSwitch`, `GlassSegmentedButton`, `GlassSlider` and
  `GlassSearchBar`.
- Added `GlassSearchIcon`.
- Switched on the shader glass for iOS.
- Fixed the edges of `GlassFabMenu` and `GlassRadialMenu` breaking while they
  open and close.
- Documented every public member, and switched on the lint that keeps it so.
- Added a README, a parameter reference and an example app.

## 0.0.1

- Ported the glass and its seven components from
  [MaterialGlass](https://github.com/Rahkeen/MaterialGlass) by Rikin Marfatia.
