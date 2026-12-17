import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../services/lyrics/lyric_line.dart';
import '../../services/playback/active_playback.dart';
import '../../storage/database.dart';
import '../common/design_system.dart';

class PlayerLyricsPanel extends ConsumerStatefulWidget {
  const PlayerLyricsPanel({
    required this.track,
    required this.active,
    super.key,
  });

  final Track track;
  final ActivePlayback active;

  @override
  ConsumerState<PlayerLyricsPanel> createState() => _PlayerLyricsPanelState();
}

class _PlayerLyricsPanelState extends ConsumerState<PlayerLyricsPanel> {
  late Future<List<LyricLine>> _lyrics;
  final ScrollController _scrollController = ScrollController();
  List<GlobalKey> _lineKeys = const [];
  var _activeIndex = -1;
  var _followingLyrics = true;

  @override
  void initState() {
    super.initState();
    _lyrics = _load();
  }

  @override
  void didUpdateWidget(covariant PlayerLyricsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track.id != widget.track.id) {
      _lyrics = _load();
      _lineKeys = const [];
      _activeIndex = -1;
      _followingLyrics = true;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<List<LyricLine>> _load() {
    final session = ref.read(appControllerProvider).session;
    if (session == null) return Future.value(const []);
    return ref.read(lyricsProvider).find(session, widget.track);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<LyricLine>>(
    future: _lyrics,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return SpotifinEmptyState(
          icon: Icons.sync_problem_rounded,
          title: 'Could not load lyrics',
          message: snapshot.error.toString(),
        );
      }
      final lines = snapshot.data ?? const [];
      if (lines.isEmpty) {
        return const SpotifinEmptyState(
          icon: Icons.mic_rounded,
          title: 'No lyrics found',
        );
      }
      if (_lineKeys.length != lines.length) {
        _lineKeys = List.generate(lines.length, (_) => GlobalKey());
      }
      return ValueListenableBuilder(
        valueListenable: widget.active.position,
        builder: (context, position, _) {
          final active = _activeLine(lines, position);
          _followActiveLine(active, lines.length);
          return NotificationListener<UserScrollNotification>(
            onNotification: (notification) {
              if (notification.direction != ScrollDirection.idle) {
                _followingLyrics = false;
              }
              return false;
            },
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 112),
              itemCount: lines.length,
              itemBuilder: (context, index) {
                final line = lines[index];
                return InkWell(
                  key: _lineKeys[index],
                  onTap: line.start == null
                      ? null
                      : () {
                          _followingLyrics = true;
                          _activeIndex = -1;
                          widget.active.seek(line.start!);
                        },
                  borderRadius: BorderRadius.circular(SpotifinRadii.small),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      line.text,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: index == active
                            ? SpotifinColors.text
                            : SpotifinColors.textMuted,
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      );
    },
  );

  void _followActiveLine(int index, int lineCount) {
    if (index < 0 || index == _activeIndex) return;
    _activeIndex = index;
    if (!_followingLyrics) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || index != _activeIndex) return;
      final lineContext = _lineKeys[index].currentContext;
      if (lineContext != null) {
        _centerLine(lineContext);
        return;
      }
      if (!_scrollController.hasClients || lineCount < 2) return;
      final approximateOffset =
          _scrollController.position.maxScrollExtent * index / (lineCount - 1);
      _scrollController
          .animateTo(
            approximateOffset,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          )
          .then((_) {
            if (!mounted || index != _activeIndex) return;
            final context = _lineKeys[index].currentContext;
            if (context != null && context.mounted) _centerLine(context);
          });
    });
  }

  void _centerLine(BuildContext lineContext) {
    Scrollable.ensureVisible(
      lineContext,
      alignment: 0.5,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOut,
    );
  }
}

int _activeLine(List<LyricLine> lines, Duration position) {
  var result = -1;
  for (var index = 0; index < lines.length; index++) {
    final start = lines[index].start;
    if (start != null && start <= position) result = index;
  }
  return result;
}
