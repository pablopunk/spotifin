import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import 'artwork.dart';

abstract final class AmbientArtworkStyle {
  static const blurSigma = 100.0;
  static const artworkOpacity = .55;
  static const saturation = 1.15;
  static const fade = Duration(milliseconds: 900);
  static const scrim = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x66000000), Color(0xA6000000)],
  );
}

class AmbientArtworkBackdrop extends ConsumerWidget {
  const AmbientArtworkBackdrop({this.child, super.key});

  final Widget? child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activePlaybackProvider);
    return ListenableBuilder(
      listenable: active,
      builder: (context, _) {
        final track = active.state.track;
        final itemId = track == null ? null : track.albumId ?? track.id;
        return Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: SpotifinColors.background),
            AnimatedSwitcher(
              duration: AmbientArtworkStyle.fade,
              layoutBuilder: (current, previous) => Stack(
                fit: StackFit.expand,
                children: [...previous, ?current],
              ),
              child: itemId == null
                  ? const SizedBox.expand()
                  : _BlurredArtwork(key: ValueKey(itemId), itemId: itemId),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(gradient: AmbientArtworkStyle.scrim),
            ),
            ?child,
          ],
        );
      },
    );
  }
}

class _BlurredArtwork extends StatelessWidget {
  const _BlurredArtwork({required this.itemId, super.key});

  final String itemId;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: AmbientArtworkStyle.artworkOpacity,
    child: ClipRect(
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(
          sigmaX: AmbientArtworkStyle.blurSigma,
          sigmaY: AmbientArtworkStyle.blurSigma,
          tileMode: TileMode.clamp,
        ),
        child: ColorFiltered(
          colorFilter: _saturate(AmbientArtworkStyle.saturation),
          child: FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            child: Artwork(itemId: itemId, size: 128, borderRadius: 0),
          ),
        ),
      ),
    ),
  );
}

class AmbientPageTransitionsBuilder extends PageTransitionsBuilder {
  const AmbientPageTransitionsBuilder();

  static const _platform = CupertinoPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _platform.buildTransitions(
    route,
    context,
    animation,
    secondaryAnimation,
    _WindowAlignedBackdrop(child: child),
  );
}

class AmbientArtworkScope extends StatefulWidget {
  const AmbientArtworkScope({required this.child, super.key});

  final Widget child;

  @override
  State<AmbientArtworkScope> createState() => _AmbientArtworkScopeState();
}

class _AmbientArtworkScopeState extends State<AmbientArtworkScope> {
  final _window = LayerLink();

  @override
  Widget build(BuildContext context) => _AmbientWindowLink(
    link: _window,
    child: CompositedTransformTarget(link: _window, child: widget.child),
  );
}

class _AmbientWindowLink extends InheritedWidget {
  const _AmbientWindowLink({required this.link, required super.child});

  final LayerLink link;

  static LayerLink? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_AmbientWindowLink>()?.link;

  @override
  bool updateShouldNotify(_AmbientWindowLink oldWidget) =>
      link != oldWidget.link;
}

class _WindowAlignedBackdrop extends StatelessWidget {
  const _WindowAlignedBackdrop({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final window = _AmbientWindowLink.maybeOf(context);
    if (window == null) return AmbientArtworkBackdrop(child: child);
    final size = MediaQuery.sizeOf(context);
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            left: 0,
            top: 0,
            width: size.width,
            height: size.height,
            child: CompositedTransformFollower(
              link: window,
              showWhenUnlinked: false,
              child: const IgnorePointer(child: AmbientArtworkBackdrop()),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class AmbientArtworkPages extends StatelessWidget {
  const AmbientArtworkPages({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    const transitions = AmbientPageTransitionsBuilder();
    return Theme(
      data: Theme.of(context).copyWith(
        scaffoldBackgroundColor: Colors.transparent,
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.iOS: transitions,
            TargetPlatform.macOS: transitions,
          },
        ),
      ),
      child: child,
    );
  }
}

ColorFilter _saturate(double amount) {
  const red = .2126, green = .7152, blue = .0722;
  final keep = 1 - amount;
  return ColorFilter.matrix([
    red * keep + amount, green * keep, blue * keep, 0, 0, //
    red * keep, green * keep + amount, blue * keep, 0, 0, //
    red * keep, green * keep, blue * keep + amount, 0, 0, //
    0, 0, 0, 1, 0,
  ]);
}
