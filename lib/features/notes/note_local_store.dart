import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../models/note.dart';

/// Persists notes and pending offline mutations locally in [SharedPreferences].
class NoteLocalStore {
  static const _storageKey = 'hazy_notes_cache_v1';

  Future<List<HazyNote>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(HazyNote.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveAll(List<HazyNote> notes) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(notes.map((n) => n.toLocalJson()).toList());
    await prefs.setString(_storageKey, encoded);
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }
}

/// Abstract remote operations used by [NoteSyncService] so sync logic can be
/// unit-tested cleanly without a live network.
abstract class NoteRemoteApi {
  Future<List<HazyNote>> listNotes();
  Future<HazyNote> createNote({
    required String title,
    required List<NoteDeltaOp> body,
    required NoteStatus status,
    String? projectId,
    List<NoteTag>? tags,
  });
  Future<HazyNote> updateNote(
    String id, {
    String? title,
    List<NoteDeltaOp>? body,
    NoteStatus? status,
    List<NoteTag>? tags,
  });
  Future<void> deleteNote(String id);
}

/// Synchronizes local notes (including offline creates/updates/deletes) with
/// the Hazy Note server endpoints.
class NoteSyncService {
  const NoteSyncService({
    required this.store,
    required this.remote,
  });

  final NoteLocalStore store;
  final NoteRemoteApi remote;

  /// Pushes all pending local changes and then merges server state without
  /// clobbering any changes that failed to sync.
  Future<List<HazyNote>> sync() async {
    final working = List<HazyNote>.from(await store.loadAll());

    // 1. Push pending creates, updates, and deletes.
    for (var i = 0; i < working.length; i++) {
      final note = working[i];
      if (!note.isPendingSync) continue;

      try {
        switch (note.syncState) {
          case NoteSyncState.pendingCreate:
            final created = await remote.createNote(
              title: note.title,
              body: note.body,
              status: note.status,
              projectId: note.projectId,
              tags: note.tags,
            );
            working[i] = created.copyWith(
              syncState: NoteSyncState.synced,
              localId: note.localId ?? note.id,
              clearSyncError: true,
            );
            break;
          case NoteSyncState.pendingUpdate:
            if (note.isLocalOnly) {
              final created = await remote.createNote(
                title: note.title,
                body: note.body,
                status: note.status,
                projectId: note.projectId,
                tags: note.tags,
              );
              working[i] = created.copyWith(
                syncState: NoteSyncState.synced,
                localId: note.localId ?? note.id,
                clearSyncError: true,
              );
            } else {
              final updated = await remote.updateNote(
                note.id,
                title: note.title,
                body: note.body,
                status: note.status,
                tags: note.tags,
              );
              working[i] = updated.copyWith(
                syncState: NoteSyncState.synced,
                clearSyncError: true,
              );
            }
            break;
          case NoteSyncState.pendingDelete:
            if (!note.isLocalOnly) {
              await remote.deleteNote(note.id);
            }
            working.removeAt(i);
            i--;
            break;
          case NoteSyncState.synced:
            break;
        }
      } catch (e) {
        working[i] = note.copyWith(lastSyncError: e.toString());
      }
    }

    // 2. Pull latest server list and merge while preserving pending local rows.
    final pendingById = <String, HazyNote>{
      for (final n in working)
        if (n.isPendingSync) n.id: n,
    };

    try {
      final serverNotes = await remote.listNotes();
      final merged = <HazyNote>[];
      final seenIds = <String>{};

      for (final remoteNote in serverNotes) {
        seenIds.add(remoteNote.id);
        final pending = pendingById[remoteNote.id];
        if (pending != null) {
          merged.add(pending);
        } else {
          merged.add(remoteNote.copyWith(
            syncState: NoteSyncState.synced,
            clearSyncError: true,
          ));
        }
      }

      for (final pending in pendingById.values) {
        if (!seenIds.contains(pending.id)) {
          merged.add(pending);
        }
      }

      merged.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      await store.saveAll(merged);
      return merged;
    } catch (_) {
      // Offline or server error — keep pushed progress + pending local rows.
      working.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      await store.saveAll(working);
      return working;
    }
  }
}
