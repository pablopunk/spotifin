import 'dart:collection';
import 'dart:math' as math;

import '../../storage/database.dart';
import 'collection_queue.dart';

/// Immutable queue entry identifying one occurrence of a track.
///
/// Two copies of the same track have different [id] values so edits,
/// history, and audio sources can address occurrences rather than track ids.
class QueueEntry {
  const QueueEntry({required this.id, required this.track});

  final String id;
  final Track track;
}

/// Immutable occurrence-based queue state.
///
/// Owns the full collection of entries, the loaded window
/// `[windowStart, windowEnd)`, the nullable **window-relative** current index,
/// and the shuffle flag. Every mutating operation returns a new [QueueState];
/// callers can never write the lists or window offsets in place.
///
/// Manual membership edits ([append], [insertNext], [removeAt], [removeTrack],
/// [reorder]) first discard unloaded collection entries and reset the window
/// start to zero, preserving today's rule that a manual edit stops collection
/// expansion while leaving a valid loaded prefix for later shuffle. Invalid
/// operations return the same state without discarding the tail.
class QueueState {
  const QueueState._(
    this._entries, {
    required this.windowStart,
    required this.windowEnd,
    required this.currentIndex,
    required this.shuffle,
    this._unshuffledRank,
  });

  /// Empty queue: no entries, zero window bounds, null current index.
  factory QueueState.empty() => const QueueState._(
    [],
    windowStart: 0,
    windowEnd: 0,
    currentIndex: null,
    shuffle: false,
  );

  /// Prepares state from a track collection using the current collection
  /// ordering. The initial window holds up to 100 tracks with up to 20
  /// tracks behind the start. Empty input stays empty.
  factory QueueState.prepare(
    List<Track> tracks, {
    int? startIndex,
    required bool shuffle,
    math.Random? random,
    required String Function() newId,
  }) {
    if (tracks.isEmpty) return QueueState.empty();
    final original = [
      for (final track in tracks) QueueEntry(id: newId(), track: track),
    ];
    final prepared = CollectionQueue.prepareOrder(
      original,
      shuffle: shuffle,
      random: random,
      startIndex: startIndex,
    );
    final entries = prepared.context;
    final start = math.max(0, prepared.index - _queueLookBehind);
    final end = math.min(entries.length, start + _initialQueueSize);
    return QueueState._(
      entries,
      windowStart: start,
      windowEnd: end,
      currentIndex: prepared.index - start,
      shuffle: shuffle,
      unshuffledRank: shuffle ? _rankOf(original) : null,
    );
  }

  static Map<String, int> _rankOf(List<QueueEntry> entries) => {
    for (var index = 0; index < entries.length; index++)
      entries[index].id: index,
  };

  /// Restores state from a saved legacy queue: every supplied track is
  /// loaded, the selected index is clamped, and fresh occurrence ids are
  /// allocated. [unshuffledRanks], aligned with [tracks], brings back the
  /// pre-shuffle order. Empty input stays empty.
  factory QueueState.restore(
    List<Track> tracks, {
    required int index,
    required bool shuffle,
    required String Function() newId,
    List<int?>? unshuffledRanks,
  }) {
    if (tracks.isEmpty) return QueueState.empty();
    final entries = [
      for (final track in tracks) QueueEntry(id: newId(), track: track),
    ];
    final ranks = shuffle && unshuffledRanks?.length == entries.length
        ? unshuffledRanks
        : null;
    return QueueState._(
      entries,
      windowStart: 0,
      windowEnd: entries.length,
      currentIndex: index.clamp(0, entries.length - 1),
      shuffle: shuffle,
      unshuffledRank: ranks == null
          ? null
          : {
              for (var i = 0; i < entries.length; i++)
                if (ranks[i] != null) entries[i].id: ranks[i]!,
            },
    );
  }

  /// Pre-shuffle position of each loaded entry, or null when not shuffled.
  List<int?>? get loadedUnshuffledRanks {
    final rank = _unshuffledRank;
    if (rank == null) return null;
    return [for (final entry in loadedEntries) rank[entry.id]];
  }

  static const _initialQueueSize = 100;
  static const _queueLookBehind = 20;
  static const _queueExtensionSize = 100;

  final List<QueueEntry> _entries;

  final int windowStart;
  final int windowEnd;

  /// Window-relative index of the current entry, or null when unset.
  final int? currentIndex;

  final bool shuffle;

  /// Position of each occurrence id in the order the queue had before
  /// shuffle reordered it, so turning shuffle off can restore that order.
  final Map<String, int>? _unshuffledRank;

  /// Full collection of entries (loaded plus any unloaded tail).
  List<QueueEntry> get entries => UnmodifiableListView(_entries);

  /// Currently loaded entries: `entries.sublist(windowStart, windowEnd)`.
  List<QueueEntry> get loadedEntries => UnmodifiableListView(
    _entries.sublist(
      windowStart.clamp(0, _entries.length),
      windowEnd.clamp(0, _entries.length),
    ),
  );

  /// Tracks backing the loaded window.
  List<Track> get loadedTracks =>
      UnmodifiableListView([for (final entry in loadedEntries) entry.track]);

  /// Tracks backing the full collection.
  List<Track> get collectionTracks =>
      UnmodifiableListView([for (final entry in _entries) entry.track]);

  /// Currently selected entry, or null when unset or out of range.
  QueueEntry? get currentEntry {
    final index = currentIndex;
    if (index == null) return null;
    final loaded = loadedEntries;
    if (index < 0 || index >= loaded.length) return null;
    return loaded[index];
  }

  /// Loaded tracks from the current entry onward (current first).
  List<Track> get upcomingTracks {
    final loaded = loadedEntries;
    if (loaded.isEmpty) return const [];
    final index = currentIndex;
    if (index == null || index < 0 || index >= loaded.length) {
      return UnmodifiableListView([for (final entry in loaded) entry.track]);
    }
    return UnmodifiableListView([
      for (var i = index; i < loaded.length; i++) loaded[i].track,
    ]);
  }

  /// Whether collection entries beyond the loaded window still exist.
  bool get hasUnloadedTail => windowEnd < _entries.length;

  /// Absolute (collection-relative) index of the current entry, if any.
  int? get absoluteCurrentIndex {
    final index = currentIndex;
    return index == null ? null : windowStart + index;
  }

  /// Appends [track] as a distinct occurrence and stops automatic expansion.
  QueueState append(Track track, {required String Function() newId}) {
    final base = _collapsed();
    final appended = QueueEntry(id: newId(), track: track);
    final entries = [...base._entries, appended];
    return QueueState._(
      entries,
      windowStart: 0,
      windowEnd: entries.length,
      currentIndex: base.currentIndex,
      shuffle: shuffle,
      unshuffledRank: _rankWithAppended(appended.id),
    );
  }

  /// Appended entries rank after every collection entry, so shuffle off
  /// still plays them last.
  Map<String, int>? _rankWithAppended(String id) {
    final rank = _unshuffledRank;
    if (rank == null) return null;
    final lastAppended = rank.values.fold(_appendedRankBase - 1, math.max<int>);
    return {...rank, id: lastAppended + 1};
  }

  static const _appendedRankBase = 1 << 30;

  /// Restarts from the first entry with fresh occurrence ids and every entry
  /// loaded, as repeat-all does, keeping the pre-shuffle order.
  QueueState restartedFromFirst({required String Function() newId}) {
    if (_entries.isEmpty) return this;
    final rank = _unshuffledRank;
    final renamed = [
      for (final entry in _entries)
        (entry.id, QueueEntry(id: newId(), track: entry.track)),
    ];
    return QueueState._(
      [for (final (_, entry) in renamed) entry],
      windowStart: 0,
      windowEnd: renamed.length,
      currentIndex: 0,
      shuffle: shuffle,
      unshuffledRank: rank == null
          ? null
          : {
              for (final (oldId, entry) in renamed)
                if (rank[oldId] != null) entry.id: rank[oldId]!,
            },
    );
  }

  /// Inserts [tracks] after the current entry (or at zero when there is no
  /// current entry) as distinct occurrences and stops automatic expansion.
  QueueState insertNext(
    List<Track> tracks, {
    required String Function() newId,
  }) {
    if (tracks.isEmpty) return this;
    final base = _collapsed();
    final insertAt = base.absoluteCurrentIndex == null
        ? 0
        : base.absoluteCurrentIndex! + 1;
    final entries = [
      ...base._entries.sublist(0, insertAt),
      for (final track in tracks) QueueEntry(id: newId(), track: track),
      ...base._entries.sublist(insertAt),
    ];
    return QueueState._(
      entries,
      windowStart: 0,
      windowEnd: entries.length,
      currentIndex: base.currentIndex,
      shuffle: shuffle,
      unshuffledRank: _unshuffledRank,
    );
  }

  /// Keeps the entries up to the current one and replaces everything after
  /// it with [tracks] as distinct occurrences, stopping automatic expansion.
  QueueState replaceUpcoming(
    List<Track> tracks, {
    required String Function() newId,
  }) {
    final base = _collapsed();
    final keep = base.absoluteCurrentIndex == null
        ? 0
        : base.absoluteCurrentIndex! + 1;
    final entries = [
      ...base._entries.sublist(0, keep),
      for (final track in tracks) QueueEntry(id: newId(), track: track),
    ];
    return QueueState._(
      entries,
      windowStart: 0,
      windowEnd: entries.length,
      currentIndex: entries.isEmpty ? null : base.currentIndex,
      shuffle: shuffle,
      unshuffledRank: _unshuffledRank,
    );
  }

  /// Removes the loaded entry at window-relative [index]. An invalid index
  /// returns the same state. Removing the current entry selects its
  /// successor, or the new last entry; an empty result has a null index.
  QueueState removeAt(int index) {
    final loadedLength = windowEnd - windowStart;
    if (index < 0 || index >= loadedLength) return this;
    final base = _collapsed();
    final entries = List<QueueEntry>.of(base._entries)..removeAt(index);
    if (entries.isEmpty) {
      return QueueState._(
        const [],
        windowStart: 0,
        windowEnd: 0,
        currentIndex: null,
        shuffle: shuffle,
        unshuffledRank: _unshuffledRank,
      );
    }
    final current = base.currentIndex;
    int? nextCurrent;
    if (current == null) {
      nextCurrent = null;
    } else if (index == current) {
      nextCurrent = index < entries.length ? index : entries.length - 1;
    } else if (index < current) {
      nextCurrent = current - 1;
    } else {
      nextCurrent = current;
    }
    return QueueState._(
      entries,
      windowStart: 0,
      windowEnd: entries.length,
      currentIndex: nextCurrent,
      shuffle: shuffle,
      unshuffledRank: _unshuffledRank,
    );
  }

  /// Removes every occurrence of [trackId]. The current entry is retained by
  /// occurrence id when possible; when the current occurrence itself is
  /// removed, its successor (or the new last entry) is selected.
  QueueState removeTrack(String trackId) {
    var found = false;
    for (final entry in loadedEntries) {
      if (entry.track.id == trackId) {
        found = true;
        break;
      }
    }
    if (!found) {
      for (final entry in _entries) {
        if (entry.track.id == trackId) {
          found = true;
          break;
        }
      }
    }
    if (!found) return this;
    final base = _collapsed();
    final currentId = base.currentEntry?.id;
    final entries = [
      for (final entry in base._entries)
        if (entry.track.id != trackId) entry,
    ];
    if (entries.isEmpty) {
      return QueueState._(
        const [],
        windowStart: 0,
        windowEnd: 0,
        currentIndex: null,
        shuffle: shuffle,
        unshuffledRank: _unshuffledRank,
      );
    }
    if (currentId != null) {
      final retained = entries.indexWhere((entry) => entry.id == currentId);
      if (retained >= 0) {
        return QueueState._(
          entries,
          windowStart: 0,
          windowEnd: entries.length,
          currentIndex: retained,
          shuffle: shuffle,
          unshuffledRank: _unshuffledRank,
        );
      }
    }
    final current = base.currentIndex;
    final nextCurrent = current == null
        ? null
        : math.min(current, entries.length - 1);
    return QueueState._(
      entries,
      windowStart: 0,
      windowEnd: entries.length,
      currentIndex: nextCurrent,
      shuffle: shuffle,
      unshuffledRank: _unshuffledRank,
    );
  }

  /// Moves the loaded entry at window-relative [oldIndex] to window-relative
  /// [newIndex], preserving the current occurrence by id. Invalid indices
  /// return the same state.
  QueueState reorder(int oldIndex, int newIndex) {
    final loadedLength = windowEnd - windowStart;
    if (oldIndex < 0 ||
        oldIndex >= loadedLength ||
        newIndex < 0 ||
        newIndex >= loadedLength) {
      return this;
    }
    final base = _collapsed();
    final currentId = base.currentEntry?.id;
    final entries = List<QueueEntry>.of(base._entries);
    final moved = entries.removeAt(oldIndex);
    entries.insert(newIndex, moved);
    int? nextCurrent = base.currentIndex;
    if (currentId != null) {
      nextCurrent = entries.indexWhere((entry) => entry.id == currentId);
      if (nextCurrent < 0) nextCurrent = base.currentIndex;
    }
    return QueueState._(
      entries,
      windowStart: 0,
      windowEnd: entries.length,
      currentIndex: nextCurrent,
      shuffle: shuffle,
      unshuffledRank: _unshuffledRank,
    );
  }

  /// Selects the loaded occurrence with [entryId]. An unknown id returns the
  /// same state.
  QueueState selectEntry(String entryId) {
    final loaded = loadedEntries;
    final index = loaded.indexWhere((entry) => entry.id == entryId);
    if (index < 0) return this;
    if (index == currentIndex) return this;
    return QueueState._(
      _entries,
      windowStart: windowStart,
      windowEnd: windowEnd,
      currentIndex: index,
      shuffle: shuffle,
      unshuffledRank: _unshuffledRank,
    );
  }

  /// Shuffles the loaded suffix after the current entry together with the
  /// unloaded tail, keeping the loaded prefix through the current occurrence
  /// in place. Every entry keeps its id and the loaded window size is
  /// unchanged.
  QueueState shuffleRemaining({math.Random? random}) {
    final rng = random ?? math.Random();
    final loadedLength = windowEnd - windowStart;
    final current = currentIndex;
    final prefixLength = current == null ? 0 : current + 1;
    if (prefixLength > loadedLength) return this;
    final pool = [
      ..._entries.sublist(windowStart + prefixLength, windowEnd),
      ..._entries.sublist(windowEnd),
    ];
    pool.shuffle(rng);
    final suffixLength = loadedLength - prefixLength;
    final newSuffix = pool.sublist(0, suffixLength.clamp(0, pool.length));
    final newTail = pool.sublist(suffixLength.clamp(0, pool.length));
    return QueueState._(
      [
        ..._entries.sublist(0, windowStart + prefixLength),
        ...newSuffix,
        ...newTail,
      ],
      windowStart: windowStart,
      windowEnd: windowStart + prefixLength + newSuffix.length,
      currentIndex: current,
      shuffle: shuffle,
      unshuffledRank: _unshuffledRank ?? _rankOf(_entries),
    );
  }

  /// Turns shuffle on by shuffling what has not played yet, or off by
  /// putting it back in the order it had before shuffle.
  QueueState toggleShuffle({math.Random? random}) => shuffle
      ? _unshuffleRemaining()._withoutUnshuffledRank().withShuffle(false)
      : withShuffle(true).shuffleRemaining(random: random);

  /// Rebuilds everything after the current entry in its pre-shuffle order:
  /// entries queued while shuffled play first, then the rest continue from
  /// the current entry's original position and wrap around to the start,
  /// and entries appended while shuffled play last.
  /// The prefix through the current entry and the window size stay fixed.
  QueueState _unshuffleRemaining() {
    final rank = _unshuffledRank;
    if (rank == null) return this;
    final loadedLength = windowEnd - windowStart;
    final current = currentIndex;
    final prefixLength = current == null ? 0 : current + 1;
    if (prefixLength > loadedLength) return this;
    final prefixEnd = windowStart + prefixLength;
    final pool = _entries.sublist(prefixEnd);
    final anchor = _rankOfLastRankedEntry(_entries.sublist(0, prefixEnd));
    int restoreGroup(int value) {
      if (value >= _appendedRankBase) return 2;
      return value > anchor ? 0 : 1;
    }

    int byRestoredOrder(QueueEntry a, QueueEntry b) {
      final rankA = rank[a.id]!;
      final rankB = rank[b.id]!;
      final group = restoreGroup(rankA).compareTo(restoreGroup(rankB));
      return group != 0 ? group : rankA.compareTo(rankB);
    }

    final ranked = pool.where((entry) => rank.containsKey(entry.id)).toList()
      ..sort(byRestoredOrder);
    final restored = [
      ...pool.where((entry) => !rank.containsKey(entry.id)),
      ...ranked,
    ];
    final suffixLength = (loadedLength - prefixLength).clamp(
      0,
      restored.length,
    );
    return QueueState._(
      [..._entries.sublist(0, prefixEnd), ...restored],
      windowStart: windowStart,
      windowEnd: prefixEnd + suffixLength,
      currentIndex: current,
      shuffle: shuffle,
      unshuffledRank: rank,
    );
  }

  int _rankOfLastRankedEntry(List<QueueEntry> prefix) {
    final rank = _unshuffledRank!;
    for (final entry in prefix.reversed) {
      final value = rank[entry.id];
      if (value != null && value < _appendedRankBase) return value;
    }
    return -1;
  }

  QueueState _withoutUnshuffledRank() => QueueState._(
    _entries,
    windowStart: windowStart,
    windowEnd: windowEnd,
    currentIndex: currentIndex,
    shuffle: shuffle,
  );

  /// Enables or disables the shuffle flag without reordering entries.
  /// Enabling alone does not shuffle; disabling preserves the current order.
  QueueState withShuffle(bool enabled) {
    if (enabled == shuffle) return this;
    return QueueState._(
      _entries,
      windowStart: windowStart,
      windowEnd: windowEnd,
      currentIndex: currentIndex,
      shuffle: enabled,
      unshuffledRank: _unshuffledRank,
    );
  }

  /// Loads up to 100 more entries from the tail into the window, retaining
  /// all ids and the current index.
  QueueState extend() {
    if (windowEnd >= _entries.length) return this;
    final end = math.min(_entries.length, windowEnd + _queueExtensionSize);
    return QueueState._(
      _entries,
      windowStart: windowStart,
      windowEnd: end,
      currentIndex: currentIndex,
      shuffle: shuffle,
      unshuffledRank: _unshuffledRank,
    );
  }

  /// Collapses the state to its loaded entries: the unloaded tail is
  /// discarded and the window restarts at zero with the same current entry.
  QueueState _collapsed() {
    if (windowStart == 0 && windowEnd == _entries.length) return this;
    final loaded = _entries.sublist(
      windowStart.clamp(0, _entries.length),
      windowEnd.clamp(0, _entries.length),
    );
    return QueueState._(
      loaded,
      windowStart: 0,
      windowEnd: loaded.length,
      currentIndex: currentIndex,
      shuffle: shuffle,
      unshuffledRank: _unshuffledRank,
    );
  }
}
