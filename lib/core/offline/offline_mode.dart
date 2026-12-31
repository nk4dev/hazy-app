import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _manualOfflineKey = 'hazy_manual_offline_mode';
const _cachePrefix = 'hazy_offline_cache_v1_';

/// Persisted toggle allowing the user to explicitly run Hazy in offline mode
/// (reads come from local cache, Notes save locally and wait to sync).
final offlineModeProvider = NotifierProvider<OfflineModeNotifier, bool>(
  OfflineModeNotifier.new,
);

class OfflineModeNotifier extends Notifier<bool> {
  @override
  bool build() {
    _load();
    return false;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = prefs.getBool(_manualOfflineKey) ?? false;
      if (value != state) {
        state = value;
      }
    } catch (_) {
      // Keep default false if storage fails.
    }
  }

  Future<void> setEnabled(bool enabled) async {
    state = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_manualOfflineKey, enabled);
    } catch (_) {
      // Keep in-memory state.
    }
  }
}

/// Tracks whether the app last hit a network failure while trying to reach the
/// server, so the shell can display a subtle offline banner automatically.
final networkOfflineProvider = NotifierProvider<NetworkOfflineNotifier, bool>(
  NetworkOfflineNotifier.new,
);

class NetworkOfflineNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setOffline(bool value) {
    if (state != value) {
      state = value;
    }
  }
}

/// Combined offline indicator: true when the user enabled offline mode OR the
/// last API call failed due to connectivity.
final isOfflineProvider = Provider<bool>((ref) {
  return ref.watch(offlineModeProvider) || ref.watch(networkOfflineProvider);
});

/// Lightweight JSON cache backed by [SharedPreferences] for offline reads.
class OfflineCacheStore {
  const OfflineCacheStore();

  String _key(String namespace, String? profileId) =>
      '$_cachePrefix${profileId ?? 'default'}_$namespace';

  Future<void> writeJson(
    String namespace,
    Object json, {
    String? profileId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key(namespace, profileId), jsonEncode(json));
    } catch (_) {
      // Best-effort cache write.
    }
  }

  Future<dynamic> readJson(String namespace, {String? profileId}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(namespace, profileId));
      if (raw == null || raw.isEmpty) return null;
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }
}

final offlineCacheStoreProvider = Provider<OfflineCacheStore>((ref) {
  return const OfflineCacheStore();
});
