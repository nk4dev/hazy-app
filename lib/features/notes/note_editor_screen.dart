import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart' show AppBar, Scaffold;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/localization/app_strings.dart';
import '../../core/providers.dart';
import '../../models/note.dart';
import '../../widgets/export_sheet.dart';
import '../../widgets/loading_view.dart';
import 'notes_providers.dart';

/// Note editor backed by a locally bundled React + Quill 2 editor
/// (`assets/note_editor/index.html`) so it works fully offline while matching
/// the `apps/hazy-note` authoring experience and Delta format.
class NoteEditorScreen extends ConsumerStatefulWidget {
  const NoteEditorScreen({super.key, required this.noteId});

  /// `'new'` creates a new local note that syncs in the background.
  final String noteId;

  @override
  ConsumerState<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends ConsumerState<NoteEditorScreen> {
  late final WebViewController _controller;

  String _title = '';
  String _plainText = '';
  List<NoteDeltaOp> _ops = const [];
  NoteStatus _status = NoteStatus.draft;
  HazyNote? _existing;

  bool _noteLoaded = false;
  bool _editorReady = false;
  bool _didPushInitialDoc = false;
  bool _saving = false;
  String? _lastTheme;
  Completer<void>? _snapshotCompleter;

  bool get _isNew => widget.noteId == 'new';

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'HazyNoteBridge',
        onMessageReceived: (message) => _handleEditorMessage(message.message),
      )
      ..loadFlutterAsset('assets/note_editor/index.html');
  }

  void _initFromList(List<HazyNote> notes) {
    if (_noteLoaded) return;
    _noteLoaded = true;
    if (_isNew) {
      _pushInitialDocIfReady();
      return;
    }
    for (final n in notes) {
      if (n.id == widget.noteId || n.localId == widget.noteId) {
        _existing = n;
        _title = n.title;
        _plainText = n.plainText;
        _ops = n.body;
        _status = n.status;
        break;
      }
    }
    _pushInitialDocIfReady();
  }

  void _handleEditorMessage(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final type = decoded['type'] as String?;

      if (type == 'ready') {
        if (mounted) {
          setState(() => _editorReady = true);
        } else {
          _editorReady = true;
        }
        _pushInitialDocIfReady();
        return;
      }

      if (type == 'change' || type == 'snapshot') {
        _title = decoded['title'] as String? ?? _title;
        _plainText = decoded['plainText'] as String? ?? _plainText;
        final rawOps = decoded['ops'];
        if (rawOps is List<dynamic>) {
          _ops = rawOps
              .whereType<Map<String, dynamic>>()
              .map(NoteDeltaOp.fromJson)
              .toList();
        }
        if (type == 'snapshot' &&
            _snapshotCompleter != null &&
            !_snapshotCompleter!.isCompleted) {
          _snapshotCompleter!.complete();
        }
      }
    } catch (_) {
      // Ignore malformed bridge messages.
    }
  }

  void _pushInitialDocIfReady() {
    if (!_editorReady || !_noteLoaded || _didPushInitialDoc || !mounted) return;
    _didPushInitialDoc = true;
    final brightness = ShadTheme.of(context).brightness;
    final themeName = brightness == Brightness.dark ? 'dark' : 'light';
    _lastTheme = themeName;
    final s = AppStrings.of(context);

    final payload = jsonEncode({
      'title': _title,
      'ops': _ops.map((op) => op.toJson()).toList(),
      'theme': themeName,
      'titlePlaceholder': s.titleFieldPlaceholder,
      'bodyPlaceholder': s.noteBodyPlaceholder,
    });
    _controller.runJavaScript('window.HazyNoteEditor?.init($payload);');
  }

  void _syncTheme(Brightness brightness) {
    final themeName = brightness == Brightness.dark ? 'dark' : 'light';
    if (_lastTheme == themeName) return;
    _lastTheme = themeName;
    final bgColor =
        brightness == Brightness.dark ? const Color(0xFF09090B) : const Color(0xFFFFFFFF);
    _controller.setBackgroundColor(bgColor);
    if (_editorReady) {
      _controller.runJavaScript('window.HazyNoteEditor?.setTheme("$themeName");');
    }
  }

  Future<void> _requestLatestSnapshot() async {
    if (!_editorReady) return;
    final completer = Completer<void>();
    _snapshotCompleter = completer;
    await _controller.runJavaScript('window.HazyNoteEditor?.requestSnapshot();');
    try {
      await completer.future.timeout(const Duration(milliseconds: 500));
    } catch (_) {
      // Proceed with the most recent debounced state.
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final s = AppStrings.of(context);
    final notifier = ref.read(notesProvider.notifier);

    try {
      await _requestLatestSnapshot();
      final bodyOps = _ops.isNotEmpty
          ? _ops
          : HazyNote.plainTextToDelta(_plainText);

      if (_existing == null) {
        final created = await notifier.createLocal(
          title: _title,
          plainText: _plainText,
          body: bodyOps,
          status: _status,
        );
        _existing = created;
      } else {
        final updated = await notifier.updateLocal(
          _existing!.id,
          title: _title,
          plainText: _plainText,
          body: bodyOps,
          status: _status,
        );
        _existing = updated;
      }

      if (_editorReady) {
        await _controller.runJavaScript('window.HazyNoteEditor?.markSaved();');
      }
      if (!mounted) return;
      ShadToaster.of(context).show(
        ShadToast(description: Text(s.savedLocallySyncing)),
      );
      context.pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final existing = _existing;
    if (existing == null) {
      context.pop();
      return;
    }
    final s = AppStrings.of(context);
    final confirmed = await showShadDialog<bool>(
      context: context,
      builder: (dialogContext) => ShadDialog.alert(
        title: Text(s.deleteNoteConfirmTitle),
        actions: [
          ShadButton.outline(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(s.cancel),
          ),
          ShadButton.destructive(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(s.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(notesProvider.notifier).deleteLocal(existing.id);
    if (mounted) context.pop();
  }

  Future<void> _exportNote() async {
    final existing = _existing;
    if (existing == null || existing.isLocalOnly) return;
    final api = ref.read(apiClientProvider);
    final s = AppStrings.of(context);
    await showExportSheet(
      context,
      title: s.exportTitle,
      formats: const [
        (value: 'memo', label: 'Memo'),
        (value: 'blog', label: 'Blog'),
        (value: 'bullets', label: 'Bullets'),
      ],
      load: (format) async {
        final draft = await api.exportNoteDraft(existing.id, format: format);
        return draft.content;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final notesAsync = ref.watch(notesProvider);
    if (notesAsync is AsyncData<List<HazyNote>>) {
      _initFromList(notesAsync.value);
    } else if (_isNew && !_noteLoaded) {
      _noteLoaded = true;
    }

    final theme = ShadTheme.of(context);
    _syncTheme(theme.brightness);
    final s = AppStrings.of(context);
    final canExport = _existing != null && !_existing!.isLocalOnly;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? s.newNote : s.editNote),
        actions: [
          ShadButton.ghost(
            onPressed: () {
              setState(() {
                _status = _status == NoteStatus.done
                    ? NoteStatus.draft
                    : NoteStatus.done;
              });
            },
            child: Text(
              _status == NoteStatus.done ? s.noteStatusDone : s.noteStatusDraft,
            ),
          ),
          if (canExport)
            ShadIconButton.ghost(
              icon: const Icon(LucideIcons.download),
              onPressed: _exportNote,
            ),
          if (!_isNew)
            ShadIconButton.ghost(
              icon: const Icon(LucideIcons.trash2),
              onPressed: _delete,
            ),
          ShadButton(
            onPressed: _saving ? null : _save,
            child: Text(s.save),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          if (_existing?.isPendingSync == true)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              color: theme.colorScheme.muted,
              child: Text(
                s.pendingSync,
                style: theme.textTheme.small.copyWith(
                  color: theme.colorScheme.mutedForeground,
                ),
              ),
            ),
          Expanded(
            child: _noteLoaded
                ? ColoredBox(
                    color: theme.brightness == Brightness.dark
                        ? const Color(0xFF09090B)
                        : const Color(0xFFFFFFFF),
                    child: Stack(
                      children: [
                        WebViewWidget(controller: _controller),
                        if (!_editorReady)
                          ColoredBox(
                            color: theme.brightness == Brightness.dark
                                ? const Color(0xFF09090B)
                                : const Color(0xFFFFFFFF),
                            child: const LoadingView(),
                          ),
                      ],
                    ),
                  )
                : const LoadingView(),
          ),
        ],
      ),
    );
  }
}
