import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/offline/offline_mode.dart';
import '../../core/providers.dart';
import '../../models/note.dart';
import 'note_local_store.dart';

class _ApiNoteRemote implements NoteRemoteApi {
  _ApiNoteRemote(this._api);

  final ApiClient _api;

  @override
  Future<List<HazyNote>> listNotes() => _api.listNotes();

  @override
  Future<HazyNote> createNote({
    required String title,
    required List<NoteDeltaOp> body,
    required NoteStatus status,
    String? projectId,
    List<NoteTag>? tags,
  }) {
    return _api.createNote(
      title: title,
      body: body,
      status: status,
      projectId: projectId,
      tags: tags,
    );
  }

  @override
  Future<HazyNote> updateNote(
    String id, {
    String? title,
    List<NoteDeltaOp>? body,
    NoteStatus? status,
    List<NoteTag>? tags,
  }) {
    return _api.updateNote(
      id,
      title: title,
      body: body,
      status: status,
      tags: tags,
    );
  }

  @override
  Future<void> deleteNote(String id) => _api.deleteNote(id);
}

final noteLocalStoreProvider = Provider<NoteLocalStore>((ref) {
  return NoteLocalStore();
});

final noteSyncInProgressProvider = NotifierProvider<NoteSyncFlagNotifier, bool>(
  NoteSyncFlagNotifier.new,
);

class NoteSyncFlagNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setSyncing(bool value) => state = value;
}

final notesProvider =
    AsyncNotifierProvider<NotesNotifier, List<HazyNote>>(NotesNotifier.new);

class NotesNotifier extends AsyncNotifier<List<HazyNote>> {
  bool _syncRunning = false;
  bool _syncQueued = false;

  @override
  Future<List<HazyNote>> build() async {
    // Watch offline transition: when connectivity recovers (true -> false),
    // automatically kick off a background sync for pending local notes.
    ref.listen<bool>(networkOfflineProvider, (previous, next) {
      if (previous == true && next == false) {
        unawaited(syncInBackground());
      }
    });
    final store = ref.watch(noteLocalStoreProvider);
    final cached = await store.loadAll();
    cached.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    // Kick off background sync without blocking the initial local render.
    unawaited(Future.microtask(syncInBackground));
    return _visibleNotes(cached);
  }

  List<HazyNote> _visibleNotes(List<HazyNote> all) =>
      all.where((n) => n.syncState != NoteSyncState.pendingDelete).toList();

  Future<void> syncInBackground() async {
    if (ref.read(offlineModeProvider)) {
      return;
    }
    if (_syncRunning) {
      _syncQueued = true;
      return;
    }
    _syncRunning = true;
    ref.read(noteSyncInProgressProvider.notifier).setSyncing(true);

    try {
      final service = NoteSyncService(
        store: ref.read(noteLocalStoreProvider),
        remote: _ApiNoteRemote(ref.read(apiClientProvider)),
      );
      final merged = await service.sync();
      state = AsyncValue.data(_visibleNotes(merged));
    } finally {
      _syncRunning = false;
      ref.read(noteSyncInProgressProvider.notifier).setSyncing(false);
      if (_syncQueued) {
        _syncQueued = false;
        unawaited(syncInBackground());
      }
    }
  }

  /// Creates a note locally first, shows it immediately, and triggers
  /// background server sync.
  Future<HazyNote> createLocal({
    required String title,
    String plainText = '',
    List<NoteDeltaOp>? body,
    NoteStatus status = NoteStatus.draft,
  }) async {
    final now = DateTime.now().toUtc();
    final localId = 'local-${now.microsecondsSinceEpoch}';
    final note = HazyNote(
      id: localId,
      localId: localId,
      title: title.trim(),
      status: status,
      tags: const [],
      body: body ?? HazyNote.plainTextToDelta(plainText),
      createdAt: now,
      updatedAt: now,
      syncState: NoteSyncState.pendingCreate,
    );

    final store = ref.read(noteLocalStoreProvider);
    final all = List<HazyNote>.from(await store.loadAll());
    all.insert(0, note);
    await store.saveAll(all);
    state = AsyncValue.data(_visibleNotes(all));

    unawaited(syncInBackground());
    return note;
  }

  /// Saves edits locally first and schedules a background sync.
  Future<HazyNote> updateLocal(
    String id, {
    required String title,
    String plainText = '',
    List<NoteDeltaOp>? body,
    required NoteStatus status,
  }) async {
    final now = DateTime.now().toUtc();
    final store = ref.read(noteLocalStoreProvider);
    final all = List<HazyNote>.from(await store.loadAll());
    final idx = all.indexWhere((n) => n.id == id || n.localId == id);
    if (idx == -1) {
      return createLocal(
        title: title,
        plainText: plainText,
        body: body,
        status: status,
      );
    }

    final existing = all[idx];
    final nextSyncState = existing.syncState == NoteSyncState.pendingCreate ||
            existing.isLocalOnly
        ? NoteSyncState.pendingCreate
        : NoteSyncState.pendingUpdate;

    final updated = existing.copyWith(
      title: title.trim(),
      body: body ?? HazyNote.plainTextToDelta(plainText),
      status: status,
      updatedAt: now,
      syncState: nextSyncState,
      clearSyncError: true,
    );
    all[idx] = updated;
    all.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    await store.saveAll(all);
    state = AsyncValue.data(_visibleNotes(all));

    unawaited(syncInBackground());
    return updated;
  }

  /// Marks a note as deleted locally and removes it from the server in the
  /// background.
  Future<void> deleteLocal(String id) async {
    final store = ref.read(noteLocalStoreProvider);
    final all = List<HazyNote>.from(await store.loadAll());
    final idx = all.indexWhere((n) => n.id == id || n.localId == id);
    if (idx == -1) return;

    final existing = all[idx];
    if (existing.isLocalOnly &&
        existing.syncState == NoteSyncState.pendingCreate) {
      all.removeAt(idx);
    } else {
      all[idx] = existing.copyWith(
        syncState: NoteSyncState.pendingDelete,
        updatedAt: DateTime.now().toUtc(),
      );
    }
    await store.saveAll(all);
    state = AsyncValue.data(_visibleNotes(all));

    unawaited(syncInBackground());
  }
}
