import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hazy_mobile/features/notes/note_local_store.dart';
import 'package:hazy_mobile/models/note.dart';

class _FakeNoteRemote implements NoteRemoteApi {
  _FakeNoteRemote({this.shouldFail = false});

  bool shouldFail;
  final List<HazyNote> serverNotes = [];
  int _nextId = 1;

  void _checkFail() {
    if (shouldFail) throw Exception('offline');
  }

  @override
  Future<List<HazyNote>> listNotes() async {
    _checkFail();
    return List<HazyNote>.from(serverNotes);
  }

  @override
  Future<HazyNote> createNote({
    required String title,
    required List<NoteDeltaOp> body,
    required NoteStatus status,
    String? projectId,
    List<NoteTag>? tags,
  }) async {
    _checkFail();
    final now = DateTime.now().toUtc();
    final created = HazyNote(
      id: 'srv-${_nextId++}',
      title: title,
      projectId: projectId,
      status: status,
      tags: tags ?? const [],
      body: body,
      createdAt: now,
      updatedAt: now,
      syncState: NoteSyncState.synced,
    );
    serverNotes.add(created);
    return created;
  }

  @override
  Future<HazyNote> updateNote(
    String id, {
    String? title,
    List<NoteDeltaOp>? body,
    NoteStatus? status,
    List<NoteTag>? tags,
  }) async {
    _checkFail();
    final idx = serverNotes.indexWhere((n) => n.id == id);
    if (idx == -1) throw Exception('not found');
    final updated = serverNotes[idx].copyWith(
      title: title,
      body: body,
      status: status,
      tags: tags,
      updatedAt: DateTime.now().toUtc(),
      syncState: NoteSyncState.synced,
    );
    serverNotes[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteNote(String id) async {
    _checkFail();
    serverNotes.removeWhere((n) => n.id == id);
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Note delta/plainText conversion round-trips cleanly', () {
    final ops = HazyNote.plainTextToDelta('Hello\nWorld');
    expect(HazyNote.deltaToPlainText(ops), 'Hello\nWorld');
  });

  test('offline created note stays pending, then syncs when online', () async {
    final store = NoteLocalStore();
    final remote = _FakeNoteRemote(shouldFail: true);
    final service = NoteSyncService(store: store, remote: remote);

    final now = DateTime.now().toUtc();
    await store.saveAll([
      HazyNote(
        id: 'local-1',
        localId: 'local-1',
        title: 'Offline memo',
        status: NoteStatus.draft,
        tags: const [],
        body: HazyNote.plainTextToDelta('Saved while offline'),
        createdAt: now,
        updatedAt: now,
        syncState: NoteSyncState.pendingCreate,
      ),
    ]);

    final afterOffline = await service.sync();
    expect(afterOffline, hasLength(1));
    expect(afterOffline.first.isPendingSync, isTrue);
    expect(afterOffline.first.id, 'local-1');
    expect(remote.serverNotes, isEmpty);

    remote.shouldFail = false;
    final afterOnline = await service.sync();
    expect(afterOnline, hasLength(1));
    expect(afterOnline.first.isPendingSync, isFalse);
    expect(afterOnline.first.id, 'srv-1');
    expect(afterOnline.first.title, 'Offline memo');
    expect(remote.serverNotes, hasLength(1));
  });

  test('pending update and delete sync to server', () async {
    final store = NoteLocalStore();
    final remote = _FakeNoteRemote();
    final service = NoteSyncService(store: store, remote: remote);

    final now = DateTime.now().toUtc();
    remote.serverNotes.addAll([
      HazyNote(
        id: 'srv-1',
        title: 'Original',
        status: NoteStatus.draft,
        tags: const [],
        body: HazyNote.plainTextToDelta('body 1'),
        createdAt: now,
        updatedAt: now,
      ),
      HazyNote(
        id: 'srv-2',
        title: 'To delete',
        status: NoteStatus.done,
        tags: const [],
        body: HazyNote.plainTextToDelta('body 2'),
        createdAt: now,
        updatedAt: now,
      ),
    ]);

    await store.saveAll([
      remote.serverNotes[0].copyWith(
        title: 'Updated locally',
        syncState: NoteSyncState.pendingUpdate,
      ),
      remote.serverNotes[1].copyWith(
        syncState: NoteSyncState.pendingDelete,
      ),
    ]);

    final merged = await service.sync();
    expect(merged, hasLength(1));
    expect(merged.first.id, 'srv-1');
    expect(merged.first.title, 'Updated locally');
    expect(merged.first.syncState, NoteSyncState.synced);
    expect(remote.serverNotes, hasLength(1));
  });
}
