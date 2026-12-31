# Component parameters

Every parameter of every component. The same text is in the API docs.

Parameters without a default are marked **required**, or *optional* if they may
be left out. Every widget also takes a `key`.

- [Button](#button)
- [Icon button](#icon-button)
- [Button group](#button-group)
- [Segmented button](#segmented-button)
- [Split button](#split-button)
- [Morph](#morph)
- [Magnet](#magnet)
- [Switch](#switch)
- [Slider](#slider)
- [Search bar](#search-bar)
- [Navigation bar](#navigation-bar)
- [Floating toolbar](#floating-toolbar)
- [FAB menu](#fab-menu)
- [Popover](#popover)
- [Menu](#menu)
- [Dialog](#dialog)
- [Bottom sheet](#bottom-sheet)
- [Toast](#toast)
- [Tool panel](#tool-panel)
- [Radial menu](#radial-menu)
- [Media controls](#media-controls)
- [Petal wheel](#petal-wheel)
- [Progressive blur](#progressive-blur)
- [Flat glass](#flat-glass)
- [Large text](#large-text)

## Button

### `GlassButton`

A glass pill with a label, and an icon if you give it one.

Pressed, it squares off a little and grows about its center. The growth is
drawn and not laid out, so nothing around it moves. For an icon alone, use
`GlassIconButton`.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `onPressed` | `VoidCallback?` | **required** | Called for each tap. Null turns it off. |
| `child` | `Widget` | **required** | The label, usually a `Text`. It takes its color and style from the button. |
| `containerColor` | `Color` | **required** | Tints the glass. A clear color leaves it clear. |
| `contentColor` | `Color` | **required** | The color of `child` and `icon`. |
| `icon` | `Widget?` | *optional* | Goes before `child`. |
| `size` | `GlassButtonSize` | `GlassButtonSize.medium` | The height, padding and label size. |
| `tintAlpha` | `double` | `0.75` | The strength of `containerColor`, from 0 (clear) to 1 (solid). |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass. Suits `size` if not given. |

## Icon button

### `GlassIconButton`

A round glass button with an icon.

Pressed, it squares off a little and grows about its center. The growth is
drawn and not laid out, so nothing around it moves.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `onPressed` | `VoidCallback?` | **required** | Called for each tap. Null turns it off. |
| `icon` | `Widget` | **required** | The icon. It takes its color and size from the button. |
| `label` | `String` | **required** | What a screen reader says. |
| `containerColor` | `Color` | **required** | Tints the glass. A clear color leaves it clear. |
| `contentColor` | `Color` | **required** | The color of `icon`. |
| `size` | `GlassButtonSize` | `GlassButtonSize.medium` | The height and the icon's size. |
| `width` | `GlassIconButtonWidth` | `GlassIconButtonWidth.standard` | How wide the button is for its height. |
| `tintAlpha` | `double` | `0.75` | The strength of `containerColor`, from 0 (clear) to 1 (solid). |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass. Suits `size` if not given. |

## Button group

### `GlassButtonGroup`

Toggle buttons in a row, all one glass surface.

A checked button rounds off into a pill. A pressed one grows and takes the
room from its neighbors, so the group keeps its width.

The caller decides what a tap does. For a single choice, check exactly one
and set `singleChoice`, which only changes what a screen reader says.

The buttons don't shrink or wrap. With too little width the rest is cut off, and
debug builds show
Flutter's overflow stripes and an error.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `checked` | `List<bool>` | **required** | One entry for each button. |
| `onCheckedChanged` | `void Function(int index, bool checked)?` | **required** | Called for a tap, with the button's index and the state it asks for. Null turns it off. |
| `itemBuilder` | `IndexedWidgetBuilder` | **required** | The content of the button at an index, usually a `Text`. |
| `colors` | `GlassButtonGroupColors` | **required** | The colors of the buttons. |
| `size` | `GlassButtonSize` | `GlassButtonSize.medium` | The height, padding and label size. |
| `singleChoice` | `bool` | `false` | Whether a screen reader presents the buttons as one choice. It doesn't uncheck the others. The caller does that. |
| `gap` | `double` | `4` | The space between buttons. |
| `tintAlpha` | `double` | `0.75` | The strength of the tints, from 0 (clear) to 1 (solid). |
| `checkedStiffness` | `double` | `400` | How stiff the spring into and out of checked is. |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass. The component's own default if not given. |

### `GlassButtonGroupColors`

Container colors tint the glass, content colors go on top.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `container` | `Color` | **required** | Tints a button that isn't checked. |
| `content` | `Color` | **required** | The label and icon of a button that isn't checked. |
| `checkedContainer` | `Color` | **required** | Tints a checked button. |
| `checkedContent` | `Color` | **required** | The label and icon of a checked button. |

## Segmented button

### `GlassSegmentedButton`

A single choice from a few, in one glass pill.

The mark behind the choice slides to the next one. Its front edge moves
faster than its back edge, so it stretches on the way. Tap a segment, or
drag across them.

Every segment is as wide as the widest. For more than one choice at a
time, use `GlassButtonGroup`.

With too little width text is cut short, and debug builds show
Flutter's overflow stripes and an error.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `segments` | `List<GlassSegment<T>>` | **required** | The choices, from start to end. |
| `selected` | `T` | **required** | The `GlassSegment.value` of the current choice. It has to be one of `segments`. |
| `onSelected` | `ValueChanged<T>?` | **required** | Called when another segment is tapped or dragged onto. Null turns it off. |
| `colors` | `GlassSegmentedButtonColors` | **required** | The colors of the glass, the mark and the content. |
| `size` | `GlassButtonSize` | `GlassButtonSize.small` | The height, padding and label size. |
| `tintAlpha` | `double` | `0.75` | The strength of the glass's tint, from 0 (clear) to 1 (solid). |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass. Suits `size` if not given. |

### `GlassSegment`

One choice in a `GlassSegmentedButton`.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `value` | `T` | **required** | What the button reports when this is picked. Unique in its button. |
| `child` | `Widget` | **required** | The content, usually a `Text` or an icon. |
| `label` | `String?` | *optional* | What a screen reader says, if `child` is only an icon. |

### `GlassSegmentedButtonColors`

The colors of a `GlassSegmentedButton`.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `container` | `Color` | **required** | Tints the glass behind every segment. |
| `content` | `Color` | **required** | The icons and labels that aren't selected. |
| `selectedContainer` | `Color` | **required** | The solid pill behind the selected segment. Not glass. |
| `selectedContent` | `Color` | **required** | The selected icon and label. |

## Split button

### `GlassSplitButton`

A leading action and a trailing toggle, two pieces of one glass surface.

A pressed side grows and squeezes the seam before the other side gives
way. Checked, the trailing side rounds off and changes color.

With too little width the trailing side is cut off, and debug builds show Flutter's
overflow stripes and an error.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `onLeadingPressed` | `VoidCallback?` | **required** | Called when the leading side is tapped. Null turns it off. |
| `checked` | `bool` | **required** | Whether the trailing side is checked. |
| `onCheckedChanged` | `ValueChanged<bool>?` | **required** | Called with the state a tap on the trailing side asks for. Null turns it off. |
| `leading` | `List<Widget>` | **required** | What is on the leading side: an icon, a label, or both in this order. |
| `colors` | `GlassSplitButtonColors` | **required** | The colors of both sides. |
| `leadingLabel` | `String?` | *optional* | What a screen reader says for the leading side, if `leading` is only an icon. |
| `trailingLabel` | `String` | `'More options'` | What a screen reader says for the trailing side. |
| `trailingBuilder` | `Widget Function(BuildContext context, double progress)?` | *optional* | Builds the trailing content for how checked it is, from 0 to 1. A chevron that turns, if not given. |
| `size` | `GlassButtonSize` | `GlassButtonSize.medium` | The height, padding and label size. |
| `gap` | `double` | `4` | The space between the two sides. |
| `tintAlpha` | `double` | `0.75` | The strength of the tints, from 0 (clear) to 1 (solid). |
| `checkedStiffness` | `double` | `400` | How stiff the spring into and out of checked is. Higher is faster. |
| `outline` | `Color?` | *optional* | Draws an outline on the glass. For clear glass. |
| `collapse` | `ValueListenable<double>?` | *optional* | Folds the button into its trailing side, from 0 (split) to 1 (a wide icon button). The trailing edge stays put. |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass. Suits `size` if not given. |

### `GlassSplitButtonColors`

Container colors tint the glass, content colors go on top.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `leadingContainer` | `Color` | **required** | Tints the leading side. |
| `leadingContent` | `Color` | **required** | The label and icon on the leading side. |
| `trailingContainer` | `Color` | **required** | Tints the trailing side while it isn't checked. |
| `trailingContent` | `Color` | **required** | The icon on the trailing side while it isn't checked. |
| `checkedContainer` | `Color` | **required** | Tints the trailing side while checked. |
| `checkedContent` | `Color` | **required** | The icon on the trailing side while checked. |

## Morph

### `GlassMorph`

One glass button that splits into a row of them, and gathers them again.

The buttons pull out of the first one, stay joined by a neck of glass for a
while, and pinch off one after the other. Tap the first button to open and
close it. It can turn around halfway and keeps its speed.

It takes up the room of the open row at all times, so nothing around it
moves.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `expanded` | `bool` | **required** | Whether the buttons are out. |
| `onExpandedChanged` | `ValueChanged<bool>?` | **required** | Called with what the user asks for by tapping the first button. Null turns the whole component off. |
| `items` | `List<GlassMorphItem>` | **required** | The buttons that come out of the first one, in order. |
| `label` | `String` | **required** | What a screen reader says for the first button. |
| `colors` | `GlassMorphColors` | **required** | The colors of the glass and the icons. |
| `icon` | `Widget?` | *optional* | The icon on the first button. A plus that turns into a cross if neither this nor `iconBuilder` is given. |
| `iconBuilder` | `Widget Function(BuildContext context, double progress)?` | *optional* | Builds an icon that follows the move, from 0 (closed) to 1 (open). A bounce takes it a little past 1. Used instead of `icon`. |
| `size` | `GlassButtonSize` | `GlassButtonSize.medium` | The size of the buttons. |
| `direction` | `Axis` | `Axis.horizontal` | Whether they come out in a row or in a column. |
| `anchor` | `GlassMorphAnchor` | `GlassMorphAnchor.center` | Where the closed button sits in the room of the open ones. |
| `gap` | `double` | `GlassMorphDefaults.gap` | The space between two buttons. |
| `closesOnPressed` | `bool` | `false` | Whether tapping one of `items` also asks to close it. |
| `tintAlpha` | `double` | `0.75` | The strength of the tints, from 0 (clear) to 1 (solid). |
| `travelMergeRadius` | `double` | `GlassMorphDefaults.travelMergeRadius` | How far the buttons reach to melt into each other halfway through a move. |
| `openSpring` | `GlassSpring` | `GlassMorphDefaults.openSpring` | Splits the first button up. |
| `closeSpring` | `GlassSpring` | `GlassMorphDefaults.closeSpring` | Gathers them again. |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass. Suits `size` if not given. |

### `GlassMorphItem`

One of the buttons a `GlassMorph` splits into.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `icon` | `Widget` | **required** | The icon. It takes its color and size from the button. |
| `label` | `String` | **required** | What a screen reader says for the button. |
| `onPressed` | `VoidCallback?` | **required** | Called when the button is tapped. Null turns this button off. |

### `GlassMorphColors`

The colors of a `GlassMorph`.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `container` | `Color` | **required** | Tints the buttons, and the first one while it is closed. |
| `content` | `Color` | **required** | The icons on them. |
| `openContainer` | `Color` | **required** | Tints the first button while it is open. |
| `openContent` | `Color` | **required** | The icon on it. |

## Magnet

### `GlassMagnet`

Lines up glass components that pull at each other like magnets.

While one is pressed, or grows as a `GlassMorph` does when it opens, its neighbors move
toward it and melt into it. Let go, they pinch off and bounce back to their places.

Usually each component is a surface of its own, which can't melt into another. In here they
all share one, which also makes a row of them cheaper to draw. It can hold eight shapes,
such as eight buttons. More still work, but don't melt.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `children` | `List<Widget>` | **required** | The components, such as `GlassIconButton`, `GlassButton`, `GlassSwitch` and `GlassMorph`. |
| `direction` | `Axis` | `Axis.horizontal` | How they are lined up. |
| `spacing` | `double` | `GlassMagnetDefaults.spacing` | The space between them. |
| `pull` | `double` | `GlassMagnetDefaults.pull` | How far a neighbor comes closer, as a share of `spacing`. 0 leaves it in its place. |
| `meltRadius` | `double` | `GlassMagnetDefaults.meltRadius` | How far a component reaches to melt into its neighbors. 0 keeps them apart. |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass, which they all share. Suits components that are 56 high if not given. |

## Switch

### `GlassSwitch`

A glass track with a thumb that stretches from one end to the other.

The thumb's front edge moves faster than its back edge, so it pulls like a
drop and then catches up. Tap it, or drag across it.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `value` | `bool` | **required** | Whether the switch is on. |
| `onChanged` | `ValueChanged<bool>?` | **required** | Called with the value the user asks for. Null turns it off. |
| `label` | `String` | **required** | What a screen reader says. |
| `colors` | `GlassSwitchColors` | **required** | The colors of the track and the thumb. |
| `tintAlpha` | `double` | `0.75` | The strength of the track's tint, from 0 (clear) to 1 (solid). |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass. `GlassSwitchDefaults.appearance` if not given. |

### `GlassSwitchColors`

The colors of a `GlassSwitch`.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `track` | `Color` | **required** | Tints the track while off. |
| `thumb` | `Color` | **required** | The solid thumb while off. Not glass. |
| `checkedTrack` | `Color` | **required** | Tints the track while on. |
| `checkedThumb` | `Color` | **required** | The solid thumb while on. Not glass. |

## Slider

### `GlassSlider`

A glass track cut in two by a glass handle.

While held, the handle melts into the track on both sides. Let go, and the
three pieces pinch off again. Tap anywhere on it, or drag.

It keeps the speed of a finger: a flick throws the handle on, and pulling
past an end stretches the slider until it springs back.

It is as wide as its parent allows.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `value` | `double` | **required** | The current value. Anything outside `min` and `max` shows at the nearer end. |
| `onChanged` | `ValueChanged<double>?` | **required** | Called with each new value during a drag and the throw after it, and once for a tap. Null turns it off. |
| `label` | `String` | **required** | What a screen reader says. |
| `colors` | `GlassSliderColors` | **required** | The colors of the track and the handle. |
| `min` | `double` | `0` | The value at the start. |
| `max` | `double` | `1` | The value at the end. |
| `onChangeEnd` | `ValueChanged<double>?` | *optional* | Called with the last value when a tap or a drag ends, after any throw. For work that is too slow to do on every change, such as seeking. |
| `tintAlpha` | `double` | `0.75` | The strength of the tints, from 0 (clear) to 1 (solid). |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass. `GlassSliderDefaults.appearance` if not given. |

### `GlassSliderColors`

The colors of a `GlassSlider`. Each one tints glass.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `active` | `Color` | **required** | Tints the track before the handle. |
| `inactive` | `Color` | **required** | Tints the track after the handle. |
| `handle` | `Color` | **required** | Tints the handle. |

## Search bar

### `GlassSearchBar`

A round search button that a glass text field oozes out of.

Opening, the field leaves the button like a drop: it stretches, thins at
the neck and pinches off. The button turns into a close button. Closing
runs it backward and leaves the text as it was.

The open field takes the focus, which brings up the keyboard. The bar grows
toward the end of the line, so align it to the start of its space.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `expanded` | `bool` | **required** | Whether the field is out. |
| `onExpandedChanged` | `ValueChanged<bool>` | **required** | Called with what the user asks for by tapping the round button. |
| `colors` | `GlassSearchBarColors` | **required** | The colors of the glass and what is on it. |
| `controller` | `TextEditingController?` | *optional* | Holds the text. The bar makes its own if this isn't given. |
| `focusNode` | `FocusNode?` | *optional* | The field's focus. The bar makes its own if this isn't given. |
| `onChanged` | `ValueChanged<String>?` | *optional* | Called for each change the user makes, clearing included. |
| `onSubmitted` | `ValueChanged<String>?` | *optional* | Called when the keyboard's search key is pressed. |
| `hintText` | `String` | `'Search'` | Shown while the field is empty. |
| `searchLabel` | `String` | `'Search'` | What a screen reader says for the button while closed. |
| `closeLabel` | `String` | `'Close search'` | What a screen reader says for the button while open. |
| `clearLabel` | `String` | `'Clear'` | What a screen reader says for the button that empties the field. |
| `searchIcon` | `Widget` | `const GlassSearchIcon()` | The button's icon while closed. |
| `maxWidth` | `double` | `GlassSearchBarDefaults.maxWidth` | The most room the open bar takes, button included. It never takes more than its parent allows, and needs at least `GlassSearchBarDefaults.minWidth`, 176, or more with [large text](#large-text). |
| `contextMenuBuilder` | `EditableTextContextMenuBuilder?` | *optional* | Builds the menu for cut, copy and paste. There is none if this isn't given, because the platform's own belong to the Material and Cupertino libraries. |
| `tintAlpha` | `double` | `0.75` | The strength of the tints, from 0 (clear) to 1 (solid). |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass. `GlassSearchBarDefaults.appearance` if not given. |

### `GlassSearchBarColors`

The colors of a `GlassSearchBar`.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `button` | `Color` | **required** | Tints the round button. |
| `buttonContent` | `Color` | **required** | The search and close icons. |
| `field` | `Color` | **required** | Tints the field. |
| `text` | `Color` | **required** | The typed text, the cursor and the clear icon. |
| `hint` | `Color` | **required** | The hint, shown while the field is empty. |

## Navigation bar

### `GlassNavigationBar`

A floating glass bar at the bottom of a screen, to go between its parts.

Touch it and the mark rises into a lens of clear glass, which bends the bar and
what is on it. The lens goes after the finger, gets longer as it speeds up and
higher as it brakes, and the whole bar grows and leans along. Let go and it falls
on the item under the finger. The motion and the optics are those of the tab bar
of unzoid's liquid-glass, at its own pace at the usual `GlassMotion` speed.

With a `search` there is a button beside it that grows into a text field,
while the bar folds to a circle. Keep the bar above the keyboard, as in the
body of a `Scaffold`.

Set `minimized` to fold it to a circle with the current item, such as while
the user scrolls down. It is as wide as its parent lets it, up to
`GlassNavigationBarDefaults.maxItemWidth` for each item.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `items` | `List<GlassNavigationItem>` | **required** | The places to go, from start to end. Three to five work best. |
| `selectedIndex` | `int` | **required** | The place in `items` of the current one. |
| `onSelected` | `ValueChanged<int>?` | **required** | Called when another item is tapped or slid onto. Also called with the current one when it is tapped again, such as to scroll to the top. Null turns the bar off. |
| `colors` | `GlassNavigationBarColors` | **required** | The colors of the glass, the mark and the content. |
| `action` | `GlassNavigationAction?` | *optional* | A button beside the bar. |
| `search` | `GlassNavigationSearch?` | *optional* | A search button beside the bar, in place of an `action`. |
| `showLabels` | `bool` | `true` | Whether the names are under the icons. A screen reader says them anyway. |
| `minimized` | `bool` | `false` | Whether the bar is folded to a circle. |
| `onMinimizedChanged` | `ValueChanged<bool>?` | *optional* | Called with false when the folded bar is tapped. |
| `expandLabel` | `String` | `'Show navigation'` | What a screen reader says for the folded bar, after the current item. |
| `tintAlpha` | `double` | `0.75` | The strength of the glass's tint, from 0 (clear) to 1 (solid). |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass. The component's own default if not given. |
| `lensAppearance` | `GlassLensAppearance` | `GlassNavigationBarDefaults.lensAppearance` | The look of the lens: its `refraction`, `dispersion`, `outline` and `shadow`. 1 is the usual strength of each. |
| `magnification` | `double` | `GlassNavigationBarDefaults.magnification` | How much larger things look in the lens. 1 is as they are. |

### `GlassNavigationItem`

One place a `GlassNavigationBar` goes to.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `icon` | `Widget` | **required** | The icon. It takes its color and size from the bar. |
| `label` | `String` | **required** | The name under the icon, and for a screen reader. |
| `selectedIcon` | `Widget?` | *optional* | The icon while it is chosen, such as a filled one. `icon` if not given. |

### `GlassNavigationAction`

A round button beside a `GlassNavigationBar`, such as for search.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `icon` | `Widget` | **required** | The icon. |
| `label` | `String` | **required** | What a screen reader says for the button. |
| `onPressed` | `VoidCallback` | **required** | Called when the button is tapped. |

### `GlassNavigationSearch`

The search button beside a `GlassNavigationBar`, which grows into a text field.

The bar folds to a circle with the current item to make room. A tap on that
circle, the back button or Escape asks to close the field.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `active` | `bool` | **required** | Whether the text field is open. |
| `onActiveChanged` | `ValueChanged<bool>` | **required** | Called with what the user asks for by tapping the button, or the bar while it is folded. |
| `icon` | `Widget` | `const GlassSearchIcon()` | The icon on the button. It stays at the start of the field. |
| `label` | `String` | `'Search'` | What a screen reader says for the button. |
| `hintText` | `String` | `'Search'` | Shown while the field is empty. |
| `closeLabel` | `String` | `'Close search'` | What a screen reader says for the folded bar, after the current item. |
| `clearLabel` | `String` | `'Clear'` | What a screen reader says for the button that empties the field. |
| `controller` | `TextEditingController?` | *optional* | Holds the text. The bar keeps its own if not given. |
| `focusNode` | `FocusNode?` | *optional* | The field's focus. The bar keeps its own if not given. |
| `onChanged` | `ValueChanged<String>?` | *optional* | Called with the text whenever it changes. |
| `onSubmitted` | `ValueChanged<String>?` | *optional* | Called with the text when the user is done, such as with Enter. |
| `contextMenuBuilder` | `EditableTextContextMenuBuilder?` | *optional* | Builds the menu to cut, copy and paste. There is none if not given. |

### `GlassNavigationBarColors`

The colors of a `GlassNavigationBar`.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `container` | `Color` | **required** | Tints the bar and the button beside it. |
| `content` | `Color` | **required** | The icons and names. |
| `indicator` | `Color` | **required** | The mark under the chosen item. |
| `selectedContent` | `Color` | **required** | The icon and the name of the chosen item. |

## Floating toolbar

### `GlassFloatingToolbar`

A glass pill of icons with a FAB beside it.

The FAB shoots out of the pill and slides back in, melting into it on the
way. Tap an item, or drag across them, to move the selection.

Three to five items suit a phone. There is no set limit, but the toolbar doesn't
shrink or scroll: with more than fit, the rest is cut off, and debug builds show
Flutter's overflow stripes and an error. The FAB is extra, and there is one.

| Items | Width with the FAB | Without the FAB |
| --- | --- | --- |
| 3 | 240 | 176 |
| 4 | 288 | 224 |
| 5 | 336 | 272 |
| 6 | 384 | 320 |

These are for the baseline FAB. `GlassFloatingToolbarDefaults.widthFor` gives
the width for any count and FAB size, to check it against the screen's.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `items` | `List<GlassToolbarItem>` | **required** | The buttons, from start to end. Three to five suit a phone. |
| `selectedIndex` | `int` | **required** | Which of `items` is selected. It has to be one of them. |
| `onSelected` | `ValueChanged<int>` | **required** | Called for a tap, also on the selected item, and for each item a drag crosses into. |
| `showFab` | `bool` | **required** | Whether the FAB is out. If not, it hides behind the pill. |
| `onFabPressed` | `VoidCallback` | **required** | Called when the FAB is tapped. |
| `colors` | `GlassToolbarColors` | **required** | The colors of the pill, the selection and the FAB. |
| `fabIcon` | `Widget` | `const GlassAddIcon()` | The icon on the FAB. |
| `fabLabel` | `String` | `'Add'` | What a screen reader says for the FAB. |
| `fabSize` | `GlassFabSize` | `GlassFabSize.baseline` | The size of the FAB. |
| `recenter` | `bool` | `true` | Whether the toolbar's width follows the FAB, which keeps it centered. If not, the pill never moves. |
| `tintAlpha` | `double` | `0.75` | The strength of the tints, from 0 (clear) to 1 (solid). |
| `travelMergeRadius` | `double` | `GlassFloatingToolbarDefaults.travelMergeRadius` | How far the pieces reach to melt into each other halfway through a move. |
| `expansionStiffness` | `double` | `50` | How stiff the spring that moves the FAB in and out is. Higher is faster. |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass. The component's own default if not given. |

### `GlassToolbarItem`

One button in a `GlassFloatingToolbar`.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `icon` | `Widget` | **required** | The button's icon. Any widget works. |
| `label` | `String` | **required** | What a screen reader says. |

`Icon` and `ImageIcon` take the toolbar's color and size by themselves. An SVG
has to read them, here with the `flutter_svg` package:

```dart
GlassToolbarItem(
  icon: Builder(
    builder: (context) {
      final theme = IconTheme.of(context);
      return SvgPicture.asset(
        'assets/home.svg',
        width: theme.size,
        height: theme.size,
        colorFilter: ColorFilter.mode(theme.color!, BlendMode.srcIn),
      );
    },
  ),
  label: 'Home',
)
```

Leave out `colorFilter` to keep the picture's own colors. The same works for
`fabIcon`.

### `GlassToolbarColors`

The colors of a `GlassFloatingToolbar`.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `container` | `Color` | **required** | Tints the pill. |
| `content` | `Color` | **required** | The icons that aren't selected. |
| `selectedContainer` | `Color` | **required** | The solid pill behind the selected item. Not glass. |
| `selectedContent` | `Color` | **required** | The selected icon. |
| `fabContainer` | `Color` | **required** | Tints the FAB. |
| `fabContent` | `Color` | **required** | The icon on the FAB. |

## FAB menu

### `GlassFabMenu`

A FAB that opens into a stack of labeled glass actions.

The items bead out of the FAB while it turns into a close button, travel
up, pinch off and unroll. A press can slide from one item to the next, and
lifting runs the one under the finger. The close button, the back button and Escape
ask to close it, and the focus then goes back to where it was.

It takes up the space of the open stack, so align it to the bottom end.

A label that is too long for the width is cut short. The stack doesn't scroll: with
too little height the far items are cut off, and debug builds show
Flutter's overflow stripes and an error.

It can only fit itself to a parent that says how much room there is, such as an
`Align` in a `Positioned.fill`. A `Positioned` with just `right` and `bottom`
doesn't.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `expanded` | `bool` | **required** | Whether the menu is open. |
| `onExpandedChanged` | `ValueChanged<bool>` | **required** | Called with what the user asks for with the FAB, the back button or Escape. |
| `items` | `List<GlassFabMenuItem>` | **required** | Nearest the FAB first, and no more than `GlassFabMenuDefaults.maxItems`. |
| `colors` | `GlassFabMenuColors` | **required** | The colors of the FAB, the close button and the items. |
| `fabSize` | `GlassFabSize` | `GlassFabSize.medium` | The size of the closed FAB. |
| `fabIconBuilder` | `Widget Function(BuildContext context, double progress)?` | *optional* | Builds the FAB's icon for how open the menu is, from 0 to 1. A plus that turns into a cross, if not given. |
| `fabLabel` | `String` | `'Toggle menu'` | What a screen reader says for the FAB, with whether it is open. |
| `closeLabel` | `String` | `'Close menu'` | What a screen reader calls the action on the top item that closes the menu. |
| `tintAlpha` | `double` | `0.75` | The strength of the tints, from 0 (clear) to 1 (solid). |
| `travelMergeRadius` | `double` | `GlassFabMenuDefaults.travelMergeRadius` | How far the pieces reach to melt into each other halfway through a move. |
| `stagger` | `Duration` | `GlassFabMenuDefaults.stagger` | Between one item setting off and the next. |
| `expansionStiffness` | `double` | `50` | How stiff the spring that opens and closes it is. Higher is faster. |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass. The component's own default if not given. |

### `GlassFabMenuItem`

One action in a `GlassFabMenu`.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `icon` | `Widget` | **required** | Goes before the label. |
| `label` | `String` | **required** | The text on the item, which a screen reader also says. |
| `onPressed` | `VoidCallback` | **required** | The menu stays open unless this closes it. |

### `GlassFabMenuColors`

The colors of a `GlassFabMenu`.

Container colors tint the glass, content colors go on top.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `fabContainer` | `Color` | **required** | Tints the closed FAB. |
| `fabContent` | `Color` | **required** | The icon on the closed FAB. |
| `closeContainer` | `Color` | **required** | What the FAB's color turns into as it becomes the close button. |
| `closeContent` | `Color` | **required** | The icon on the close button. |
| `itemContainer` | `Color` | **required** | Tints the items. |
| `itemContent` | `Color` | **required** | The icons and labels of the items. |

## Popover

### `GlassPopover`

A glass button that grows a panel, with anything you like in it.

The panel comes out of the button, stretches, pinches off and settles beside it. With
`coversButton` the button itself turns into the panel. What is in it grows along with
the glass and comes into focus as that lands. A tap outside, the back button or Escape
asks to close it.

It takes up the space of the button alone. The panel is drawn over the rest of the
screen, on the `Overlay` that every `WidgetsApp` and `MaterialApp` has. It stays on
the screen, and scrolls if it is too tall for it.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `expanded` | `bool` | **required** | Whether the panel is open. |
| `onExpandedChanged` | `ValueChanged<bool>` | **required** | Called with what the user asks for by tapping the button, or outside the panel. |
| `label` | `String` | **required** | What a screen reader says for the button and the panel. With `showLabel` it is also on the button. |
| `icon` | `Widget?` | *optional* | The icon on the button. It takes its color and size from the button. |
| `showLabel` | `bool` | `false` | Whether `label` is on the button. If not, the button is round. |
| `iconAtEnd` | `bool` | `false` | Whether `icon` goes after the label, such as a `GlassChevronIcon` on a button that shows the current choice. |
| `colors` | `GlassPopoverColors` | **required** | The colors of the button and the panel. |
| `child` | `Widget` | **required** | What is in the panel. |
| `size` | `GlassButtonSize` | `GlassButtonSize.medium` | The size of the button. |
| `side` | `GlassPopoverSide` | `GlassPopoverSide.below` | The side the panel opens on. It takes the other one if it doesn't fit and there is more room there. |
| `align` | `GlassPopoverAlign` | `GlassPopoverAlign.center` | How the panel lines up with the button. It moves over to stay on the screen. |
| `coversButton` | `bool` | `false` | Whether the button turns into the panel, which then lies where the button was. |
| `attached` | `bool` | `false` | Whether a neck of glass keeps the open panel on its button. If not, the two pinch off. With `coversButton` it does nothing. |
| `gap` | `double` | `GlassPopoverDefaults.gap` | The space between the button and the panel. |
| `maxWidth` | `double` | `GlassPopoverDefaults.maxWidth` | The most the panel is wide. It is as wide as `child`, up to this. |
| `corner` | `double` | `GlassPopoverDefaults.corner` | The corner radius of the panel. |
| `padding` | `EdgeInsetsGeometry` | `GlassPopoverDefaults.padding` | The space around `child`. |
| `closeLabel` | `String` | `'Close'` | What a screen reader calls the area outside the panel, which closes it. |
| `tintAlpha` | `double` | `0.75` | The strength of the tints, from 0 (clear) to 1 (solid). |
| `panelBlurRadius` | `double` | `GlassPopoverDefaults.panelBlurRadius` | How much the backdrop is blurred behind the open panel. More makes text on it easier to read. |
| `contentBlur` | `double` | `GlassPopoverDefaults.contentBlur` | How much what is in the panel is blurred when it starts to open. 0 keeps it sharp. |
| `travelMergeRadius` | `double` | `GlassPopoverDefaults.travelMergeRadius` | How far the pieces reach to melt into each other halfway through a move. |
| `expansionStiffness` | `double` | `GlassPopoverDefaults.expansionStiffness` | How stiff the spring that opens and closes it is. Higher is faster. |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass. Suits `size` if not given. |

### `GlassPopoverColors`

The colors of a `GlassPopover` and a `GlassMenu`.

Container colors tint the glass, content colors go on top.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `button` | `Color` | **required** | Tints the button. |
| `buttonContent` | `Color` | **required** | The icon and the label of the button. |
| `panel` | `Color` | **required** | Tints the panel. |
| `panelContent` | `Color` | **required** | The text and icons in the panel, unless they set their own. |

## Menu

### `GlassMenu`

A glass button that opens into a menu of actions.

It is a `GlassPopover` with rows in it, and opens the same way. A press can slide
from one row to the next, and lifting runs the one under the finger. A menu that is
too tall for the screen scrolls instead. Picking a row asks to close the menu.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `expanded` | `bool` | **required** | Whether the menu is open. |
| `onExpandedChanged` | `ValueChanged<bool>` | **required** | Called with what the user asks for by tapping the button, a row, or outside the menu. |
| `items` | `List<GlassMenuItem>` | **required** | The rows, from the top down. |
| `label` | `String` | **required** | What a screen reader says for the button and the menu. With `showLabel` it is also on the button. |
| `icon` | `Widget?` | *optional* | The icon on the button. It takes its color and size from the button. |
| `showLabel` | `bool` | `false` | Whether `label` is on the button. If not, the button is round. |
| `iconAtEnd` | `bool` | `false` | Whether `icon` goes after the label, such as a `GlassChevronIcon` on a button that shows the current choice. |
| `colors` | `GlassPopoverColors` | **required** | The colors of the button and the menu. |
| `size` | `GlassButtonSize` | `GlassButtonSize.medium` | The size of the button. |
| `side` | `GlassPopoverSide` | `GlassPopoverSide.below` | The side the menu opens on. It takes the other one if it doesn't fit and there is more room there. |
| `align` | `GlassPopoverAlign` | `GlassPopoverAlign.start` | How the menu lines up with the button. It moves over to stay on the screen. |
| `coversButton` | `bool` | `false` | Whether the button turns into the menu, which then lies where the button was. |
| `attached` | `bool` | `false` | Whether a neck of glass keeps the open menu on its button. If not, the two pinch off. With `coversButton` it does nothing. |
| `gap` | `double` | `GlassPopoverDefaults.gap` | The space between the button and the menu. |
| `closeLabel` | `String` | `'Close menu'` | What a screen reader calls the area outside the menu, which closes it. |
| `tintAlpha` | `double` | `0.75` | The strength of the tints, from 0 (clear) to 1 (solid). |
| `panelBlurRadius` | `double` | `GlassPopoverDefaults.panelBlurRadius` | How much the backdrop is blurred behind the open menu. More makes the labels easier to read. |
| `contentBlur` | `double` | `GlassPopoverDefaults.contentBlur` | How much the rows are blurred when the menu starts to open. 0 keeps them sharp. |
| `travelMergeRadius` | `double` | `GlassPopoverDefaults.travelMergeRadius` | How far the pieces reach to melt into each other halfway through a move. |
| `expansionStiffness` | `double` | `GlassPopoverDefaults.expansionStiffness` | How stiff the spring that opens and closes it is. Higher is faster. |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass. Suits `size` if not given. |

### `GlassMenuItem`

One row in a `GlassMenu`.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `label` | `String` | **required** | The text on the row, which a screen reader also says. |
| `onPressed` | `VoidCallback?` | **required** | Called after the menu is asked to close. The row is dim and can't be picked if null. |
| `icon` | `Widget?` | *optional* | Goes before the label. |
| `selected` | `bool` | `false` | Whether the row is marked as the current choice. |

## Dialog

### `showGlassDialog`

Shows a dialog on one pane of glass, over a screen that blurs and dims.

The glass comes up in the middle of the screen: it bends what is behind it more and more,
takes on its color and grows to its size with a small bounce. Without an `icon`, the text
lines up at the start. A tap outside, the back button or Escape closes it.

It returns the `value` of the action that closed it, or what was given to
`Navigator.pop`. Null if it was dismissed.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `context` | `BuildContext` | **required** | A context below the `GlassScope` whose look it takes over. |
| `colors` | `GlassDialogColors` | **required** | The colors of the panel and the actions. |
| `title` | `String?` | *optional* | What it asks. |
| `message` | `String?` | *optional* | More about it. Long ones scroll. |
| `icon` | `Widget?` | *optional* | Goes above the title. |
| `content` | `Widget?` | *optional* | Anything else, below the text. Glass components in it are painted. |
| `actions` | `List<GlassDialogAction<T>>` | `const []` | The buttons, with the main one last. Two share a row if their labels fit. |
| `dismissible` | `bool` | `true` | Whether a tap outside, the back button and Escape close it. |
| `closeLabel` | `String` | `'Close'` | What a screen reader calls the area outside it. |
| `maxWidth` | `double` | `GlassDialogDefaults.maxWidth` | The most it is wide. |
| `corner` | `double` | `GlassDialogDefaults.corner` | Its corner radius. |
| `tintAlpha` | `double` | `0.75` | The strength of the tint, from 0 (clear) to 1 (solid). |
| `panelBlurRadius` | `double` | `GlassDialogDefaults.panelBlurRadius` | How much is blurred behind the glass. |
| `barrierColor` | `Color` | `GlassDialogDefaults.barrierColor` | Lies over the screen behind it. |
| `barrierBlur` | `double` | `GlassDialogDefaults.barrierBlur` | How much the screen behind it is blurred. 0 is cheaper. |
| `expansionStiffness` | `double` | `GlassDialogDefaults.expansionStiffness` | How stiff the spring that opens and closes it is. Higher is faster. |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass. |
| `useRootNavigator` | `bool` | `true` | Whether it goes on the outermost `Navigator`. |

### `GlassDialogAction`

A button at the bottom of a dialog. It closes the dialog.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `label` | `String` | **required** | What it says on the button. |
| `value` | `T?` | *optional* | What `showGlassDialog` returns. |
| `onPressed` | `VoidCallback?` | *optional* | Called for a tap, before the dialog closes. |
| `kind` | `GlassDialogActionKind` | `GlassDialogActionKind.plain` | `plain`, `main` or `destructive`, which sets its color. |

### `GlassDialogColors`

The colors of a dialog. Its panel tints the glass, the rest is painted on it.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `panel` | `Color` | **required** | Tints the glass. |
| `panelContent` | `Color` | **required** | The icon, the title, the text, and the labels of plain actions. |
| `action` | `Color` | **required** | The main action. |
| `actionContent` | `Color` | **required** | The label of the main action. |
| `destructive` | `Color` | `Color(0xFFBA1A1A)` | An action that can't be undone. |
| `destructiveContent` | `Color` | `Color(0xFFFFFFFF)` | The label of an action that can't be undone. |

## Bottom sheet

### `showGlassBottomSheet`

Shows a sheet of glass that slides up from the bottom of the screen, and that a finger can
drag and throw.

It is as high as its content. With `stops`, such as `[0.45, 0.9]`, it rests at those
shares of the screen's height instead, starts at the first, and gives its content that
much room, for a list to scroll in. A drag on anything that doesn't scroll moves the
sheet, and one below the lowest stop closes it. Screen readers change its height with the
handle.

It returns what was given to `Navigator.pop`, or null if it was dismissed.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `context` | `BuildContext` | **required** | A context below the `GlassScope` whose look it takes over. |
| `builder` | `WidgetBuilder` | **required** | Makes the content. Glass components in it are painted. |
| `panelColor` | `Color` | **required** | Tints the glass. |
| `contentColor` | `Color` | **required** | The text and icons, unless they set their own. |
| `label` | `String` | **required** | What a screen reader calls it. |
| `stops` | `List<double>` | `const []` | Where it rests, as shares of the height. |
| `dismissible` | `bool` | `true` | Whether it can be closed by dragging, a tap outside, the back button and Escape. |
| `showHandle` | `bool` | `true` | Whether it has a handle at the top. |
| `closeLabel` | `String` | `'Close'` | What a screen reader calls the area outside it. |
| `maxWidth` | `double` | `GlassBottomSheetDefaults.maxWidth` | The most it is wide. |
| `corner` | `double` | `GlassBottomSheetDefaults.corner` | Its corner radius. |
| `tintAlpha` | `double` | `0.75` | The strength of the tint, from 0 (clear) to 1 (solid). |
| `panelBlurRadius` | `double` | `GlassBottomSheetDefaults.panelBlurRadius` | How much is blurred behind the glass. |
| `barrierColor` | `Color` | `GlassBottomSheetDefaults.barrierColor` | Lies over the screen behind it. |
| `barrierBlur` | `double` | `0` | How much the screen behind it is blurred. |
| `expansionStiffness` | `double` | `GlassBottomSheetDefaults.expansionStiffness` | How stiff the spring that opens and closes it is. Higher is faster. |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass. |
| `useRootNavigator` | `bool` | `true` | Whether it goes on the outermost `Navigator`. |

## Toast

### `showGlassToast`

Shows a short message at an edge of the screen.

It drops in as a bead of glass, with the `icon` in it, and then widens to show the message.
It goes away the same way.

It goes away by itself after `duration`, or when it is swiped back. A mouse over it or a
finger on it makes it wait. One with an `actionLabel` stays until it is closed for people
who use a screen reader. A new toast takes the place of the one that is there. It takes no
touches outside its glass.

It returns a `GlassToast`, with a `close()` and a `closed` that is done once it is gone. A
toast stays when its screen goes, so that it can be shown on the way out of one. If it
should not, call `remove()`, which takes it away at once.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `context` | `BuildContext` | **required** | A context below the `GlassScope` whose look it takes over. |
| `message` | `String` | **required** | What it says. Screen readers read it out. |
| `panelColor` | `Color` | **required** | Tints the glass. |
| `contentColor` | `Color` | **required** | The text and the icon. |
| `icon` | `Widget?` | *optional* | Goes before the message. |
| `actionLabel` | `String?` | *optional* | Adds a button, such as Undo. |
| `onAction` | `VoidCallback?` | *optional* | Called for a tap on the button, before it closes. |
| `actionColor` | `Color?` | *optional* | The label of the button, if not `contentColor`. |
| `side` | `GlassToastSide` | `GlassToastSide.top` | The edge it comes from. |
| `margin` | `double` | `GlassToastDefaults.margin` | The space to that edge, for one above a bar. |
| `duration` | `Duration` | `GlassToastDefaults.duration` | How long it stays. |
| `tintAlpha` | `double` | `0.75` | The strength of the tint, from 0 (clear) to 1 (solid). |
| `panelBlurRadius` | `double` | `GlassToastDefaults.panelBlurRadius` | How much is blurred behind the glass. |
| `expansionStiffness` | `double` | `GlassToastDefaults.expansionStiffness` | How stiff the spring that brings it in is. Higher is faster. |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass. |

## Tool panel

### `GlassToolPanel`

A bar with a panel of tools that slides up from behind it, as in an app for editing photos.

Tapping an item of the `bar` opens the panel for it. Another item slides its tools in from
its side, and the panel takes on their size. Nothing around it is dimmed or blocked, so the
picture behind it can be worked on. It fills its parent, with the bar at the bottom.

The panel is one pane of glass, about as wide as the bar. Glass components on it, such as
`GlassSlider`, are painted, as in a [`GlassFlat`](#flat-glass): ten of them read the screen
no more often than one.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `selected` | `int?` | **required** | The item whose tools are shown. Null closes the panel. |
| `builder` | `Widget Function(BuildContext, int)` | **required** | Makes the tools for an item. |
| `bar` | `Widget` | **required** | What the panel slides up from behind, such as a `GlassNavigationBar`. |
| `panelColor` | `Color` | **required** | Tints the panel. |
| `contentColor` | `Color` | **required** | The text and icons on the panel, unless they set their own. |
| `label` | `String` | **required** | What a screen reader calls the panel. |
| `padding` | `EdgeInsetsGeometry` | `GlassPopoverDefaults.padding` | The space around the tools. |
| `maxHeight` | `double` | `320` | The most the panel is high. Tools that need more scroll. |
| `gap` | `double` | `GlassToolPanelDefaults.gap` | The space between the bar and the panel. |
| `maxWidth` | `double` | `GlassToolPanelDefaults.maxWidth` | The most the panel is wide. |
| `corner` | `double` | `GlassToolPanelDefaults.corner` | The corner radius of the panel. |
| `tintAlpha` | `double` | `0.75` | The strength of the tint, from 0 (clear) to 1 (solid). |
| `panelBlurRadius` | `double` | `GlassToolPanelDefaults.panelBlurRadius` | How much is blurred behind the panel. |
| `expansionStiffness` | `double` | `GlassToolPanelDefaults.expansionStiffness` | How stiff the spring that opens and closes it is. Higher is faster. |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass. |

## Radial menu

### `GlassRadialMenuController`

Ties together the parts of a radial menu.

The parts sit in both halves of a `GlassScope`, because the glass has to
bend the dimmed screen and the lifted copy too:

- `GlassRadialMenuSource` wraps each thing a long press opens the menu on.
- `GlassRadialMenuLift` goes on top of the scope's backdrop.
- `GlassRadialMenu` goes in the scope's child.

The last two both fill the scope.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `vsync` | `TickerProvider` | **required** | Drives the springs, usually the `State` that owns the controller. |
| `items` | `List<GlassRadialMenuItem>` | **required** | The actions, left to right. No more than `GlassRadialMenuDefaults.maxItems`. |

### `GlassRadialMenuSource`

Opens the menu when its child is held.

The same press then drives the menu: slide to an item and lift to run it,
or lift anywhere else to close. Until then a list below still scrolls.
Screen readers get each item as an action, which the original lacks.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `controller` | `GlassRadialMenuController` | **required** | The menu this is a part of. |
| `liftKey` | `Object` | **required** | Tells `GlassRadialMenuLift` which source to draw. Unique for each one. |
| `child` | `Widget` | **required** | What can be held. |

### `GlassRadialMenuLift`

Dims the backdrop and draws a copy of the held source above it.

Put it last in the scope's backdrop, filling it.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `controller` | `GlassRadialMenuController` | **required** | The menu this is a part of. |
| `builder` | `Widget Function(BuildContext context, Object liftKey)` | **required** | Builds the copy of the source with this key. |
| `scrim` | `Color` | `GlassRadialMenuDefaults.scrim` | Dims everything behind the copy, at its own strength when fully open. |

### `GlassRadialMenu`

The glass of a radial menu: the lens under the finger and the items.

Put it in the scope's child, filling it. It never takes touches itself.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `controller` | `GlassRadialMenuController` | **required** | The menu this is a part of. |
| `colors` | `GlassRadialMenuColors` | **required** | The colors of the items and the lens. |
| `tintAlpha` | `double` | `0.75` | The strength of the tints, from 0 (clear) to 1 (solid). |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass. The component's own default if not given. |

### `GlassRadialMenuItem`

One action in a radial menu.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `icon` | `Widget` | **required** | The item's icon. |
| `label` | `String` | **required** | What a screen reader says. |
| `onPressed` | `VoidCallback` | **required** | Called when the finger lifts on the item. |

### `GlassRadialMenuColors`

The colors of a `GlassRadialMenu`.

Container colors tint the glass, content colors go on top.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `container` | `Color` | **required** | Tints an item. |
| `content` | `Color` | **required** | The icon of an item. |
| `selectedContainer` | `Color` | **required** | Tints the item under the finger. |
| `selectedContent` | `Color` | **required** | The icon of the item under the finger. |
| `anchor` | `Color` | **required** | Tints the faint lens under the finger. |

## Media controls

### `GlassMediaControls`

Play and pause between replay and forward, all one glass surface.

While paused, the side buttons hide behind play. Playing shoots them out,
and they melt into play while they travel. A pressed button grows and
takes its room from its neighbors, so the total width stays the same.

It needs 272 of width while playing. With less, the last button is cut off, and
debug builds show
Flutter's overflow stripes and an error.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `playing` | `bool` | **required** | Whether something is playing, which brings the side buttons out. |
| `onPlayingChanged` | `ValueChanged<bool>` | **required** | Called with what the user asks for by tapping play or pause. |
| `onReplay` | `VoidCallback` | **required** | Called when the replay button is tapped. |
| `onForward` | `VoidCallback` | **required** | Called when the forward button is tapped. |
| `colors` | `GlassMediaControlsColors` | **required** | The tints of the buttons. The icons bring their own colors. |
| `replayIcon` | `Widget` | **required** | The icon on the replay button. |
| `playIcon` | `Widget` | **required** | The icon on the play button while paused. |
| `pauseIcon` | `Widget` | **required** | The icon on the play button while playing. |
| `forwardIcon` | `Widget` | **required** | The icon on the forward button. |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass. The component's own default if not given. |
| `replayLabel` | `String` | `'Replay'` | What a screen reader says for the replay button. |
| `playLabel` | `String` | `'Play'` | What a screen reader says for the play button while paused. |
| `pauseLabel` | `String` | `'Pause'` | What a screen reader says for the play button while playing. |
| `forwardLabel` | `String` | `'Forward'` | What a screen reader says for the forward button. |

### `GlassMediaControlsColors`

Plain colors, so no version of the Material library is needed here. The
Material adapter will fill them in from a color scheme.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `sideContainer` | `Color` | **required** | Tints the replay and forward buttons. |
| `pausedContainer` | `Color` | **required** | Tints the play button while paused. |
| `playingContainer` | `Color` | **required** | Tints the play button while playing. |

## Petal wheel

### `GlassPetalWheel`

Glass petals in a circle, one of which is chosen.

The petals grow out of the middle and pinch off from one another. A pressed
petal grows and its neighbors make way. The chosen one takes its tint, moves
out and tugs at its neighbors, which swing back. Turn the wheel with a
finger: it goes on by itself and settles in place, and what is on the petals
stays upright.

With a `button` it starts as that button. A tap on it asks to open the wheel,
and the button melts into the petals. A tap anywhere else, the back button or
Escape asks to close it.

It takes up the room of the open wheel at all times. While it is closed,
touches beside the button go to what is behind it.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `petals` | `List<GlassPetal>` | **required** | The choices, clockwise. |
| `selectedIndex` | `int?` | **required** | The place in `petals` of the chosen one, or null for none. |
| `onSelected` | `ValueChanged<int>?` | **required** | Called when a petal is tapped. Null turns the wheel off. |
| `colors` | `GlassPetalWheelColors` | **required** | The colors of the glass and the content. |
| `size` | `double` | `340` | How wide and high the wheel is. It is smaller if there is less room. |
| `slots` | `int?` | *optional* | How many places there are around the wheel. More than there are `petals` leaves an opening. As many as there are petals if not given. |
| `startAngle` | `double` | `0` | Where the first petal is, in radians clockwise from the top. |
| `open` | `bool` | `true` | Whether the petals are out. If not, only the `button` or the `center` is there. |
| `button` | `GlassPetalWheelButton?` | *optional* | The button in the middle while it is closed. None if not given. |
| `onOpenChanged` | `ValueChanged<bool>?` | *optional* | Called with what the user asks for by tapping the `button`, or beside the petals. |
| `closesOnSelected` | `bool` | `false` | Whether choosing a petal also asks to close it, if there is a `button`. |
| `spins` | `bool` | `true` | Whether a finger can turn the wheel. |
| `gap` | `double` | `GlassPetalWheelDefaults.gap` | The angle between two petals, in radians. |
| `shape` | `GlassPetalShape` | `GlassPetalShape.petal` | The outline of the petals. |
| `roundness` | `double` | `GlassPetalWheelDefaults.roundness` | How round the corners of a `GlassPetalShape.petal` are, from 0 to 1. |
| `bulge` | `double` | `GlassPetalWheelDefaults.bulge` | How far the sides of a `GlassPetalShape.petal` bulge, from 0 (straight) to `GlassPetalWheelDefaults.maxBulge`. More counts as that. |
| `hole` | `double` | `0` | The radius of the free room in the middle, as a part of the wheel's, up to `GlassPetalWheelDefaults.maxHole`. The tips of the petals leave some anyway. |
| `pull` | `double` | `GlassPetalWheelDefaults.pull` | How strongly the chosen petal tugs at its neighbors, from 0 (not at all) to 1. |
| `selectedLift` | `double` | `GlassPetalWheelDefaults.selectedLift` | How far the chosen petal moves out, as a part of the wheel's radius. |
| `selectedScale` | `double` | `GlassPetalWheelDefaults.selectedScale` | How large the chosen petal is. 1 is as large as the others. |
| `selectedTintAlpha` | `double` | `GlassPetalWheelDefaults.selectedTintAlpha` | The strength of the chosen petal's tint, from 0 (clear) to 1 (solid). |
| `selectSpring` | `GlassSpring` | `GlassPetalWheelDefaults.selectSpring` | Moves and tints the petal that is chosen. Less damping bounces more. |
| `showLabels` | `bool` | `false` | Whether the names are under the icons. A screen reader says them anyway. |
| `iconSize` | `double` | `28` | The size of the icons, in a wheel 340 wide. It goes along with the wheel. |
| `labelStyle` | `TextStyle` | `GlassPetalWheelDefaults.labelStyle` | The style of the names, without a color, in a wheel 340 wide. |
| `center` | `Widget?` | *optional* | What is in the middle. Nothing if not given. |
| `tintAlpha` | `double` | `0.6` | The strength of the other petals' tint, from 0 (clear) to 1 (solid). |
| `appearance` | `GlassAppearance?` | *optional* | The look of the glass. The component's own default if not given. |

### `GlassPetal`

One choice on a `GlassPetalWheel`.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `icon` | `Widget` | **required** | The icon. It takes its color and size from the wheel. |
| `label` | `String` | **required** | The name under the icon, and for a screen reader. |
| `selectedIcon` | `Widget?` | *optional* | The icon while it is chosen, such as a filled one. `icon` if not given. |

### `GlassPetalWheelButton`

The button that a `GlassPetalWheel` opens from.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `icon` | `Widget` | **required** | The icon. It takes its color and size from the button. |
| `label` | `String` | **required** | What a screen reader says for the button. |
| `shape` | `GlassPetalButtonShape` | `GlassPetalButtonShape.circle` | The outline of the button. |
| `size` | `double` | `GlassPetalWheelDefaults.buttonSize` | How wide and high it is. |
| `iconSize` | `double` | `28` | The size of the icon. |
| `container` | `Color?` | *optional* | Tints the button. The color of the chosen petal if not given. |
| `content` | `Color?` | *optional* | The icon on it. As on the chosen petal if not given. |
| `tintAlpha` | `double?` | *optional* | The strength of the tint, from 0 (clear) to 1 (solid). As on the chosen petal if not given. |

### `GlassPetalWheelColors`

The colors of a `GlassPetalWheel`.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `container` | `Color` | **required** | Tints the petals. |
| `content` | `Color` | **required** | Their icons and names. |
| `selectedContainer` | `Color` | **required** | Tints the chosen petal, on clear glass too. |
| `selectedContent` | `Color` | **required** | Its icon and name. |

## Progressive blur

### `ProgressiveBlur`

Blurs what is in it toward the top and the bottom, so that an app bar and a
bottom bar can lie on it without a panel of their own.

The blur is strongest at the edge and fades to nothing `top` or `bottom` pixels in.
Wrap what scrolls, and stack the bars on top. Plain bars do, and so do glass ones.

It needs no `GlassScope`. To have glass bend what is blurred, make it the `backdrop` of
one. Glass can't be inside it.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `child` | `Widget` | **required** | What is blurred, such as a list that scrolls. |
| `top` | `double` | `0` | How far the blur reaches down from the top, status bar included. 0 is no blur there. |
| `bottom` | `double` | `0` | How far the blur reaches up from the bottom. 0 is no blur there. |
| `sigma` | `double` | `ProgressiveBlur.defaultSigma` | How strong the blur is right at the edge. |
| `hold` | `double` | `0` | How much of the reach stays as blurred as the edge before it fades, from 0 to 1. Raise it for a caption on a photo. |
| `falloff` | `double` | `ProgressiveBlur.defaultFalloff` | How the blur fades. 1 fades evenly. The higher, the softer it starts, and the closer the strong blur stays to the edge. |
| `color` | `Color?` | *optional* | Fades in toward the edges, so that text there can be read. Most often the color of the screen. |
| `colorAlpha` | `double` | `ProgressiveBlur.defaultColorAlpha` | How strong `color` is right at the edge, from 0 to 1. |

## Flat glass

### `GlassFlat`

Paints the glass below it, instead of bending what is behind it.

For controls that lie on a pane of glass. Each piece of real glass reads the screen again,
and glass on glass is hard to make out. Painted ones cost about as much as a rounded
rectangle, and move the same otherwise. They don't melt into each other. Dialogs, sheets,
toasts and tool panels do this for what is in them.

| Parameter | Type | Default | What it does |
| --- | --- | --- | --- |
| `child` | `Widget` | **required** | Holds the glass. |
| `flat` | `bool` | `true` | Whether to paint it. If false, glass in `child` is real again, also in another `GlassFlat`. |

## Large text

Glass with text on it grows when the user asks for larger text, by as much as one
line of the text does. So the space above and below the text stays the same. At
the normal text size or below, nothing changes.

This is how high the glass gets at 1, 1.5, 2 and 3 times the normal text size:

| Component | 1× | 1.5× | 2× | 3× |
| --- | --- | --- | --- | --- |
| Buttons, `GlassButtonSize.extraSmall` | 32 | 42 | 52 | 72 |
| Buttons, `GlassButtonSize.small` | 40 | 50 | 60 | 80 |
| Buttons, `GlassButtonSize.medium` | 56 | 68 | 80 | 104 |
| Buttons, `GlassButtonSize.large` | 96 | 112 | 128 | 160 |
| Buttons, `GlassButtonSize.extraLarge` | 136 | 156 | 176 | 216 |
| `GlassSearchBar`, items of `GlassFabMenu` | 56 | 68 | 80 | 104 |

"Buttons" are `GlassButton`, `GlassButtonGroup`, `GlassSegmentedButton` and
`GlassSplitButton`, and `GlassPopover` and `GlassMenu` with a label on their button.
Icons keep their size, and so do the components with just
icons.

The table is for text that grows evenly. Android 14 and newer enlarge big text less
than small text, so the glass gets less high there.

A parent with a fixed height, such as an `AppBar`, stops the glass from growing. The
text stays in the middle, and gets cut off once a line no longer fits. Give the
parent the height that `heightFor` returns instead. An open `GlassSearchBar` gets
wider than its `maxWidth` if large text needs it, but not wider than its parent.

Text also gets wider, so try your screens with large text. To know the size
beforehand, ask for `GlassButtonSize.medium.heightFor(textScaler)`,
`GlassSearchBarDefaults.heightFor(textScaler)` or
`GlassSearchBarDefaults.minWidthFor(textScaler)` with
`MediaQuery.textScalerOf(context)`.

To limit the growth, wrap a component in Flutter's
`MediaQuery.withClampedTextScaling`:

```dart
MediaQuery.withClampedTextScaling(
  maxScaleFactor: 2,
  child: toolbarWithButtons,
)
```
