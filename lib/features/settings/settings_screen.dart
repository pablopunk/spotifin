import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/providers.dart';
import '../../app/features.dart';
import '../../app/theme.dart';
import '../../services/updates/sparkle_updater.dart';
import '../../services/updates/update_controller.dart';
import '../common/design_system.dart';
import '../downtify/downtify_settings_screen.dart';
import '../updates/update_prompt.dart';
import '../common/glass_overlays.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final session = state.session;
    final packageInfo = ref.watch(packageInfoProvider).value;
    final updateState = ref.watch(updateControllerProvider);
    final desktop = SpotifinBreakpoints.showsRail(MediaQuery.sizeOf(context));
    return Scaffold(
      appBar: desktop ? null : AppBar(title: const Text('Settings')),
      body: ListView(
        padding: EdgeInsets.only(
          bottom: SpotifinChromeInsets.bottomOf(context),
        ),
        children: [
          SpotifinSettingsGroup(
            title: 'Account',
            children: [
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: SpotifinColors.accent,
                  foregroundColor: Colors.black,
                  child: Icon(Icons.person_rounded),
                ),
                title: Text(session?.userName ?? ''),
                subtitle: Text(session?.serverUrl ?? ''),
              ),
            ],
          ),
          SpotifinSettingsGroup(
            title: 'Playback',
            children: [
              SwitchListTile.adaptive(
                value: state.normalization,
                onChanged: ref
                    .read(appControllerProvider.notifier)
                    .setNormalization,
                title: const Text('Volume normalization'),
                subtitle: const Text('Use Jellyfin gain data when available'),
              ),
              if (ref.watch(castControllerProvider).isSupported) ...[
                const Divider(indent: 16, endIndent: 16),
                const _JellyfinCastReceiverSwitch(),
              ],
              const Divider(indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.high_quality_rounded),
                title: const Text('Streaming quality'),
                subtitle: Text(
                  state.smallStreaming ? 'Small file' : 'Full quality',
                ),
                onTap: () => _chooseQuality(
                  context,
                  state.smallStreaming,
                  ref.read(appControllerProvider.notifier).setSmallStreaming,
                ),
              ),
              const Divider(indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.download_rounded),
                title: const Text('Download quality'),
                subtitle: Text(
                  state.smallDownloads ? 'Small file' : 'Full quality',
                ),
                onTap: () => _chooseQuality(
                  context,
                  state.smallDownloads,
                  ref.read(appControllerProvider.notifier).setSmallDownloads,
                ),
              ),
            ],
          ),
          SpotifinSettingsGroup(
            title: 'Library',
            children: [
              ListTile(
                leading: const Icon(Icons.refresh_rounded),
                title: const Text('Refresh library'),
                subtitle: Text(
                  state.syncing ? 'Refreshing…' : 'Sync from Jellyfin',
                ),
                onTap: state.syncing
                    ? null
                    : ref.read(appControllerProvider.notifier).refresh,
              ),
              const Divider(indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(
                  Icons.logout_rounded,
                  color: SpotifinColors.negative,
                ),
                title: const Text('Sign out'),
                onTap: () => _confirmSignOut(context, ref),
              ),
            ],
          ),
          if (AppFeatures.downtify)
            SpotifinSettingsGroup(
              title: 'Integrations',
              children: [
                ListTile(
                  leading: const Icon(Icons.cloud_download_outlined),
                  title: const Text('Downtify'),
                  subtitle: const Text('Add external songs to Jellyfin'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const DowntifySettingsScreen(),
                    ),
                  ),
                ),
              ],
            ),
          SpotifinSettingsGroup(
            title: 'About',
            children: [
              if (!kIsWeb) ...[
                ListTile(
                  leading: const Icon(Icons.system_update_rounded),
                  title: const Text('Check for updates'),
                  subtitle: updateState.checking
                      ? const Text('Checking…')
                      : null,
                  onTap: updateState.checking
                      ? null
                      : () => _checkForUpdates(context, ref),
                ),
                const Divider(indent: 16, endIndent: 16),
              ],
              ListTile(
                leading: SvgPicture.asset(
                  'assets/branding/github.svg',
                  width: 24,
                  height: 24,
                  colorFilter: const ColorFilter.mode(
                    SpotifinColors.textMuted,
                    BlendMode.srcIn,
                  ),
                ),
                title: const Text('GitHub'),
                subtitle: const Text('Star the project and report issues'),
                onTap: () => _openGitHub(context),
              ),
              const Divider(indent: 16, endIndent: 16),
              AboutListTile(
                icon: const Icon(Icons.info_outline_rounded),
                applicationName: 'Spotifin',
                applicationVersion: packageInfo == null
                    ? null
                    : '${packageInfo.version} (${packageInfo.buildNumber})',
                applicationLegalese:
                    'Free, open-source Jellyfin music player (AGPL-3.0)',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => GlassAlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'This removes local catalog data and the saved queue from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(appControllerProvider.notifier).signOut();
    }
  }

  Future<void> _openGitHub(BuildContext context) async {
    final opened = await launchUrl(
      Uri.parse('https://github.com/pablopunk/spotifin'),
      mode: LaunchMode.externalApplication,
    );
    if (opened || !context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Could not open GitHub.')));
  }

  Future<void> _checkForUpdates(BuildContext context, WidgetRef ref) async {
    if (SparkleUpdater.supported) {
      await SparkleUpdater.checkForUpdates();
      return;
    }
    final check = await ref.read(updateControllerProvider.notifier).checkNow();
    if (!context.mounted) return;
    switch (check.status) {
      case UpdateCheckStatus.upToDate:
        await showUpToDateDialog(context, check.currentVersion);
      case UpdateCheckStatus.available:
        await promptUpdateAvailable(context, ref, check.release!);
      case UpdateCheckStatus.failed:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not check for updates.')),
        );
    }
  }

  Future<void> _chooseQuality(
    BuildContext context,
    bool current,
    Future<void> Function(bool) save,
  ) async {
    final selected = await showDialog<bool>(
      context: context,
      builder: (context) => GlassSimpleDialog(
        title: const Text('Choose quality'),
        children: [
          RadioGroup<bool>(
            groupValue: current,
            onChanged: (value) => Navigator.pop(context, value),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RadioListTile<bool>(
                  value: false,
                  title: Text('Full quality'),
                  subtitle: Text('Prefer the original audio'),
                ),
                RadioListTile<bool>(
                  value: true,
                  title: Text('Small file'),
                  subtitle: Text('AAC at about 128 kbps'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (selected != null) await save(selected);
  }
}

class _JellyfinCastReceiverSwitch extends ConsumerWidget {
  const _JellyfinCastReceiverSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cast = ref.watch(castControllerProvider);
    return ListenableBuilder(
      listenable: cast,
      builder: (context, _) => SwitchListTile.adaptive(
        value: cast.useJellyfinReceiver,
        onChanged: cast.busy ? null : cast.setJellyfinReceiver,
        title: const Text('Use Jellyfin’s Chromecast receiver'),
        subtitle: const Text('Slower to start; use it if casting fails'),
      ),
    );
  }
}
