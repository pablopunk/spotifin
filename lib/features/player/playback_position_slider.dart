import 'package:flutter/material.dart';

import '../../services/playback/active_playback.dart';
import 'scrub_slider.dart';

class PlaybackPositionSlider extends StatelessWidget {
  const PlaybackPositionSlider({
    required this.active,
    this.showTimes = false,
    super.key,
  });

  final ActivePlayback active;
  final bool showTimes;

  @override
  Widget build(BuildContext context) {
    final state = active.state;
    final duration = state.duration ?? Duration.zero;
    final maximum = duration.inMilliseconds.toDouble().clamp(
      1.0,
      double.infinity,
    );
    final canSeek =
        duration > Duration.zero &&
        state.capabilities.contains(PlaybackCapability.seek);
    return ValueListenableBuilder(
      valueListenable: active.position,
      builder: (context, position, _) {
        final slider = MergeSemantics(
          child: Semantics(
            label: 'Playback position',
            child: ScrubSlider(
              value: position.inMilliseconds.toDouble(),
              max: maximum,
              semanticFormatterCallback: (value) =>
                  '${_formatTime(Duration(milliseconds: value.round()))} of '
                  '${_formatTime(duration)}',
              onSeek: canSeek
                  ? (value) =>
                        active.seek(Duration(milliseconds: value.round()))
                  : null,
            ),
          ),
        );
        if (!showTimes) return slider;
        final style = Theme.of(context).textTheme.bodySmall;
        return Column(
          children: [
            slider,
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(_formatTime(position), style: style),
                Text(_formatTime(duration), style: style),
              ],
            ),
          ],
        );
      },
    );
  }
}

String _formatTime(Duration value) =>
    '${value.inMinutes}:${value.inSeconds.remainder(60).toString().padLeft(2, '0')}';
