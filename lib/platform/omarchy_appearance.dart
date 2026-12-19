import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';

/// The desktop values Spotifin uses to style its glass and controls.
typedef OmarchyAppearance = ({
  Color? accent,
  Color? background,
  double? radius,
});

Stream<OmarchyAppearance> watchOmarchyAppearance() {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.linux) {
    return const Stream.empty();
  }
  final home = Platform.environment['HOME'];
  if (home == null) return const Stream.empty();
  final current = Directory('$home/.local/state/omarchy/current');
  final theme = Directory('${current.path}/theme');
  final colors = File('${theme.path}/colors.toml');

  return Stream<OmarchyAppearance>.multi((events) async {
    StreamSubscription<FileSystemEvent>? currentChanges;
    StreamSubscription<FileSystemEvent>? paletteChanges;
    Socket? socket;
    var canceled = false;
    Timer? paletteDebounce;
    ({Color? accent, Color? background}) palette = (
      accent: null,
      background: null,
    );
    double? radius;
    var roundingRequest = 0;

    void emit() => events.add((
      accent: palette.accent,
      background: palette.background,
      radius: radius,
    ));

    Future<void> refreshRounding() async {
      if (palette.accent == null && palette.background == null) return;
      final request = ++roundingRequest;
      try {
        final result = await Process.run('hyprctl', [
          '-j',
          'getoption',
          'decoration:rounding',
        ]).timeout(const Duration(seconds: 1));
        if (canceled || request != roundingRequest || result.exitCode != 0) {
          return;
        }
        final option = jsonDecode(result.stdout as String);
        final value = option is Map ? option['int'] : null;
        if (value is int && value >= 0 && value != radius) {
          radius = value.toDouble();
          emit();
        }
      } on ProcessException {
        // Hyprland may be unavailable when the app is launched elsewhere.
      } on FormatException {
        // Older versions may return plain text for an unsupported option.
      } on TimeoutException {
        // Keep the last known rounding while the compositor is busy.
      }
    }

    void refreshPalette() {
      paletteDebounce?.cancel();
      paletteDebounce = Timer(const Duration(milliseconds: 100), () async {
        final next = await _readPalette(colors);
        if (canceled || next == palette) return;
        palette = next;
        if (palette.accent == null && palette.background == null) {
          roundingRequest++;
          radius = null;
        }
        emit();
        if (radius == null) await refreshRounding();
      });
    }

    void watchPalette() {
      unawaited(paletteChanges?.cancel());
      paletteChanges = theme.watch().listen((event) {
        if (event.path == colors.path) refreshPalette();
      }, onError: (Object _) {});
    }

    events.onCancel = () async {
      canceled = true;
      paletteDebounce?.cancel();
      socket?.destroy();
      await paletteChanges?.cancel();
      await currentChanges?.cancel();
    };
    final exists = await current.exists();
    if (canceled) return;
    if (!exists) {
      events.close();
      return;
    }
    currentChanges = current.watch().listen((event) {
      if (event.path == theme.path ||
          event.path == '${current.path}/theme.generation') {
        // A theme switch replaces the directory, invalidating its watcher.
        watchPalette();
        refreshPalette();
      }
    }, onError: (Object _) {});
    watchPalette();
    refreshPalette();

    final runtime = Platform.environment['XDG_RUNTIME_DIR'];
    final instance = Platform.environment['HYPRLAND_INSTANCE_SIGNATURE'];
    if (runtime == null || instance == null) return;
    try {
      final connection = await Socket.connect(
        InternetAddress(
          '$runtime/hypr/$instance/.socket2.sock',
          type: InternetAddressType.unix,
        ),
        0,
        timeout: const Duration(seconds: 1),
      );
      if (canceled) {
        connection.destroy();
        return;
      }
      socket = connection;
      utf8.decoder.bind(connection).transform(const LineSplitter()).listen((
        event,
      ) {
        if (event == 'configreloaded>>') unawaited(refreshRounding());
      }, onError: (Object _) => connection.destroy());
    } on SocketException {
      // Palette changes still work outside a Hyprland session.
    } on TimeoutException {
      // The initial rounding query is independent of the event socket.
    }
  }).distinct();
}

Future<({Color? accent, Color? background})> _readPalette(File file) async {
  try {
    return parseOmarchyPalette(await file.readAsString());
  } on FileSystemException {
    return (accent: null, background: null);
  } on FormatException {
    return (accent: null, background: null);
  }
}

@visibleForTesting
({Color? accent, Color? background}) parseOmarchyPalette(String source) {
  final entry = RegExp(
    r"""^[ 	]*(accent|background)[ 	]*=[ 	]*(["']?)(#[0-9a-fA-F]{6})\2[ 	]*(?:#[^\r\n]*)?\r?$""",
    multiLine: true,
  );
  final colors = <String, Color>{};
  for (final match in entry.allMatches(source)) {
    final hex = match[3]!;
    colors[match[1]!] = Color(
      0xFF000000 | int.parse(hex.substring(1), radix: 16),
    );
  }
  return (accent: colors['accent'], background: colors['background']);
}
