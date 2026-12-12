import 'dart:math' as math;

import '../../storage/database.dart';

class CollectionQueue {
  const CollectionQueue({required this.context, required this.index});

  final List<Track> context;
  final int index;

  factory CollectionQueue.prepare(
    List<Track> tracks, {
    required bool shuffle,
    math.Random? random,
    int? startIndex,
  }) {
    final prepared = prepareOrder(
      tracks,
      shuffle: shuffle,
      random: random,
      startIndex: startIndex,
    );
    return CollectionQueue(context: prepared.context, index: prepared.index);
  }

  static PreparedOrder<T> prepareOrder<T>(
    List<T> items, {
    required bool shuffle,
    math.Random? random,
    int? startIndex,
  }) {
    if (items.isEmpty) return PreparedOrder<T>(context: const [], index: 0);
    if (!shuffle) {
      final index = (startIndex ?? 0).clamp(0, items.length - 1);
      return PreparedOrder(context: List.of(items), index: index);
    }
    final rng = random ?? math.Random();
    final remaining = List.of(items);
    final requested = startIndex ?? rng.nextInt(remaining.length);
    final clamped = requested.clamp(0, remaining.length - 1);
    final first = remaining.removeAt(clamped);
    remaining.shuffle(rng);
    return PreparedOrder(context: [first, ...remaining], index: 0);
  }

  static RemainderShuffle shuffleRemainder({
    required List<Track> queueSuffix,
    required List<String> idSuffix,
    required List<Track> tail,
    required math.Random random,
    required String Function() newId,
  }) {
    assert(queueSuffix.length == idSuffix.length);
    final entries = <_RemainderEntry>[
      for (var index = 0; index < queueSuffix.length; index++)
        _RemainderEntry(queueSuffix[index], idSuffix[index]),
      for (final track in tail) _RemainderEntry(track, null),
    ];
    entries.shuffle(random);
    final queueLength = queueSuffix.length;
    final shuffledQueue = entries.sublist(0, queueLength);
    final shuffledTail = entries.sublist(queueLength);
    return RemainderShuffle(
      queueTracks: [for (final entry in shuffledQueue) entry.track],
      queueIds: [for (final entry in shuffledQueue) entry.id ?? newId()],
      tail: [for (final entry in shuffledTail) entry.track],
    );
  }
}

class PreparedOrder<T> {
  const PreparedOrder({required this.context, required this.index});

  final List<T> context;
  final int index;
}

class RemainderShuffle {
  const RemainderShuffle({
    required this.queueTracks,
    required this.queueIds,
    required this.tail,
  });

  final List<Track> queueTracks;
  final List<String> queueIds;
  final List<Track> tail;
}

class _RemainderEntry {
  _RemainderEntry(this.track, this.id);

  final Track track;
  final String? id;
}
