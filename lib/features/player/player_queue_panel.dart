import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../services/playback/active_playback.dart';
import '../../storage/database.dart';
import '../common/artwork.dart';
import '../common/track_tile.dart';

class PlayerQueuePanel extends StatelessWidget {
  const PlayerQueuePanel({required this.active, super.key});

  final ActivePlayback active;

  @override
  Widget build(BuildContext context) {
    final state = active.state;
    final queue = state.upcoming;
    final canEdit = state.capabilities.contains(
      PlaybackCapability.queueEditing,
    );
    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 112),
      buildDefaultDragHandles: false,
      itemCount: queue.length,
      onReorderItem: canEdit
          ? (oldIndex, newIndex) => active.reorderUpcoming(oldIndex, newIndex)
          : (_, _) {},
      itemBuilder: (context, index) {
        final track = queue[index];
        return _QueueItem(
          key: ValueKey('$index-${track.id}'),
          track: track,
          index: index,
          selected: index == 0 && state.index != null,
          active: active,
          canRemove: canEdit,
        );
      },
    );
  }
}

class _QueueItem extends StatefulWidget {
  const _QueueItem({
    required this.track,
    required this.index,
    required this.selected,
    required this.active,
    required this.canRemove,
    super.key,
  });

  final Track track;
  final int index;
  final bool selected;
  final ActivePlayback active;
  final bool canRemove;

  @override
  State<_QueueItem> createState() => _QueueItemState();
}

class _QueueItemState extends State<_QueueItem> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.click,
    onEnter: (_) => setState(() => _hovered = true),
    onExit: (_) => setState(() => _hovered = false),
    child: ListTile(
      selected: widget.selected,
      selectedColor: SpotifinColors.accent,
      selectedTileColor: SpotifinColors.interactive,
      hoverColor: SpotifinColors.hover,
      onTap: () => widget.active.playUpcomingIndex(widget.index),
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ReorderableDragStartListener(
            index: widget.index,
            child: const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Icon(Icons.drag_handle_rounded),
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(SpotifinRadii.small),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Artwork(
                  itemId: widget.track.albumId ?? widget.track.id,
                  size: 44,
                  borderRadius: 0,
                ),
                AnimatedOpacity(
                  opacity: _hovered ? 1 : 0,
                  duration: const Duration(milliseconds: 120),
                  child: const ColoredBox(
                    color: Color(0x99000000),
                    child: SizedBox.square(
                      dimension: 44,
                      child: Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      title: Text(
        widget.track.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        widget.track.artist,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TrackMenuButtonWithDownloadStatus(
            track: widget.track,
            contextTracks: widget.active.state.upcoming,
          ),
          IconButton(
            tooltip: 'Remove from queue',
            onPressed: widget.canRemove
                ? () => widget.active.removeUpcomingAt(widget.index)
                : null,
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    ),
  );
}
