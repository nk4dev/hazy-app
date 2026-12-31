import 'package:flutter/material.dart'
    show
        CircularProgressIndicator,
        DismissDirection,
        Dismissible,
        GridView,
        ListView,
        RefreshIndicator,
        Scaffold,
        SliverGridDelegateWithFixedCrossAxisCount,
        TextField,
        InputDecoration,
        InputBorder;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../core/localization/app_strings.dart';
import '../../core/theme/nocturne_theme.dart';
import '../../models/saved_url.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_view.dart';
import '../../widgets/hz_components.dart';
import '../../widgets/loading_view.dart';
import '../../widgets/saved_url_card.dart';
import 'library_providers.dart';
import 'save_url_dialog.dart';

/// Library screen redesigned after `docs/hazy-ui.md` §7.2 and the web mobile
/// reference screenshot: heading + item count + list/grid toggle + search bar +
/// 2-column grid (default) or list rows.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  bool _isGrid = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >
        _scrollController.position.maxScrollExtent - 200) {
      ref.read(libraryProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  List<SavedUrl> _filterItems(List<SavedUrl> items) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return items;

    if (q.startsWith('domain:')) {
      final needle = q.substring(7).trim();
      return items
          .where((i) => (i.domain ?? '').toLowerCase().contains(needle))
          .toList();
    }
    if (q.startsWith('tag:')) {
      final needle = q.substring(4).trim();
      return items
          .where((i) => i.tags.any((t) => t.toLowerCase().contains(needle)))
          .toList();
    }

    return items.where((i) {
      return i.displayTitle.toLowerCase().contains(q) ||
          (i.domain ?? '').toLowerCase().contains(q) ||
          (i.description ?? '').toLowerCase().contains(q) ||
          i.tags.any((t) => t.toLowerCase().contains(q));
    }).toList();
  }

  Future<bool?> _confirmDelete(BuildContext context) {
    final s = AppStrings.of(context);
    return showShadDialog<bool>(
      context: context,
      builder: (context) => ShadDialog.alert(
        title: Text(s.deleteItemConfirmTitle),
        actions: [
          ShadButton.outline(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(s.cancel),
          ),
          ShadButton.destructive(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(s.delete),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(libraryProvider);
    final s = AppStrings.of(context);
    final allItems = state.value?.items ?? const <SavedUrl>[];
    final visibleItems = _filterItems(allItems);

    return Scaffold(
      backgroundColor: HzColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header row: Title + count | list/grid toggle
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.libraryTitle,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w500,
                            letterSpacing: -0.3,
                            color: HzColors.foreground,
                            fontFamilyFallback: HzColors.jaFontFallback,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          s.itemsCount(visibleItems.length),
                          style: const TextStyle(
                            fontSize: 12,
                            color: HzColors.mutedForeground,
                            fontFamilyFallback: HzColors.jaFontFallback,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: HzColors.secondary.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: HzColors.borderSubtle),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _ViewToggleButton(
                          icon: LucideIcons.list,
                          selected: !_isGrid,
                          onTap: () => setState(() => _isGrid = false),
                        ),
                        const SizedBox(width: 2),
                        _ViewToggleButton(
                          icon: LucideIcons.layoutGrid,
                          selected: _isGrid,
                          onTap: () => setState(() => _isGrid = true),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Search bar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: HzSurface(
                borderRadius: 14,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: SizedBox(
                  height: 44,
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.search,
                        size: 17,
                        color: HzColors.mutedForeground,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          onChanged: (v) => setState(() => _query = v),
                          style: const TextStyle(
                            fontSize: 15,
                            color: HzColors.foreground,
                            fontFamilyFallback: HzColors.jaFontFallback,
                          ),
                          decoration: InputDecoration(
                            isCollapsed: true,
                            border: InputBorder.none,
                            hintText: s.searchPlaceholder,
                            hintStyle: const TextStyle(
                              fontSize: 15,
                              color: HzColors.mutedForeground,
                              fontFamilyFallback: HzColors.jaFontFallback,
                            ),
                          ),
                        ),
                      ),
                      if (_query.isNotEmpty)
                        GestureDetector(
                          onTap: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                          child: const Icon(
                            LucideIcons.x,
                            size: 16,
                            color: HzColors.mutedForeground,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),

            // Content
            Expanded(
              child: switch (state) {
                AsyncData(:final value) => visibleItems.isEmpty
                    ? EmptyState(
                        icon: LucideIcons.inbox,
                        title: _query.isEmpty
                            ? s.emptyLibraryTitle
                            : s.noResults,
                        subtitle:
                            _query.isEmpty ? s.emptyLibrarySubtitle : null,
                        action: _query.isEmpty
                            ? ShadButton(
                                onPressed: () => showSaveUrlDialog(context, ref),
                                leading: const Icon(LucideIcons.plus),
                                child: Text(s.saveALink),
                              )
                            : null,
                      )
                    : RefreshIndicator(
                        color: HzColors.primary,
                        backgroundColor: HzColors.card,
                        onRefresh: () =>
                            ref.read(libraryProvider.notifier).refresh(),
                        child: _isGrid
                            ? GridView.builder(
                                controller: _scrollController,
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  4,
                                  16,
                                  100,
                                ),
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                  childAspectRatio: 0.72,
                                ),
                                itemCount: visibleItems.length,
                                itemBuilder: (context, index) {
                                  final item = visibleItems[index];
                                  return SavedUrlGridCard(
                                    item: item,
                                    onTap: () => context
                                        .push('/library/item/${item.id}'),
                                  );
                                },
                              )
                            : ListView.builder(
                                controller: _scrollController,
                                padding: const EdgeInsets.only(
                                  top: 2,
                                  bottom: 100,
                                ),
                                itemCount: visibleItems.length +
                                    (_query.isEmpty && value.nextCursor != null
                                        ? 1
                                        : 0),
                                itemBuilder: (context, index) {
                                  if (index >= visibleItems.length) {
                                    return const Padding(
                                      padding:
                                          EdgeInsets.symmetric(vertical: 16),
                                      child: Center(
                                        child: CircularProgressIndicator(),
                                      ),
                                    );
                                  }
                                  final item = visibleItems[index];
                                  return Dismissible(
                                    key: ValueKey(item.id),
                                    direction: DismissDirection.endToStart,
                                    background: Container(
                                      color: HzColors.destructive,
                                      alignment: Alignment.centerRight,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                      ),
                                      child: const Icon(
                                        LucideIcons.trash2,
                                        color: HzColors.foreground,
                                      ),
                                    ),
                                    confirmDismiss: (_) =>
                                        _confirmDelete(context),
                                    onDismissed: (_) => ref
                                        .read(libraryProvider.notifier)
                                        .deleteItem(item.id),
                                    child: SavedUrlCard(
                                      item: item,
                                      onTap: () => context
                                          .push('/library/item/${item.id}'),
                                    ),
                                  );
                                },
                              ),
                      ),
                AsyncError(:final error) => ErrorView(
                    error: error,
                    onRetry: () => ref.read(libraryProvider.notifier).refresh(),
                  ),
                _ => const LoadingView(),
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ViewToggleButton extends StatelessWidget {
  const _ViewToggleButton({
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 30,
        decoration: BoxDecoration(
          color: selected ? HzColors.card : const Color(0x00000000),
          borderRadius: BorderRadius.circular(7),
          border: selected ? Border.all(color: HzColors.borderSubtle) : null,
        ),
        child: Icon(
          icon,
          size: 16,
          color: selected ? HzColors.foreground : HzColors.mutedForeground,
        ),
      ),
    );
  }
}
