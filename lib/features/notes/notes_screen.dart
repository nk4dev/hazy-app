import 'package:flutter/material.dart'
    show AppBar, ListView, RefreshIndicator, Scaffold, FloatingActionButton;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../core/localization/app_strings.dart';
import '../../models/note.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_view.dart';
import '../../widgets/loading_view.dart';
import 'notes_providers.dart';

class NotesScreen extends ConsumerWidget {
  const NotesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notesProvider);
    final isSyncing = ref.watch(noteSyncInProgressProvider);
    final s = AppStrings.of(context);
    final theme = ShadTheme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.notesTitle),
        actions: [
          ShadIconButton.ghost(
            icon: Icon(isSyncing ? LucideIcons.loader : LucideIcons.refreshCw),
            onPressed: isSyncing
                ? null
                : () => ref.read(notesProvider.notifier).syncInBackground(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push('/notes/new'),
        child: const Icon(LucideIcons.plus),
      ),
      body: switch (state) {
        AsyncData(:final value) => value.isEmpty
            ? EmptyState(
                icon: LucideIcons.fileText,
                title: s.emptyNotesTitle,
                subtitle: s.emptyNotesSubtitle,
                action: ShadButton(
                  onPressed: () => context.push('/notes/new'),
                  leading: const Icon(LucideIcons.plus),
                  child: Text(s.newNote),
                ),
              )
            : RefreshIndicator(
                onRefresh: () =>
                    ref.read(notesProvider.notifier).syncInBackground(),
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: value.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final note = value[index];
                    return _NoteCard(
                      note: note,
                      theme: theme,
                      s: s,
                      onTap: () => context.push('/notes/${note.id}'),
                    );
                  },
                ),
              ),
        AsyncError(:final error) => ErrorView(
            error: error,
            onRetry: () => ref.invalidate(notesProvider),
          ),
        _ => const LoadingView(),
      },
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    required this.note,
    required this.theme,
    required this.s,
    required this.onTap,
  });

  final HazyNote note;
  final ShadThemeData theme;
  final AppStrings s;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final preview = note.plainText.trim();
    final dateText =
        DateFormat.yMMMd(s.localeCode).add_Hm().format(note.updatedAt.toLocal());

    return GestureDetector(
      onTap: onTap,
      child: ShadCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    note.displayTitle,
                    style: theme.textTheme.large,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                if (note.isPendingSync)
                  ShadBadge.outline(
                    child: Text(s.pendingSync),
                  )
                else
                  ShadBadge.secondary(
                    child: Text(note.status == NoteStatus.done
                        ? s.noteStatusDone
                        : s.noteStatusDraft),
                  ),
              ],
            ),
            if (preview.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                preview,
                style: theme.textTheme.muted,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: 8),
            Text(
              dateText,
              style: theme.textTheme.small.copyWith(
                color: theme.colorScheme.mutedForeground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
