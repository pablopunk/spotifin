import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../platform/mini_player_window.dart';
import '../common/artwork.dart';

class MiniPlayerArtworkToggle extends ConsumerStatefulWidget {
  const MiniPlayerArtworkToggle({
    required this.itemId,
    required this.size,
    this.fallbackOnTap,
    super.key,
  });

  final String itemId;
  final double size;
  final VoidCallback? fallbackOnTap;

  @override
  ConsumerState<MiniPlayerArtworkToggle> createState() =>
      _MiniPlayerArtworkToggleState();
}

class _MiniPlayerArtworkToggleState
    extends ConsumerState<MiniPlayerArtworkToggle> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final artwork = Artwork(
      itemId: widget.itemId,
      size: widget.size,
      borderRadius: SpotifinRadii.small,
    );
    if (!MiniPlayerWindow.isSupported) {
      return GestureDetector(onTap: widget.fallbackOnTap, child: artwork);
    }
    final mini = ref.watch(miniPlayerProvider);
    return Tooltip(
      message: mini ? 'Exit mini player' : 'Mini player',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: ref.read(miniPlayerProvider.notifier).toggle,
          child: Stack(
            children: [
              artwork,
              Positioned.fill(
                child: AnimatedOpacity(
                  opacity: _hovered ? 1 : 0,
                  duration: const Duration(milliseconds: 120),
                  child: _ToggleOverlay(mini: mini),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToggleOverlay extends StatelessWidget {
  const _ToggleOverlay({required this.mini});

  final bool mini;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.5),
      borderRadius: BorderRadius.circular(SpotifinRadii.small),
    ),
    child: Icon(
      mini ? Icons.open_in_full_rounded : Icons.picture_in_picture_alt_rounded,
      color: Colors.white,
      size: 22,
    ),
  );
}
