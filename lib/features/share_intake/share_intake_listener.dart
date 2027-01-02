import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

import '../../core/auth/hazy_auth.dart';
import '../../core/router/app_router.dart';

/// Parsed payload received from the Android share sheet (`text/plain`).
class SharePayload {
  const SharePayload({required this.rawText, this.url});

  final String rawText;
  final String? url;

  bool get hasUrl => url != null && url!.isNotEmpty;
}

/// Catches URLs and plain text shared into Hazy from the Android share sheet
/// (see AndroidManifest's `SEND`/`text/plain` intent-filter) and routes to the
/// save-confirmation screen (save link to Library or save text to Hazy Note).
class ShareIntakeListener extends StatefulWidget {
  const ShareIntakeListener({super.key, required this.child});

  final Widget child;

  static SharePayload? _pendingPayload;

  /// True if a shared payload arrived while startup was still running.
  static bool get hasPendingPayload => _pendingPayload != null;

  /// Consumes any buffered payload received during startup.
  static SharePayload? takePendingPayload() {
    final payload = _pendingPayload;
    _pendingPayload = null;
    return payload;
  }

  /// Extracts a valid HTTP(S)/schemed URL from raw shared text (handles both
  /// bare URLs and browser share payloads like `"Title https://example.com"`).
  static String? extractUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final direct = Uri.tryParse(trimmed);
    if (direct != null &&
        direct.hasScheme &&
        direct.hasAuthority &&
        !trimmed.contains(RegExp(r'\s'))) {
      return trimmed;
    }

    final match = RegExp(r'https?://[^\s<>"{}|\\^`\[\]]+').firstMatch(trimmed);
    if (match == null) return null;
    final candidate = match.group(0)!;
    final parsed = Uri.tryParse(candidate);
    if (parsed != null && parsed.hasScheme && parsed.hasAuthority) {
      return candidate;
    }
    return null;
  }

  /// Builds a [SharePayload] for either a URL or plain text note.
  static SharePayload? parsePayload(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    return SharePayload(rawText: trimmed, url: extractUrl(trimmed));
  }

  /// Routes immediately if the app shell is ready, otherwise buffers payload.
  static void openOrQueue(SharePayload payload) {
    final loc = appRouter.routerDelegate.currentConfiguration.uri.path;
    final ready = HazyAuthBridge.isInitialized &&
        HazyAuthBridge.isSignedIn &&
        loc != '/splash';
    if (ready) {
      appRouter.push('/share-confirm', extra: payload);
    } else {
      _pendingPayload = payload;
    }
  }

  @override
  State<ShareIntakeListener> createState() => _ShareIntakeListenerState();
}

class _ShareIntakeListenerState extends State<ShareIntakeListener> {
  StreamSubscription<List<SharedMediaFile>>? _subscription;

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    if (!_supported) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ReceiveSharingIntent.instance.getInitialMedia().then(_handle);
      _subscription =
          ReceiveSharingIntent.instance.getMediaStream().listen(_handle);
    });
  }

  void _handle(List<SharedMediaFile> files) {
    if (files.isEmpty) return;
    final payload = ShareIntakeListener.parsePayload(files.first.path);
    if (payload == null) return;
    ReceiveSharingIntent.instance.reset();
    ShareIntakeListener.openOrQueue(payload);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
