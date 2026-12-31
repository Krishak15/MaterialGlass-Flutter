// The code samples on the website. tool/build_site.dart takes what is between
// "// <page>" and "// end", and puts what it uses from "// state" before it. So
// the samples are analyzed and run like any other code.
import 'package:material_liquid_glass/material_liquid_glass.dart';
import 'package:material_ui/material_ui.dart';

enum Period { day, week, month }

class SiteSnippets extends StatefulWidget {
  const SiteSnippets(this.page, {super.key});

  final String page;

  @override
  State<SiteSnippets> createState() => SiteSnippetsState();
}

class SiteSnippetsState extends State<SiteSnippets>
    with TickerProviderStateMixin {
  // state
  bool _on = false;
  bool _open = false;
  int _tab = 0;
  double _volume = 0.5;
  Period _period = Period.day;
  final Set<int> _styles = {0};
  final List<String> _photos = ['Dunes', 'Coast'];

  void _run() {}
  void _search(String text) {}
  Widget _photo(Object name) =>
      SizedBox.square(dimension: 160, child: Text('$name'));
  // end

  late final Map<String, Widget Function(ColorScheme scheme)> pages = {
    'button': _button,
    'icon-button': _iconButton,
    'button-group': _buttonGroup,
    'split-button': _splitButton,
    'segmented-button': _segmentedButton,
    'switch': _switch,
    'slider': _slider,
    'search-bar': _searchBar,
    'media-controls': _mediaControls,
    'floating-toolbar': _floatingToolbar,
    'fab-menu': _fabMenu,
    'popover': _popover,
    'menu': _menu,
    'dialog': _dialog,
    'bottom-sheet': _bottomSheet,
    'toast': _toast,
    'tool-panel': _toolPanel,
    'magnet': _magnet,
    'morph': _morph,
    'navigation-bar': _navigationBar,
    'petal-wheel': _petalWheel,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (widget.page == 'radial-menu') return _radialMenu(scheme);
    if (widget.page == 'progressive-blur') return _progressiveBlur(scheme);
    return GlassScope(
      backdrop: const ColoredBox(color: Color(0xFFFFFFFF)),
      child: Center(child: pages[widget.page]!(scheme)),
    );
  }

  Widget _button(ColorScheme scheme) {
    // button
    return GlassButton(
      onPressed: _run,
      icon: const Icon(Icons.send),
      containerColor: scheme.primaryContainer,
      contentColor: scheme.onPrimaryContainer,
      child: const Text('Send'),
    );
    // end
  }

  Widget _iconButton(ColorScheme scheme) {
    // icon-button
    return GlassIconButton(
      onPressed: _run,
      icon: const Icon(Icons.favorite),
      label: 'Favorite',
      containerColor: scheme.primaryContainer,
      contentColor: scheme.onPrimaryContainer,
    );
    // end
  }

  Widget _buttonGroup(ColorScheme scheme) {
    // button-group
    return GlassButtonGroup(
      checked: [for (var i = 0; i < 3; i++) _styles.contains(i)],
      onCheckedChanged: (index, checked) =>
          setState(() => checked ? _styles.add(index) : _styles.remove(index)),
      itemBuilder: (context, index) =>
          Text(const ['Bold', 'Italic', 'Underline'][index]),
      colors: GlassButtonGroupColors(
        container: scheme.primaryContainer,
        content: scheme.onPrimaryContainer,
        checkedContainer: scheme.primary,
        checkedContent: scheme.onPrimary,
      ),
    );
    // end
  }

  Widget _splitButton(ColorScheme scheme) {
    // split-button
    return GlassSplitButton(
      onLeadingPressed: _run,
      checked: _open,
      onCheckedChanged: (value) => setState(() => _open = value),
      leading: const [Icon(Icons.send), Text('Send')],
      colors: GlassSplitButtonColors(
        leadingContainer: scheme.primaryContainer,
        leadingContent: scheme.onPrimaryContainer,
        trailingContainer: scheme.primaryContainer,
        trailingContent: scheme.onPrimaryContainer,
        checkedContainer: scheme.primary,
        checkedContent: scheme.onPrimary,
      ),
    );
    // end
  }

  Widget _segmentedButton(ColorScheme scheme) {
    // segmented-button
    return GlassSegmentedButton<Period>(
      segments: const [
        GlassSegment(value: Period.day, child: Text('Day')),
        GlassSegment(value: Period.week, child: Text('Week')),
        GlassSegment(value: Period.month, child: Text('Month')),
      ],
      selected: _period,
      onSelected: (value) => setState(() => _period = value),
      colors: GlassSegmentedButtonColors(
        container: scheme.primaryContainer,
        content: scheme.onPrimaryContainer,
        selectedContainer: scheme.primary,
        selectedContent: scheme.onPrimary,
      ),
    );
    // end
  }

  Widget _switch(ColorScheme scheme) {
    // switch
    return GlassSwitch(
      value: _on,
      onChanged: (value) => setState(() => _on = value),
      label: 'Wi-Fi',
      colors: GlassSwitchColors(
        track: scheme.primaryContainer,
        thumb: scheme.onPrimaryContainer,
        checkedTrack: scheme.primary,
        checkedThumb: scheme.onPrimary,
      ),
    );
    // end
  }

  Widget _slider(ColorScheme scheme) {
    // slider
    return GlassSlider(
      value: _volume,
      onChanged: (value) => setState(() => _volume = value),
      label: 'Volume',
      colors: GlassSliderColors(
        active: scheme.primary,
        inactive: scheme.primaryContainer,
        handle: scheme.primary,
      ),
    );
    // end
  }

  Widget _searchBar(ColorScheme scheme) {
    // search-bar
    return GlassSearchBar(
      expanded: _open,
      onExpandedChanged: (value) => setState(() => _open = value),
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
    );
    // end
  }

  Widget _mediaControls(ColorScheme scheme) {
    // media-controls
    return GlassMediaControls(
      playing: _on,
      onPlayingChanged: (value) => setState(() => _on = value),
      onReplay: _run,
      onForward: _run,
      // These bring their own colors and sizes.
      replayIcon: Icon(
        Icons.replay_10,
        size: 32,
        color: scheme.onPrimaryContainer,
      ),
      playIcon: Icon(
        Icons.play_arrow,
        size: 40,
        color: scheme.onPrimaryContainer,
      ),
      pauseIcon: Icon(Icons.pause, size: 40, color: scheme.onPrimary),
      forwardIcon: Icon(
        Icons.forward_10,
        size: 32,
        color: scheme.onPrimaryContainer,
      ),
      colors: GlassMediaControlsColors(
        sideContainer: scheme.primaryContainer,
        pausedContainer: scheme.primaryContainer,
        playingContainer: scheme.primary,
      ),
    );
    // end
  }

  Widget _floatingToolbar(ColorScheme scheme) {
    // floating-toolbar
    return GlassFloatingToolbar(
      items: const [
        GlassToolbarItem(icon: Icon(Icons.home), label: 'Home'),
        GlassToolbarItem(icon: Icon(Icons.search), label: 'Search'),
        GlassToolbarItem(icon: Icon(Icons.person), label: 'Profile'),
      ],
      selectedIndex: _tab,
      onSelected: (index) => setState(() => _tab = index),
      showFab: _tab == 0,
      onFabPressed: _run,
      colors: GlassToolbarColors(
        container: scheme.primaryContainer,
        content: scheme.onPrimaryContainer,
        selectedContainer: scheme.primary,
        selectedContent: scheme.onPrimary,
        fabContainer: scheme.primary,
        fabContent: scheme.onPrimary,
      ),
    );
    // end
  }

  Widget _fabMenu(ColorScheme scheme) {
    // fab-menu
    return GlassFabMenu(
      expanded: _open,
      onExpandedChanged: (value) => setState(() => _open = value),
      items: [
        GlassFabMenuItem(
          icon: const Icon(Icons.edit),
          label: 'Write',
          onPressed: _run,
        ),
        GlassFabMenuItem(
          icon: const Icon(Icons.mic),
          label: 'Record',
          onPressed: _run,
        ),
      ],
      colors: GlassFabMenuColors(
        fabContainer: scheme.primaryContainer,
        fabContent: scheme.onPrimaryContainer,
        closeContainer: scheme.primary,
        closeContent: scheme.onPrimary,
        itemContainer: scheme.primaryContainer,
        itemContent: scheme.onPrimaryContainer,
      ),
    );
    // end
  }

  Widget _popover(ColorScheme scheme) {
    // popover
    return GlassPopover(
      expanded: _open,
      onExpandedChanged: (value) => setState(() => _open = value),
      label: 'Settings',
      icon: const Icon(Icons.tune),
      colors: GlassPopoverColors(
        button: scheme.primaryContainer,
        buttonContent: scheme.onPrimaryContainer,
        panel: scheme.primaryContainer,
        panelContent: scheme.onPrimaryContainer,
      ),
      // Anything can go in here.
      child: Row(
        children: [
          const Expanded(child: Text('Notifications')),
          Switch(value: _on, onChanged: (value) => setState(() => _on = value)),
        ],
      ),
    );
    // end
  }

  Widget _dialog(ColorScheme scheme) {
    // dialog
    return Builder(
      builder: (button) => GlassButton(
        onPressed: () async {
          final delete = await showGlassDialog<bool>(
            context: button,
            // It comes out of the button. Leave it out for the middle.
            from: button,
            title: 'Delete photo?',
            message: 'You can’t undo this.',
            actions: const [
              GlassDialogAction(label: 'Cancel', value: false),
              GlassDialogAction(
                label: 'Delete',
                value: true,
                kind: GlassDialogActionKind.destructive,
              ),
            ],
            colors: GlassDialogColors(
              panel: scheme.primaryContainer,
              panelContent: scheme.onPrimaryContainer,
              action: scheme.primary,
              actionContent: scheme.onPrimary,
            ),
          );
          if (delete ?? false) _run();
        },
        containerColor: scheme.primaryContainer,
        contentColor: scheme.onPrimaryContainer,
        child: const Text('Delete'),
      ),
    );
    // end
  }

  Widget _bottomSheet(ColorScheme scheme) {
    // bottom-sheet
    return Builder(
      builder: (button) => GlassButton(
        onPressed: () => showGlassBottomSheet<void>(
          context: button,
          from: button,
          label: 'Photos',
          // Leave them out for a sheet as high as its content.
          stops: const [0.5, 0.94],
          panelColor: scheme.primaryContainer,
          contentColor: scheme.onPrimaryContainer,
          builder: (context) => ListView(
            padding: const EdgeInsets.all(24),
            children: [for (final photo in _photos) Text(photo)],
          ),
        ),
        containerColor: scheme.primaryContainer,
        contentColor: scheme.onPrimaryContainer,
        child: const Text('Photos'),
      ),
    );
    // end
  }

  Widget _toast(ColorScheme scheme) {
    // toast
    return Builder(
      builder: (context) => GlassButton(
        onPressed: () => showGlassToast(
          context: context,
          message: 'Photo deleted',
          icon: const Icon(Icons.delete),
          actionLabel: 'Undo',
          onAction: _run,
          panelColor: scheme.primaryContainer,
          contentColor: scheme.onPrimaryContainer,
        ),
        containerColor: scheme.primaryContainer,
        contentColor: scheme.onPrimaryContainer,
        child: const Text('Delete'),
      ),
    );
    // end
  }

  Widget _toolPanel(ColorScheme scheme) {
    // tool-panel
    return GlassToolPanel(
      selected: _open ? _tab : null,
      itemCount: 2,
      label: 'Tools',
      panelColor: scheme.primaryContainer,
      contentColor: scheme.onPrimaryContainer,
      // Any widget. Glass components are painted on the panel.
      builder: (context, item) => item == 0
          ? GlassSlider(
              value: _volume,
              onChanged: (value) => setState(() => _volume = value),
              label: 'Brightness',
              colors: GlassSliderColors(
                active: scheme.primary,
                inactive: scheme.surfaceContainerHighest,
                handle: scheme.primary,
              ),
            )
          : const Text('Pick a filter'),
      bar: GlassNavigationBar(
        items: const [
          GlassNavigationItem(icon: Icon(Icons.light_mode), label: 'Light'),
          GlassNavigationItem(icon: Icon(Icons.filter), label: 'Filters'),
        ],
        selectedIndex: _tab,
        // A second tap closes the panel.
        onSelected: (index) => setState(() {
          _open = index != _tab || !_open;
          _tab = index;
        }),
        colors: GlassNavigationBarColors(
          container: scheme.primaryContainer,
          content: scheme.onPrimaryContainer,
          indicator: scheme.primary,
          selectedContent: scheme.onPrimary,
        ),
      ),
    );
    // end
  }

  Widget _magnet(ColorScheme scheme) {
    // magnet
    return GlassMagnet(
      children: [
        for (final (icon, label) in const [
          (Icons.favorite, 'Like'),
          (Icons.share, 'Share'),
          (Icons.bookmark, 'Save'),
        ])
          GlassIconButton(
            onPressed: _run,
            icon: Icon(icon),
            label: label,
            containerColor: scheme.primaryContainer,
            contentColor: scheme.onPrimaryContainer,
          ),
      ],
    );
    // end
  }

  Widget _menu(ColorScheme scheme) {
    // menu
    return GlassMenu(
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
          onPressed: _run,
        ),
        GlassMenuItem(
          icon: const Icon(Icons.share),
          label: 'Share',
          onPressed: _run,
        ),
      ],
    );
    // end
  }

  Widget _morph(ColorScheme scheme) {
    // morph
    return GlassMorph(
      expanded: _open,
      onExpandedChanged: (value) => setState(() => _open = value),
      label: 'Create',
      items: [
        GlassMorphItem(
          icon: const Icon(Icons.edit),
          label: 'Write',
          onPressed: _run,
        ),
        GlassMorphItem(
          icon: const Icon(Icons.image),
          label: 'Add a picture',
          onPressed: _run,
        ),
      ],
      colors: GlassMorphColors(
        container: scheme.primaryContainer,
        content: scheme.onPrimaryContainer,
        openContainer: scheme.primary,
        openContent: scheme.onPrimary,
      ),
    );
    // end
  }

  Widget _progressiveBlur(ColorScheme scheme) {
    // progressive-blur
    return Stack(
      children: [
        ProgressiveBlur(
          top: MediaQuery.paddingOf(context).top + 110,
          bottom: MediaQuery.paddingOf(context).bottom + 130,
          color: scheme.surface,
          child: ListView(
            children: [for (final photo in _photos) _photo(photo)],
          ),
        ),
        const SafeArea(
          minimum: EdgeInsets.all(20),
          child: Text('Gallery', style: TextStyle(fontSize: 34)),
        ),
      ],
    );
    // end
  }

  Widget _navigationBar(ColorScheme scheme) {
    // navigation-bar
    return GlassNavigationBar(
      items: const [
        GlassNavigationItem(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home),
          label: 'Home',
        ),
        GlassNavigationItem(
          icon: Icon(Icons.favorite_border),
          selectedIcon: Icon(Icons.favorite),
          label: 'Saved',
        ),
        GlassNavigationItem(
          icon: Icon(Icons.person_outline),
          selectedIcon: Icon(Icons.person),
          label: 'You',
        ),
      ],
      selectedIndex: _tab,
      onSelected: (index) => setState(() => _tab = index),
      action: GlassNavigationAction(
        icon: const Icon(Icons.search),
        label: 'Search',
        onPressed: _run,
      ),
      colors: GlassNavigationBarColors(
        container: scheme.primaryContainer,
        content: scheme.onPrimaryContainer,
        indicator: scheme.primary,
        selectedContent: scheme.onPrimary,
      ),
    );
    // end
  }

  Widget _petalWheel(ColorScheme scheme) {
    // petal-wheel
    return GlassPetalWheel(
      petals: const [
        GlassPetal(
          icon: Icon(Icons.bedtime_outlined),
          selectedIcon: Icon(Icons.bedtime),
          label: 'Sleep',
        ),
        GlassPetal(
          icon: Icon(Icons.favorite_outline),
          selectedIcon: Icon(Icons.favorite),
          label: 'Health',
        ),
        GlassPetal(
          icon: Icon(Icons.chat_bubble_outline),
          selectedIcon: Icon(Icons.chat_bubble),
          label: 'Talk',
        ),
        GlassPetal(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home),
          label: 'Home',
        ),
        GlassPetal(
          icon: Icon(Icons.people_outline),
          selectedIcon: Icon(Icons.people),
          label: 'People',
        ),
      ],
      selectedIndex: _tab,
      onSelected: (index) => setState(() => _tab = index),
      colors: GlassPetalWheelColors(
        container: scheme.primaryContainer,
        content: scheme.onPrimaryContainer,
        selectedContainer: scheme.primary,
        selectedContent: scheme.onPrimary,
      ),
    );
    // end
  }

  // radial-menu
  // The controller belongs to a State with a TickerProviderStateMixin.
  late final GlassRadialMenuController _radial = GlassRadialMenuController(
    vsync: this,
    items: [
      GlassRadialMenuItem(
        icon: const Icon(Icons.bookmark),
        label: 'Save',
        onPressed: _run,
      ),
      GlassRadialMenuItem(
        icon: const Icon(Icons.share),
        label: 'Share',
        onPressed: _run,
      ),
    ],
  );

  @override
  void dispose() {
    _radial.dispose();
    super.dispose();
  }

  Widget _radialMenu(ColorScheme scheme) {
    return GlassScope(
      backdrop: Stack(
        children: [
          ListView(
            children: [
              for (final photo in _photos)
                GlassRadialMenuSource(
                  controller: _radial,
                  liftKey: photo,
                  child: _photo(photo),
                ),
            ],
          ),
          Positioned.fill(
            child: GlassRadialMenuLift(
              controller: _radial,
              builder: (context, photo) => _photo(photo),
            ),
          ),
        ],
      ),
      child: GlassRadialMenu(
        controller: _radial,
        colors: GlassRadialMenuColors(
          container: scheme.primaryContainer,
          content: scheme.onPrimaryContainer,
          selectedContainer: scheme.primary,
          selectedContent: scheme.onPrimary,
          anchor: scheme.primaryContainer,
        ),
      ),
    );
  }

  // end
}
