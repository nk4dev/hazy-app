import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/offline/offline_mode.dart';
import '../../core/profile/profile_provider.dart';
import '../../core/providers.dart';
import '../../models/saved_url.dart';

class LibraryState {
  const LibraryState({
    required this.items,
    required this.nextCursor,
    required this.sort,
    this.isLoadingMore = false,
  });

  final List<SavedUrl> items;
  final String? nextCursor;
  final String sort;
  final bool isLoadingMore;
}

final libraryProvider =
    AsyncNotifierProvider<LibraryNotifier, LibraryState>(LibraryNotifier.new);

class LibraryNotifier extends AsyncNotifier<LibraryState> {
  static const _cacheNamespace = 'library';

  Map<String, dynamic> _savedUrlToJson(SavedUrl i) => {
        'id': i.id,
        'url': i.url,
        'domain': i.domain,
        'title': i.title,
        'description': i.description,
        'faviconUrl': i.faviconUrl,
        'ogImageUrl': i.ogImageUrl,
        'summary': i.summary,
        'tags': i.tags,
        'contentLanguage': i.contentLanguage,
        'estimatedReadMinutes': i.estimatedReadMinutes,
        'fetchStatus': i.fetchStatus.name,
        'fetchError': i.fetchError,
        'createdAt': i.createdAt.toUtc().toIso8601String(),
        'updatedAt': i.updatedAt.toUtc().toIso8601String(),
        'readLaterStatus': i.readLaterStatus?.toJson(),
        'profileIds': i.profileIds,
      };

  Future<LibraryState?> _readCache(String? profileId) async {
    final cached = await ref
        .read(offlineCacheStoreProvider)
        .readJson(_cacheNamespace, profileId: profileId);
    if (cached is! Map<String, dynamic>) return null;
    final rawItems = cached['items'];
    if (rawItems is! List<dynamic>) return null;
    return LibraryState(
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(SavedUrl.fromJson)
          .toList(),
      nextCursor: cached['nextCursor'] as String?,
      sort: cached['sort'] as String? ?? 'newest',
    );
  }

  Future<void> _writeCache(LibraryState data, String? profileId) {
    return ref.read(offlineCacheStoreProvider).writeJson(
      _cacheNamespace,
      {
        'sort': data.sort,
        'nextCursor': data.nextCursor,
        'items': data.items.map(_savedUrlToJson).toList(),
      },
      profileId: profileId,
    );
  }

  @override
  Future<LibraryState> build() async {
    final api = ref.watch(apiClientProvider);
    final profileId = ref.read(activeProfileIdProvider);
    final offlineMode = ref.watch(offlineModeProvider);

    if (offlineMode) {
      final cached = await _readCache(profileId);
      if (cached != null) return cached;
      return const LibraryState(items: [], nextCursor: null, sort: 'newest');
    }

    try {
      final page = await api.listItems(sort: 'newest');
      ref.read(networkOfflineProvider.notifier).setOffline(false);
      final next = LibraryState(
        items: page.items,
        nextCursor: page.nextCursor,
        sort: 'newest',
      );
      await _writeCache(next, profileId);
      return next;
    } on ApiException catch (e) {
      if (e.code == 'network_error') {
        ref.read(networkOfflineProvider.notifier).setOffline(true);
        final cached = await _readCache(profileId);
        if (cached != null) return cached;
      }
      rethrow;
    }
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(build);
  }

  Future<void> setSort(String sort) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final api = ref.read(apiClientProvider);
      final page = await api.listItems(sort: sort);
      return LibraryState(
        items: page.items,
        nextCursor: page.nextCursor,
        sort: sort,
      );
    });
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || current.nextCursor == null || current.isLoadingMore) {
      return;
    }
    state = AsyncValue.data(
      LibraryState(
        items: current.items,
        nextCursor: current.nextCursor,
        sort: current.sort,
        isLoadingMore: true,
      ),
    );
    try {
      final api = ref.read(apiClientProvider);
      final page = await api.listItems(
        cursor: current.nextCursor,
        sort: current.sort,
      );
      state = AsyncValue.data(
        LibraryState(
          items: [...current.items, ...page.items],
          nextCursor: page.nextCursor,
          sort: current.sort,
        ),
      );
    } catch (_) {
      state = AsyncValue.data(
        LibraryState(
          items: current.items,
          nextCursor: current.nextCursor,
          sort: current.sort,
        ),
      );
      rethrow;
    }
  }

  /// Idempotent per the brief (§6): a 200 (already saved) or 201 (new) both
  /// just resolve to the current [SavedUrl].
  Future<SavedUrl> save(String url) async {
    final api = ref.read(apiClientProvider);
    final saved = await api.saveUrl(url);
    final current = state.value;
    if (current != null && current.items.every((i) => i.id != saved.id)) {
      state = AsyncValue.data(
        LibraryState(
          items: [saved, ...current.items],
          nextCursor: current.nextCursor,
          sort: current.sort,
        ),
      );
    }
    return saved;
  }

  Future<void> deleteItem(String id) async {
    final api = ref.read(apiClientProvider);
    await api.deleteItem(id);
    final current = state.value;
    if (current != null) {
      state = AsyncValue.data(
        LibraryState(
          items: current.items.where((i) => i.id != id).toList(),
          nextCursor: current.nextCursor,
          sort: current.sort,
        ),
      );
    }
  }
}
