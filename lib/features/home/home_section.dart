import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../common/design_system.dart';

class HomeSection extends StatelessWidget {
  const HomeSection({
    required this.title,
    required this.itemCount,
    required this.itemBuilder,
    this.onTitleTap,
    this.actions,
    this.compact = false,
    super.key,
  });

  final String title;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final VoidCallback? onTitleTap;
  final Widget? actions;
  final bool compact;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: SpotifinSpacing.xl),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: SpotifinSpacing.lg),
          child: Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: _SectionTitle(title: title, onTap: onTitleTap),
                ),
              ),
              ?actions,
            ],
          ),
        ),
        const SizedBox(height: SpotifinSpacing.sm),
        SizedBox(
          height: compact ? 188 : 224,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: SpotifinSpacing.lg),
            scrollDirection: Axis.horizontal,
            itemCount: itemCount,
            separatorBuilder: (_, _) =>
                const SizedBox(width: SpotifinSpacing.md),
            itemBuilder: (context, index) => SizedBox(
              width: compact ? 128 : 164,
              child: itemBuilder(context, index),
            ),
          ),
        ),
      ],
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.onTap});

  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final label = Text(
      title,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.headlineSmall,
    );
    if (onTap == null) return label;
    return InkWell(
      borderRadius: BorderRadius.circular(SpotifinRadii.small),
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: label),
          const Icon(
            Icons.chevron_right_rounded,
            size: 28,
            color: SpotifinColors.textMuted,
          ),
        ],
      ),
    );
  }
}
