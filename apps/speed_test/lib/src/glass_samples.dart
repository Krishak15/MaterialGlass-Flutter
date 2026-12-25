import 'package:flutter/widgets.dart';
import 'package:material_liquid_glass/material_liquid_glass.dart';

import 'ui.dart';

const GlassMediaControlsColors kControlColors = GlassMediaControlsColors(
  sideContainer: Color(0xFFCDEDC5),
  pausedContainer: Color(0xFFCDEDC5),
  playingContainer: Color(0xFF7DBB72),
);

class SampleControls extends StatelessWidget {
  const SampleControls({
    super.key,
    required this.playing,
    required this.onPlayingChanged,
  });

  final bool playing;
  final ValueChanged<bool> onPlayingChanged;

  @override
  Widget build(BuildContext context) {
    return GlassMediaControls(
      playing: playing,
      onPlayingChanged: onPlayingChanged,
      onReplay: () {},
      onForward: () {},
      colors: kControlColors,
      replayIcon: const GlyphIcon(Glyph.replay),
      playIcon: const GlyphIcon(Glyph.play, size: 40),
      pauseIcon: const GlyphIcon(Glyph.pause, size: 40),
      forwardIcon: const GlyphIcon(Glyph.forward),
    );
  }
}
