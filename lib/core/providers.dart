import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api/api_client.dart';
import 'auth/hazy_auth.dart';
import 'offline/offline_mode.dart';
import 'profile/profile_provider.dart';

final apiClientProvider = Provider<ApiClient>((ref) {
  final profileId = ref.watch(activeProfileIdProvider);
  return ApiClient(
    getToken: HazyAuthBridge.getToken,
    getProfileId: () => profileId,
    onConnectivityChanged: (isOnline) {
      ref.read(networkOfflineProvider.notifier).setOffline(!isOnline);
    },
  );
});
