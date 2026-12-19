import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../app/providers.dart';
import '../../app/features.dart';
import '../../app/theme.dart';
import '../../platform/duo_display.dart';
import '../../services/playback/active_playback.dart';
import '../../services/playback/remote_session_service.dart';
import '../../storage/database.dart';
import '../common/ambient_artwork.dart';
import '../common/design_system.dart';
import '../common/destination_navigator.dart';
import '../common/glass.dart';
import '../coverflow/coverflow_overlay.dart';
import '../coverflow/coverflow_controller.dart';
import '../downloads/downloads_screen.dart';
import '../home/home_screen.dart';
import '../library/library_screen.dart';
import '../player/player_bar.dart';
import '../player/player_bar_controls.dart';
import '../player/player_side_panel.dart';
import '../player/playback_device_menu.dart';
import '../player/remote_devices.dart';
import '../settings/settings_screen.dart';
import 'shell_controller.dart';
import 'sidebar.dart';
import 'dismiss_sheets_on_split.dart';
import 'duo_split_body.dart';
import 'sidebar_playlists.dart';
import 'vertical_bar_content.dart';

class ShellScreen extends ConsumerStatefulWidget {
  const ShellScreen({required this.controller, super.key});

  final ShellController controller;

  @override
  ConsumerState<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends ConsumerState<ShellScreen> {
  static const _defaultPlayerPanelWidth = 420.0;
  static const _minimumPlayerPanelWidth = 320.0;

  late final ActivePlayback _active;
  late final RemoteSessionService _remoteSessions;
  late bool _hasTrack;
  late bool _hasRemoteSessions;
  double _playerPanelWidth = _defaultPlayerPanelWidth;
  OverlayEntry? _coverflowOverlayEntry;
  MobileCoverflowCollection? _lastCoverflowCollection;
  final _navigatorKeys = List.generate(
    _destinations.length,
    (_) => GlobalKey<NavigatorState>(),
  );
  final _visitedDestinations = <int>{0};
  late final List<Widget> _screens = [
    HomeScreen(
      searchFocusNode: widget.controller.searchFocusNode,
      onOpenLibraryTab: _openLibraryTab,
    ),
    const LibraryScreen(),
    const DownloadsScreen(),
    const SettingsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _active = ref.read(activePlaybackProvider)
      ..addListener(_refreshPlaybackLayout);
    _remoteSessions = ref.read(remoteSessionProvider)
      ..addListener(_refreshPlaybackLayout);
    _hasTrack = _active.state.track != null;
    _hasRemoteSessions = _remoteSessions.sessions.isNotEmpty;
  }

  @override
  void dispose() {
    _active.removeListener(_refreshPlaybackLayout);
    _remoteSessions.removeListener(_refreshPlaybackLayout);
    _removeCoverflowOverlay();
    super.dispose();
  }

  void _refreshPlaybackLayout() {
    final hasTrack = _active.state.track != null;
    final hasRemoteSessions = _remoteSessions.sessions.isNotEmpty;
    if (!mounted ||
        (hasTrack == _hasTrack && hasRemoteSessions == _hasRemoteSessions)) {
      return;
    }
    setState(() {
      _hasTrack = hasTrack;
      _hasRemoteSessions = hasRemoteSessions;
    });
  }

  void _openPlaylist(Playlist playlist) =>
      _openSidebarCollection(PlaylistScreen(playlistId: playlist.id));

  void _openSidebarCollection(Widget screen) {
    _visitedDestinations.add(1);
    widget.controller.selectDestination(1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _navigatorKeys[1].currentState?.pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => screen),
        (route) => route.isFirst,
      );
    });
  }

  void _openLibraryTab(int tabIndex) {
    _visitedDestinations.add(1);
    widget.controller.selectDestination(1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _navigatorKeys[1].currentState?.pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => LibraryScreen(initialTabIndex: tabIndex),
        ),
        (_) => false,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(appControllerProvider.select((state) => state.error), (
      _,
      error,
    ) {
      if (error == null) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
      ref.read(appControllerProvider.notifier).clearError();
    });
    if (AppFeatures.downtify) {
      ref.listen(downtifyControllerProvider.select((state) => state.notices), (
        _,
        notices,
      ) {
        if (notices.isEmpty) return;
        final notice = notices.first;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(notice.message)));
        ref.read(downtifyControllerProvider.notifier).dismissNotice(notice.id);
      });
    }
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) => AmbientArtworkScope(
        child: GlassNavigationShell(child: Builder(builder: _buildShell)),
      ),
    );
  }

  Widget _buildShell(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final compactLandscape =
        landscape &&
        SpotifinBreakpoints.isHandset(screen) &&
        !SpotifinBreakpoints.showsRail(screen);
    final dismissed = ref.watch(mobileCoverflowDismissedProvider);
    // Rotation always opens the playback queue. Only an explicit Cover Flow
    // button request carries a view collection; otherwise collection stays
    // null so the overlay falls back to the queue.
    final requested = ref.watch(mobileCoverflowRequestedProvider);
    _scheduleCoverflowOverlay(compactLandscape && !dismissed, requested);
    if (!compactLandscape && (dismissed || requested != null)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(mobileCoverflowDismissedProvider.notifier).reopen();
        ref.read(mobileCoverflowRequestedProvider.notifier).clear();
      });
    }
    return DestinationNavigatorScope(
      navigatorKey: _navigatorKeys[widget.controller.selectedIndex],
      child: _buildScaffold(context),
    );
  }

  void _scheduleCoverflowOverlay(
    bool visible,
    MobileCoverflowCollection? collection,
  ) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!visible) {
        _removeCoverflowOverlay();
        return;
      }
      final entry = _coverflowOverlayEntry;
      if (entry != null) {
        if (identical(_lastCoverflowCollection, collection)) {
          entry.markNeedsBuild();
          return;
        }
        _removeCoverflowOverlay();
      }
      _lastCoverflowCollection = collection;
      final overlay = Overlay.of(context, rootOverlay: true);
      _coverflowOverlayEntry = OverlayEntry(
        builder: (_) => CoverflowOverlay(
          onDismiss: _dismissCoverflow,
          collection: collection,
        ),
      );
      overlay.insert(_coverflowOverlayEntry!);
    });
  }

  void _dismissCoverflow() {
    _removeCoverflowOverlay();
    ref.read(mobileCoverflowDismissedProvider.notifier).dismiss();
    ref.read(mobileCoverflowRequestedProvider.notifier).clear();
  }

  void _removeCoverflowOverlay() {
    _coverflowOverlayEntry?.remove();
    _coverflowOverlayEntry?.dispose();
    _coverflowOverlayEntry = null;
    _lastCoverflowCollection = null;
  }

  Widget _buildScaffold(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final ios = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    final verticalBar = ios ? GlassVerticalBar.maybeOf(context) : null;
    final wide =
        verticalBar == null &&
        SpotifinBreakpoints.showsRail(MediaQuery.sizeOf(context));
    final playerPanels = ref.watch(playerPanelProvider);
    final hasTrack = _hasTrack;
    final selectedIndex = widget.controller.selectedIndex;
    _visitedDestinations.add(selectedIndex);
    final content = SpotifinChromeInsets(
      bottom: verticalBar != null
          ? SpotifinChromeInsets.stripBottom
          : wide
          ? SpotifinChromeInsets.fallbackBottom
          : SpotifinChromeInsets.glassMobileBottom,
      child: _buildDestinationStack(selectedIndex),
    );
    if (wide) {
      return _buildWideScaffold(
        width: width,
        selectedIndex: selectedIndex,
        hasTrack: hasTrack,
        showPlayerPanel:
            width >= SpotifinBreakpoints.playerPanel &&
            !playerPanels.isEmpty &&
            hasTrack,
        content: content,
      );
    }
    final showAccessory = hasTrack || _hasRemoteSessions;
    final accessory = hasTrack
        ? const PlayerBar()
        : const GlassSurface.bottomBar(child: RemoteNowPlayingBar());
    final plainBody = verticalBar == null
        ? content
        : VerticalBarContent(
            content: content,
            playerBar: showAccessory ? accessory : null,
          );
    return Stack(
      children: [
        const Positioned.fill(child: AmbientArtworkBackdrop()),
        DuoSplitScope(
          builder: (context, halfFolded) {
            final duoSplit = halfFolded && hasTrack;
            final accent = SpotifinChromeTheme.accentOf(context);
            return DismissSheetsOnSplit(
              split: duoSplit,
              child: GlassScaffold(
                backgroundColor: Colors.transparent,
                settings: SpotifinGlass.settings,
                topEdgeFade: false,
                bottomBar: GlassTabBar.bottom(
                  settings: SpotifinGlass.bottomBarSettings,
                  indicatorSettings: SpotifinGlass.bottomBarSettings,
                  selectedIndex: selectedIndex,
                  onTabSelected: widget.controller.selectDestination,
                  selectedIconColor: accent,
                  unselectedIconColor: SpotifinColors.text,
                  selectedLabelColor: accent,
                  unselectedLabelColor: SpotifinColors.text,
                  interactionGlowColor: accent,
                  bottomAccessorySpacing: 0,
                  bottomAccessory: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: accessory,
                  ),
                  bottomAccessoryEnabled: showAccessory && !duoSplit,
                  bottomAccessoryHeight: 74,
                  verticalPadding: 12,
                  tabs: _destinations
                      .map(
                        (item) => GlassTab(
                          icon: Icon(item.icon),
                          activeIcon: Icon(item.selectedIcon),
                          label: item.label,
                        ),
                      )
                      .toList(),
                ),
                body: duoSplit
                    ? DuoSplitBody(
                        panelOpen: !playerPanels.withoutPlayer.isEmpty,
                        browsingBuilder: (_, inset) => SpotifinChromeInsets(
                          bottom: inset,
                          child: _buildDestinationStack(selectedIndex),
                        ),
                        fallbackBuilder: (_) => plainBody,
                      )
                    : plainBody,
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildWideScaffold({
    required double width,
    required int selectedIndex,
    required bool hasTrack,
    required bool showPlayerPanel,
    required Widget content,
  }) {
    const gap = SpotifinSpacing.xs;
    final chromeBottom = hasTrack ? DesktopPlayerBar.height + gap * 2 : gap;
    final playerPanelWidth = _playerPanelWidth.clamp(
      _minimumPlayerPanelWidth,
      width * 0.5,
    );
    return Scaffold(
      backgroundColor: SpotifinColors.background,
      body: Stack(
        children: [
          const Positioned.fill(child: AmbientArtworkBackdrop()),
          Positioned.fill(
            child: Row(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(gap, gap, 0, chromeBottom),
                  child: GlassSurface(
                    radius: SpotifinRadii.glass,
                    child: SpotifinSidebar(
                      selectedIndex: selectedIndex,
                      onDestinationSelected:
                          widget.controller.selectDestination,
                      extended: width >= SpotifinBreakpoints.extendedRail,
                      destinations: _destinations,
                      extendedContent: SidebarPlaylists(
                        onSelected: _openPlaylist,
                        onOpenCollection: _openSidebarCollection,
                      ),
                    ),
                  ),
                ),
                Expanded(child: content),
                if (showPlayerPanel)
                  SizedBox(
                    width: playerPanelWidth,
                    child: Row(
                      children: [
                        _PanelResizeHandle(
                          onDrag: (delta) => setState(() {
                            _playerPanelWidth = (_playerPanelWidth - delta)
                                .clamp(_minimumPlayerPanelWidth, width * 0.5);
                          }),
                        ),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              0,
                              gap,
                              gap,
                              chromeBottom,
                            ),
                            child: const PlayerSidePanel(),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Positioned(
            left: hasTrack ? gap : null,
            right: gap,
            bottom: gap,
            child: hasTrack
                ? const PlayerBar()
                : const GlassSurface.circle(child: PlaybackDeviceButton()),
          ),
        ],
      ),
    );
  }

  Widget _buildDestinationStack(int selectedIndex) => AmbientArtworkPages(
    child: IndexedStack(
      index: selectedIndex,
      children: List.generate(
        _screens.length,
        (index) => _visitedDestinations.contains(index)
            ? _buildDestinationNavigator(index)
            : const SizedBox.shrink(),
      ),
    ),
  );

  Widget _buildDestinationNavigator(int index) => Navigator(
    key: _navigatorKeys[index],
    onGenerateRoute: (_) =>
        MaterialPageRoute<void>(builder: (_) => _screens[index]),
  );
}

class _PanelResizeHandle extends StatefulWidget {
  const _PanelResizeHandle({required this.onDrag});

  final ValueChanged<double> onDrag;

  @override
  State<_PanelResizeHandle> createState() => _PanelResizeHandleState();
}

class _PanelResizeHandleState extends State<_PanelResizeHandle> {
  var _active = false;

  void _setActive(bool active) => setState(() => _active = active);

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.resizeColumn,
    onEnter: (_) => _setActive(true),
    onExit: (_) => _setActive(false),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragUpdate: (details) => widget.onDrag(details.delta.dx),
      child: SizedBox(
        width: 8,
        child: Center(
          child: AnimatedOpacity(
            opacity: _active ? 1 : 0,
            duration: const Duration(milliseconds: 150),
            child: const SizedBox(
              width: 3,
              height: 40,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: SpotifinColors.textMuted,
                  borderRadius: BorderRadius.all(Radius.circular(2)),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

const _destinations = <SpotifinSidebarDestination>[
  SpotifinSidebarDestination(
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
    label: 'Home',
  ),
  SpotifinSidebarDestination(
    icon: Icons.library_music_outlined,
    selectedIcon: Icons.library_music_rounded,
    label: 'Library',
  ),
  SpotifinSidebarDestination(
    icon: Icons.download_for_offline_outlined,
    selectedIcon: Icons.download_for_offline_rounded,
    label: 'Downloads',
  ),
  SpotifinSidebarDestination(
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings_rounded,
    label: 'Settings',
  ),
];
