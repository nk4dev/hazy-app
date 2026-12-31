import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/profile.dart';
import '../auth/hazy_auth.dart';
import '../providers.dart';

const _activeProfileIdKey = 'hazy_active_profile_id';

/// Stores the currently selected profile ID (`null` means server default).
///
/// Watching this provider from `apiClientProvider` ensures switching profiles
/// refreshes every profile-scoped feature (`library`, `read_later`,
/// `collections`, `ask`) automatically.
final activeProfileIdProvider =
    NotifierProvider<ActiveProfileIdNotifier, String?>(
  ActiveProfileIdNotifier.new,
);

class ActiveProfileIdNotifier extends Notifier<String?> {
  @override
  String? build() {
    _load();
    return null;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(_activeProfileIdKey);
      if (stored != null && stored.isNotEmpty && stored != state) {
        state = stored;
      }
    } catch (_) {
      // Fall back to the server default profile.
    }
  }

  Future<void> setProfileId(String? profileId) async {
    final normalized =
        (profileId != null && profileId.isNotEmpty) ? profileId : null;
    state = normalized;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (normalized == null) {
        await prefs.remove(_activeProfileIdKey);
      } else {
        await prefs.setString(_activeProfileIdKey, normalized);
      }
    } catch (_) {
      // Ignore storage errors; keep the in-memory selection.
    }
  }
}

final profilesProvider =
    AsyncNotifierProvider<ProfilesNotifier, List<HazyProfile>>(
  ProfilesNotifier.new,
);

class ProfilesNotifier extends AsyncNotifier<List<HazyProfile>> {
  @override
  Future<List<HazyProfile>> build() async {
    if (!HazyAuthBridge.isSignedIn) return const [];
    final api = ref.read(apiClientProvider);
    final profiles = await api.listProfiles();

    // If a persisted profile ID no longer exists on the server, reset it.
    final activeId = ref.read(activeProfileIdProvider);
    if (activeId != null && profiles.every((p) => p.id != activeId)) {
      await ref.read(activeProfileIdProvider.notifier).setProfileId(null);
    }

    return profiles;
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(build);
  }

  Future<HazyProfile> create(String name) async {
    final api = ref.read(apiClientProvider);
    final created = await api.createProfile(name);
    final current = state.value ?? const [];
    state = AsyncValue.data([...current, created]);
    return created;
  }

  Future<void> delete(String id) async {
    final api = ref.read(apiClientProvider);
    await api.deleteProfile(id);
    final current = state.value;
    if (current != null) {
      state = AsyncValue.data(current.where((p) => p.id != id).toList());
    }
    if (ref.read(activeProfileIdProvider) == id) {
      await ref.read(activeProfileIdProvider.notifier).setProfileId(null);
    }
  }
}
