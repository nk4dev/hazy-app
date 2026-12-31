import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/offline/offline_mode.dart';
import '../../core/profile/profile_provider.dart';
import '../../core/providers.dart';
import '../../models/collection.dart';

final collectionsProvider =
    AsyncNotifierProvider<CollectionsNotifier, List<Collection>>(
  CollectionsNotifier.new,
);

class CollectionsNotifier extends AsyncNotifier<List<Collection>> {
  static const _cacheNamespace = 'collections';

  Future<List<Collection>?> _readCache(String? profileId) async {
    final cached = await ref
        .read(offlineCacheStoreProvider)
        .readJson(_cacheNamespace, profileId: profileId);
    if (cached is! List<dynamic>) return null;
    return cached
        .whereType<Map<String, dynamic>>()
        .map(Collection.fromJson)
        .toList();
  }

  Future<void> _writeCache(List<Collection> items, String? profileId) {
    return ref.read(offlineCacheStoreProvider).writeJson(
      _cacheNamespace,
      items
          .map((c) => {
                'id': c.id,
                'name': c.name,
                'description': c.description,
                'color': c.color,
                'summary': c.summary,
                'summaryUpdatedAt': c.summaryUpdatedAt?.toUtc().toIso8601String(),
                'itemCount': c.itemCount,
                'previewImages': c.previewImages,
                'createdAt': c.createdAt.toUtc().toIso8601String(),
                'profileIds': c.profileIds,
              })
          .toList(),
      profileId: profileId,
    );
  }

  @override
  Future<List<Collection>> build() async {
    final api = ref.watch(apiClientProvider);
    final profileId = ref.read(activeProfileIdProvider);
    final offlineMode = ref.watch(offlineModeProvider);

    if (offlineMode) {
      return await _readCache(profileId) ?? const [];
    }

    try {
      final items = await api.listCollections();
      ref.read(networkOfflineProvider.notifier).setOffline(false);
      await _writeCache(items, profileId);
      return items;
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

  Future<Collection> create({
    required String name,
    String? description,
    String? color,
  }) async {
    final api = ref.read(apiClientProvider);
    final created = await api.createCollection(
      name: name,
      description: description,
      color: color,
    );
    final current = state.value ?? const [];
    state = AsyncValue.data([created, ...current]);
    return created;
  }

  Future<void> delete(String id) async {
    final api = ref.read(apiClientProvider);
    await api.deleteCollection(id);
    final current = state.value;
    if (current != null) {
      state = AsyncValue.data(current.where((c) => c.id != id).toList());
    }
  }
}

final collectionDetailProvider = AsyncNotifierProvider.family<
    CollectionDetailNotifier, CollectionDetail, String>(
  (id) => CollectionDetailNotifier(id),
);

class CollectionDetailNotifier extends AsyncNotifier<CollectionDetail> {
  CollectionDetailNotifier(this.collectionId);

  final String collectionId;

  @override
  Future<CollectionDetail> build() {
    final api = ref.watch(apiClientProvider);
    return api.getCollection(collectionId);
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(build);
  }

  Future<void> removeItem(String savedUrlId) async {
    final api = ref.read(apiClientProvider);
    await api.removeItemFromCollection(collectionId, savedUrlId);
    final current = state.value;
    if (current != null) {
      state = AsyncValue.data(
        CollectionDetail(
          id: current.id,
          name: current.name,
          description: current.description,
          color: current.color,
          summary: current.summary,
          summaryUpdatedAt: current.summaryUpdatedAt,
          items: current.items.where((i) => i.id != savedUrlId).toList(),
        ),
      );
    }
  }

  Future<void> rename({String? name, String? description, String? color}) async {
    final api = ref.read(apiClientProvider);
    await api.updateCollection(
      collectionId,
      name: name,
      description: description,
      color: color,
    );
    await refresh();
  }
}
