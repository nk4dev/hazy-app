import 'package:flutter/material.dart'
    show showModalBottomSheet, SelectableText, SingleChildScrollView;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../core/localization/app_strings.dart';
import 'loading_view.dart';

/// Displays an export preview sheet with format switching and clipboard copy.
Future<void> showExportSheet(
  BuildContext context, {
  required String title,
  required List<({String value, String label})> formats,
  required Future<String> Function(String format) load,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _ExportSheetContent(
      title: title,
      formats: formats,
      load: load,
    ),
  );
}

class _ExportSheetContent extends StatefulWidget {
  const _ExportSheetContent({
    required this.title,
    required this.formats,
    required this.load,
  });

  final String title;
  final List<({String value, String label})> formats;
  final Future<String> Function(String format) load;

  @override
  State<_ExportSheetContent> createState() => _ExportSheetContentState();
}

class _ExportSheetContentState extends State<_ExportSheetContent> {
  late String _format;
  Future<String>? _future;
  String? _loadedContent;
  bool _copied = false;

  @override
  void initState() {
    super.initState();
    _format = widget.formats.first.value;
    _reload();
  }

  void _reload() {
    _loadedContent = null;
    final fut = widget.load(_format);
    _future = fut;
    fut.then((content) {
      if (mounted && identical(_future, fut)) {
        setState(() => _loadedContent = content);
      }
    }).catchError((_) {});
  }

  Future<void> _copy() async {
    final content = _loadedContent;
    if (content == null || content.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: content));
    if (!mounted) return;
    setState(() => _copied = true);
    Future<void>.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final s = AppStrings.of(context);

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.72,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(widget.title, style: theme.textTheme.h4)),
                ShadButton.outline(
                  onPressed: _loadedContent == null ? null : _copy,
                  leading: Icon(
                    _copied ? LucideIcons.check : LucideIcons.copy,
                    size: 16,
                  ),
                  child: Text(_copied ? s.copiedToClipboard : s.copy),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in widget.formats)
                  f.value == _format
                      ? ShadButton(
                          onPressed: () {},
                          child: Text(f.label),
                        )
                      : ShadButton.outline(
                          onPressed: () {
                            setState(() {
                              _format = f.value;
                              _reload();
                            });
                          },
                          child: Text(f.label),
                        ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.muted,
                  borderRadius: theme.radius,
                ),
                child: FutureBuilder<String>(
                  future: _future,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const LoadingView();
                    }
                    if (snapshot.hasError) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              s.exportFailed,
                              style: theme.textTheme.small.copyWith(
                                color: theme.colorScheme.destructive,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ShadButton.outline(
                              onPressed: () => setState(_reload),
                              child: Text(s.retry),
                            ),
                          ],
                        ),
                      );
                    }
                    final text = snapshot.data ?? '';
                    return SingleChildScrollView(
                      child: SelectableText(
                        text,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
