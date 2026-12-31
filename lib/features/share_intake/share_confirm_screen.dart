import 'package:flutter/material.dart'
    show Scaffold, AppBar, CircularProgressIndicator;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../core/api/api_exception.dart';
import '../../core/localization/app_strings.dart';
import '../library/library_providers.dart';
import '../notes/notes_providers.dart';
import 'share_intake_listener.dart';

enum _ShareSaveMode { link, note }

class ShareConfirmScreen extends ConsumerStatefulWidget {
  const ShareConfirmScreen({
    super.key,
    required this.sharedText,
    this.sharedUrl,
  });

  final String sharedText;
  final String? sharedUrl;

  @override
  ConsumerState<ShareConfirmScreen> createState() => _ShareConfirmScreenState();
}

class _ShareConfirmScreenState extends ConsumerState<ShareConfirmScreen> {
  late _ShareSaveMode _mode;
  late final TextEditingController _urlController;
  late final TextEditingController _titleController;
  late final TextEditingController _noteController;
  bool _isSaving = false;

  bool get _hasUrl => widget.sharedUrl != null && widget.sharedUrl!.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _mode = _hasUrl ? _ShareSaveMode.link : _ShareSaveMode.note;
    _urlController = TextEditingController(
      text: widget.sharedUrl ?? widget.sharedText,
    );
    _titleController = TextEditingController();
    _noteController = TextEditingController(text: widget.sharedText);
  }

  @override
  void dispose() {
    _urlController.dispose();
    _titleController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(_mode == _ShareSaveMode.note ? '/notes' : '/library');
    }
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      if (_mode == _ShareSaveMode.note) {
        await ref.read(notesProvider.notifier).createLocal(
              title: _titleController.text,
              plainText: _noteController.text,
            );
        if (mounted) _close();
      } else {
        await ref.read(libraryProvider.notifier).save(_urlController.text.trim());
        if (mounted) _close();
      }
    } on ApiException catch (e) {
      setState(() => _isSaving = false);
      if (mounted) {
        ShadToaster.of(context).show(
          ShadToast.destructive(description: Text(e.message)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final s = AppStrings.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(s.saveToHazy)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: _mode == _ShareSaveMode.link
                      ? ShadButton(
                          onPressed: () {},
                          leading: const Icon(LucideIcons.bookmark, size: 16),
                          child: Text(s.saveAsLink),
                        )
                      : ShadButton.outline(
                          onPressed: () =>
                              setState(() => _mode = _ShareSaveMode.link),
                          leading: const Icon(LucideIcons.bookmark, size: 16),
                          child: Text(s.saveAsLink),
                        ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _mode == _ShareSaveMode.note
                      ? ShadButton(
                          onPressed: () {},
                          leading: const Icon(LucideIcons.fileText, size: 16),
                          child: Text(s.saveAsNote),
                        )
                      : ShadButton.outline(
                          onPressed: () =>
                              setState(() => _mode = _ShareSaveMode.note),
                          leading: const Icon(LucideIcons.fileText, size: 16),
                          child: Text(s.saveAsNote),
                        ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (_mode == _ShareSaveMode.link) ...[
              Text(s.urlLabel, style: theme.textTheme.small),
              const SizedBox(height: 6),
              ShadInput(
                controller: _urlController,
                keyboardType: TextInputType.url,
              ),
            ] else ...[
              Text(s.titleFieldPlaceholder, style: theme.textTheme.small),
              const SizedBox(height: 6),
              ShadInput(
                controller: _titleController,
                placeholder: Text(s.titleFieldPlaceholder),
              ),
              const SizedBox(height: 12),
              Text(s.noteBodyLabel, style: theme.textTheme.small),
              const SizedBox(height: 6),
              Expanded(
                child: ShadTextarea(
                  controller: _noteController,
                  placeholder: Text(s.noteBodyPlaceholder),
                  minHeight: 160,
                  maxHeight: 600,
                ),
              ),
            ],
            const SizedBox(height: 16),
            ShadButton(
              width: double.infinity,
              onPressed: _isSaving ? null : _save,
              leading: _isSaving
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : null,
              child: Text(s.save),
            ),
          ],
        ),
      ),
    );
  }
}

/// Helper for constructing [ShareConfirmScreen] from `go_router` `extra`.
ShareConfirmScreen buildShareConfirmScreen(Object? extra) {
  if (extra is SharePayload) {
    return ShareConfirmScreen(
      sharedText: extra.rawText,
      sharedUrl: extra.url,
    );
  }
  final text = extra is String ? extra : '';
  return ShareConfirmScreen(
    sharedText: text,
    sharedUrl: ShareIntakeListener.extractUrl(text),
  );
}
