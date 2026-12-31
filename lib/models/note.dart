import 'dart:convert';

/// Quill Delta operation matching `NoteDeltaOp` in `docs/hazy-info.md`.
class NoteDeltaOp {
  const NoteDeltaOp({
    this.insert,
    this.delete,
    this.retain,
    this.attributes,
  });

  factory NoteDeltaOp.fromJson(Map<String, dynamic> json) {
    return NoteDeltaOp(
      insert: json['insert'],
      delete: (json['delete'] as num?)?.toInt(),
      retain: json['retain'],
      attributes: json['attributes'] as Map<String, dynamic>?,
    );
  }

  final dynamic insert; // String | Map<String, dynamic>
  final int? delete;
  final dynamic retain; // int | Map<String, dynamic>
  final Map<String, dynamic>? attributes;

  Map<String, dynamic> toJson() => {
        if (insert != null) 'insert': insert,
        if (delete != null) 'delete': delete,
        if (retain != null) 'retain': retain,
        if (attributes != null) 'attributes': attributes,
      };
}

class NoteTag {
  const NoteTag({required this.label, this.tone = 'neutral'});

  factory NoteTag.fromJson(Map<String, dynamic> json) {
    return NoteTag(
      label: json['label'] as String? ?? '',
      tone: json['tone'] as String? ?? 'neutral',
    );
  }

  final String label;
  final String tone;

  Map<String, dynamic> toJson() => {'label': label, 'tone': tone};
}

enum NoteStatus {
  draft,
  done;

  static NoteStatus fromJson(String? value) =>
      value == 'done' ? NoteStatus.done : NoteStatus.draft;

  String toJson() => name;
}

/// Sync state for offline-first local storage and background server sync.
enum NoteSyncState {
  synced,
  pendingCreate,
  pendingUpdate,
  pendingDelete;

  static NoteSyncState fromJson(String? value) => NoteSyncState.values
      .firstWhere((e) => e.name == value, orElse: () => NoteSyncState.synced);
}

class HazyNote {
  const HazyNote({
    required this.id,
    required this.title,
    required this.status,
    required this.tags,
    required this.body,
    required this.createdAt,
    required this.updatedAt,
    this.projectId,
    this.syncState = NoteSyncState.synced,
    this.localId,
    this.lastSyncError,
  });

  factory HazyNote.fromJson(
    Map<String, dynamic> json, {
    NoteSyncState? syncStateOverride,
  }) {
    final now = DateTime.now().toUtc();
    DateTime parseDate(dynamic v) {
      if (v is String && v.isNotEmpty) {
        return DateTime.tryParse(v)?.toUtc() ?? now;
      }
      return now;
    }

    return HazyNote(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      projectId: json['projectId'] as String?,
      status: NoteStatus.fromJson(json['status'] as String?),
      tags: (json['tags'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(NoteTag.fromJson)
          .toList(),
      body: (json['body'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(NoteDeltaOp.fromJson)
          .toList(),
      createdAt: parseDate(json['createdAt']),
      updatedAt: parseDate(json['updatedAt']),
      syncState: syncStateOverride ??
          NoteSyncState.fromJson(json['syncState'] as String?),
      localId: json['localId'] as String?,
      lastSyncError: json['lastSyncError'] as String?,
    );
  }

  final String id;
  final String title;
  final String? projectId;
  final NoteStatus status;
  final List<NoteTag> tags;
  final List<NoteDeltaOp> body;
  final DateTime createdAt;
  final DateTime updatedAt;
  final NoteSyncState syncState;
  final String? localId;
  final String? lastSyncError;

  bool get isPendingSync => syncState != NoteSyncState.synced;
  bool get isLocalOnly => id.startsWith('local-');

  String get plainText => deltaToPlainText(body);

  String get displayTitle {
    if (title.trim().isNotEmpty) return title.trim();
    final firstLine = plainText.trim().split('\n').first.trim();
    return firstLine.isNotEmpty ? firstLine : 'Untitled note';
  }

  HazyNote copyWith({
    String? id,
    String? title,
    String? projectId,
    NoteStatus? status,
    List<NoteTag>? tags,
    List<NoteDeltaOp>? body,
    DateTime? createdAt,
    DateTime? updatedAt,
    NoteSyncState? syncState,
    String? localId,
    String? lastSyncError,
    bool clearSyncError = false,
  }) {
    return HazyNote(
      id: id ?? this.id,
      title: title ?? this.title,
      projectId: projectId ?? this.projectId,
      status: status ?? this.status,
      tags: tags ?? this.tags,
      body: body ?? this.body,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      syncState: syncState ?? this.syncState,
      localId: localId ?? this.localId,
      lastSyncError:
          clearSyncError ? null : (lastSyncError ?? this.lastSyncError),
    );
  }

  Map<String, dynamic> toLocalJson() => {
        'id': id,
        'title': title,
        if (projectId != null) 'projectId': projectId,
        'status': status.toJson(),
        'tags': tags.map((t) => t.toJson()).toList(),
        'body': body.map((op) => op.toJson()).toList(),
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'syncState': syncState.name,
        if (localId != null) 'localId': localId,
        if (lastSyncError != null) 'lastSyncError': lastSyncError,
      };

  static String deltaToPlainText(List<NoteDeltaOp> ops) {
    final buffer = StringBuffer();
    for (final op in ops) {
      if (op.insert is String) {
        buffer.write(op.insert as String);
      } else if (op.insert != null) {
        buffer.write(jsonEncode(op.insert));
      }
    }
    return buffer.toString().replaceAll(RegExp(r'\n$'), '');
  }

  static List<NoteDeltaOp> plainTextToDelta(String text) {
    final normalized = text.endsWith('\n') ? text : '$text\n';
    return [NoteDeltaOp(insert: normalized)];
  }
}

/// Response from `GET/POST /v1/note/export`.
class NoteExportDraft {
  const NoteExportDraft({
    required this.content,
    this.title,
    this.format,
    this.exportedTo,
  });

  factory NoteExportDraft.fromJson(Map<String, dynamic> json) {
    final content = (json['content'] ??
            json['draft'] ??
            json['markdown'] ??
            json['text'] ??
            '')
        .toString();
    return NoteExportDraft(
      content: content.isNotEmpty
          ? content
          : const JsonEncoder.withIndent('  ').convert(json),
      title: json['title'] as String?,
      format: json['format'] as String?,
      exportedTo: json['exportedTo'] as String?,
    );
  }

  final String content;
  final String? title;
  final String? format;
  final String? exportedTo;
}
