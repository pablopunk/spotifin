import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/state/sidebar_collections.dart';
import '../../app/theme.dart';
import 'design_system.dart';

class SidebarCollectionDrag extends StatelessWidget {
  const SidebarCollectionDrag({
    required this.collection,
    required this.child,
    super.key,
  });

  final SidebarCollection collection;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width < SpotifinBreakpoints.extendedRail) {
      return child;
    }
    return Draggable<SidebarCollection>(
      data: collection,
      feedback: Material(
        color: SpotifinColors.raised,
        elevation: 8,
        borderRadius: BorderRadius.circular(SpotifinRadii.small),
        child: SizedBox(
          width: 200,
          child: ListTile(
            leading: const Icon(Icons.push_pin_outlined),
            title: Text(
              collection.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: .45, child: child),
      child: child,
    );
  }
}

Future<void> changeSidebarPin(
  BuildContext context,
  WidgetRef ref,
  SidebarCollection collection, {
  required bool remove,
}) async {
  final controller = ref.read(
    sidebarCollectionsProvider(ref.read(sidebarOwnerProvider)).notifier,
  );
  try {
    await (remove ? controller.remove(collection) : controller.pin(collection));
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save sidebar collections.')),
      );
    }
  }
}
