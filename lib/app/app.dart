import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/login_screen.dart';
import '../features/car/car_bootstrap.dart';
import '../features/car/carplay_shuffle.dart';
import '../features/car/carplay_up_next.dart';
import '../features/common/brand_logo.dart';
import '../features/shell/shell_controller.dart';
import '../features/shell/shell_screen.dart';
import '../features/updates/update_prompt.dart';
import '../platform/duo_display.dart';
import '../platform/omarchy_appearance.dart';
import '../services/shortcuts/play_library_handler.dart';
import '../services/updates/release_info.dart';
import 'app_shortcuts.dart';
import 'providers.dart';
import 'state/app_controller.dart';
import 'theme.dart';

class SpotifinApp extends ConsumerStatefulWidget {
  const SpotifinApp({super.key});

  @override
  ConsumerState<SpotifinApp> createState() => _SpotifinAppState();
}

class _SpotifinAppState extends ConsumerState<SpotifinApp>
    with WidgetsBindingObserver {
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _shellController = ShellController();
  late final CarPlayShuffle _carPlayShuffle;
  late final CarPlayUpNext _carPlayUpNext;
  void Function()? _carCleanup;
  StreamSubscription<OmarchyAppearance>? _appearanceChanges;
  ThemeData _theme = buildTheme();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _appearanceChanges = watchOmarchyAppearance().listen((appearance) {
      setState(() => _theme = buildTheme(omarchy: appearance));
    });
    _carPlayShuffle = CarPlayShuffle(ref.read(activePlaybackProvider))..start();
    _carPlayUpNext = CarPlayUpNext(ref.read(activePlaybackProvider))..start();
    _carCleanup = initCarListeners(
      ref,
      onCarPlayConnectionChange: _carPlayShuffle.resync,
    );
    Future.microtask(ref.read(appControllerProvider.notifier).initialize);
    Future.microtask(() => configurePlayLibraryShortcut(ref));
    Future.microtask(ref.read(castControllerProvider).discoverInBackground);
    Future.microtask(
      ref.read(updateControllerProvider.notifier).checkOnStartup,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_appearanceChanges?.cancel());
    _carCleanup?.call();
    _carCleanup = null;
    _carPlayShuffle.dispose();
    _carPlayUpNext.dispose();
    _shellController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final cast = ref.read(castControllerProvider);
    if (state == AppLifecycleState.resumed) {
      ref.read(appControllerProvider.notifier).refresh(silent: true);
      unawaited(cast.handleAppForeground());
    } else if (state == AppLifecycleState.paused) {
      unawaited(cast.handleAppBackground());
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(
      appControllerProvider.select((state) => state.status),
    );
    ref.listen(updateControllerProvider.select((state) => state.release), (
      previous,
      release,
    ) {
      if (release != null && previous?.version != release.version) {
        _showUpdatePrompt(release);
      }
    });
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Spotifin',
      debugShowCheckedModeBanner: false,
      theme: _theme,
      builder: (context, child) => DuoDisplayHost(
        child: Material(type: MaterialType.transparency, child: child!),
      ),
      shortcuts: buildAppShortcuts(enabled: status == AppStatus.ready),
      actions: buildAppActions(
        onTogglePlayback: _togglePlayback,
        onOpenSearch: _openSearch,
        onPreviousTrack: _playPrevious,
        onNextTrack: _playNext,
      ),
      home: switch (status) {
        AppStatus.starting => const _StartupScreen(),
        AppStatus.signedOut => const LoginScreen(),
        AppStatus.ready => ShellScreen(controller: _shellController),
      },
    );
  }

  void _togglePlayback() {
    final active = ref.read(activePlaybackProvider);
    if (active.state.track == null) return;
    _guard(active.toggle);
  }

  Future<void> _showUpdatePrompt(ReleaseInfo release) async {
    final context = _navigatorKey.currentContext;
    if (context == null) return;
    await promptUpdateAvailable(context, ref, release);
  }

  void _openSearch() {
    _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    _shellController.openSearch();
  }

  void _playPrevious() {
    final active = ref.read(activePlaybackProvider);
    if (active.state.track == null) return;
    _guard(active.previous);
  }

  void _playNext() {
    final active = ref.read(activePlaybackProvider);
    if (active.state.track == null) return;
    _guard(active.next);
  }

  /// Runs an owner action from a keyboard shortcut without an unhandled
  /// future: rejections (frozen handoff, recovery, disabled capability)
  /// are swallowed here while staying visible on the owner's error state.
  void _guard(Future<void> Function() action) {
    Future<void> run() async {
      try {
        await action();
      } catch (_) {}
    }

    run();
  }
}

class _StartupScreen extends StatelessWidget {
  const _StartupScreen();

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SpotifinLogo(size: 72),
          SizedBox(height: 24),
          CircularProgressIndicator(),
        ],
      ),
    ),
  );
}
