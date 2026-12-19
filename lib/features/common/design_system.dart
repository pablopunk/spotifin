import 'package:flutter/material.dart';

import '../../app/theme.dart';

abstract final class SpotifinSpacing {
  static const xxs = 4.0;
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 20.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

abstract final class SpotifinStrip {
  static const minimumWidth = 80.0;

  static ({bool left, bool right}) sidesOf(EdgeInsets padding) => (
    left: padding.left >= minimumWidth && padding.right == 0,
    right: padding.right >= minimumWidth && padding.left == 0,
  );
}

abstract final class SpotifinBreakpoints {
  static const mobile = 576.0;
  static const rail = 896.0;
  static const largeScreenRail = 840.0;
  static const extendedRail = 1150.0;
  static const playerPanel = 1400.0;

  static bool isHandset(Size screen) => screen.shortestSide < mobile;

  static double railWidthFor(Size screen) =>
      isHandset(screen) ? rail : largeScreenRail;

  static bool showsRail(Size screen) => screen.width >= railWidthFor(screen);
}

class SpotifinChromeInsets extends InheritedWidget {
  const SpotifinChromeInsets({
    required this.bottom,
    required super.child,
    super.key,
  });

  static const fallbackBottom = 120.0;
  static const glassMobileBottom = 178.0;
  static const stripBottom = 96.0;

  final double bottom;

  static double bottomOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<SpotifinChromeInsets>()
          ?.bottom ??
      fallbackBottom;

  @override
  bool updateShouldNotify(SpotifinChromeInsets oldWidget) =>
      bottom != oldWidget.bottom;
}

class SpotifinPageTitle extends StatelessWidget {
  const SpotifinPageTitle(this.title, {this.action, super.key});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      SpotifinSpacing.lg,
      SpotifinSpacing.xl,
      SpotifinSpacing.lg,
      SpotifinSpacing.md,
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.headlineLarge),
        ),
        ?action,
      ],
    ),
  );
}

class SpotifinTabBar extends StatelessWidget implements PreferredSizeWidget {
  const SpotifinTabBar({
    required this.labels,
    this.icons = const {},
    this.alignment = TabAlignment.start,
    this.onTap,
    super.key,
  });

  final List<String> labels;
  final Map<String, IconData> icons;
  final TabAlignment alignment;
  final ValueChanged<int>? onTap;

  @override
  Size get preferredSize => const Size.fromHeight(48);

  @override
  Widget build(BuildContext context) => TabBar(
    isScrollable: true,
    tabAlignment: alignment,
    padding: const EdgeInsets.symmetric(horizontal: SpotifinSpacing.xxs),
    indicatorPadding: const EdgeInsets.symmetric(vertical: 6),
    onTap: onTap,
    tabs: labels.map(_tab).toList(),
  );

  Tab _tab(String label) {
    final icon = icons[label];
    if (icon == null) return Tab(text: label);
    return Tab(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: SpotifinSpacing.xs,
        children: [Icon(icon, size: 18), Text(label)],
      ),
    );
  }
}

class SpotifinEmptyState extends StatelessWidget {
  const SpotifinEmptyState({
    required this.icon,
    required this.title,
    this.message,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(SpotifinSpacing.xxl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: const BoxDecoration(
              color: SpotifinColors.controlFill,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 38, color: SpotifinColors.textMuted),
          ),
          const SizedBox(height: SpotifinSpacing.lg),
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          if (message != null) ...[
            const SizedBox(height: SpotifinSpacing.xs),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: SpotifinColors.textMuted),
            ),
          ],
        ],
      ),
    ),
  );
}

class SpotifinSurface extends StatelessWidget {
  const SpotifinSurface({
    required this.child,
    this.padding = const EdgeInsets.all(SpotifinSpacing.md),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Material(
    color: SpotifinColors.glassFill,
    borderRadius: BorderRadius.circular(
      SpotifinChromeTheme.radiusOf(context, SpotifinRadii.glass),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: padding, child: child),
  );
}

class SpotifinSettingsGroup extends StatelessWidget {
  const SpotifinSettingsGroup({
    required this.title,
    required this.children,
    super.key,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      SpotifinSpacing.md,
      SpotifinSpacing.sm,
      SpotifinSpacing.md,
      SpotifinSpacing.lg,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            SpotifinSpacing.xs,
            0,
            SpotifinSpacing.xs,
            SpotifinSpacing.xs,
          ),
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(color: SpotifinColors.textMuted),
          ),
        ),
        SpotifinSurface(
          padding: EdgeInsets.zero,
          child: Column(children: children),
        ),
      ],
    ),
  );
}

class SpotifinPlayButton extends StatelessWidget {
  const SpotifinPlayButton({
    required this.onPressed,
    this.playing = false,
    this.large = false,
    super.key,
  });

  final VoidCallback? onPressed;
  final bool playing;
  final bool large;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: playing ? 'Pause' : 'Play',
    excludeFromSemantics: true,
    child: FilledButton(
      style: FilledButton.styleFrom(
        shape: const CircleBorder(),
        padding: EdgeInsets.all(large ? 18 : 12),
        minimumSize: Size.square(large ? 64 : 48),
      ),
      onPressed: onPressed,
      child: Icon(
        playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
        semanticLabel: playing ? 'Pause' : 'Play',
        size: large ? 34 : 26,
      ),
    ),
  );
}

class SpotifinCountLabel extends StatelessWidget {
  const SpotifinCountLabel(this.count, {super.key});

  final int count;

  @override
  Widget build(BuildContext context) =>
      Text(songCountLabel(count), style: Theme.of(context).textTheme.bodySmall);
}

String songCountLabel(int count) => '$count ${count == 1 ? 'song' : 'songs'}';

class SpotifinCollectionCard extends StatefulWidget {
  const SpotifinCollectionCard({
    required this.artwork,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.onPlay,
    this.active = false,
    this.playing = false,
    this.playTooltip = 'Play',
    super.key,
  });

  final Widget artwork;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final VoidCallback? onPlay;
  final bool active;
  final bool playing;
  final String playTooltip;

  @override
  State<SpotifinCollectionCard> createState() => _SpotifinCollectionCardState();
}

class _SpotifinCollectionCardState extends State<SpotifinCollectionCard> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final showPlay = widget.onPlay != null && (_hovered || widget.active);
    final borderRadius = BorderRadius.circular(
      SpotifinChromeTheme.radiusOf(context, SpotifinRadii.panel),
    );
    final titleStyle = Theme.of(context).textTheme.titleSmall?.copyWith(
      color: widget.active ? SpotifinChromeTheme.accentOf(context) : null,
    );
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          color: _hovered ? SpotifinColors.glassFill : Colors.transparent,
          borderRadius: borderRadius,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: borderRadius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            hoverColor: Colors.transparent,
            borderRadius: borderRadius,
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.all(SpotifinSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(child: widget.artwork),
                        if (showPlay)
                          Positioned(
                            right: 8,
                            bottom: 8,
                            child: Tooltip(
                              message: widget.playTooltip,
                              child: SpotifinPlayButton(
                                onPressed: widget.onPlay,
                                playing: widget.active && widget.playing,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: SpotifinSpacing.sm),
                  Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: titleStyle,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Widget spotifinGrid({
  required int itemCount,
  required Widget Function(BuildContext, int) itemBuilder,
}) => Builder(
  builder: (context) => GridView.builder(
    padding: EdgeInsets.fromLTRB(
      16,
      16,
      16,
      SpotifinChromeInsets.bottomOf(context),
    ),
    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 220,
      mainAxisExtent: 238,
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
    ),
    itemCount: itemCount,
    itemBuilder: itemBuilder,
  ),
);
