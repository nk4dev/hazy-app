import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api_exception.dart';
import '../config/app_config.dart';

/// Result returned by `POST /v1/connect/token`.
class ConnectTokenResult {
  const ConnectTokenResult({
    required this.accessToken,
    required this.tokenType,
    required this.clientName,
  });

  factory ConnectTokenResult.fromJson(Map<String, dynamic> json) {
    return ConnectTokenResult(
      accessToken: json['accessToken'] as String,
      tokenType: json['tokenType'] as String? ?? 'Bearer',
      clientName: json['clientName'] as String? ?? 'Hazy Mobile',
    );
  }

  final String accessToken;
  final String tokenType;
  final String clientName;
}

/// PKCE S256 parameters for the Connect with Hazy authorization code flow.
class PkcePair {
  const PkcePair({
    required this.codeVerifier,
    required this.codeChallenge,
    required this.state,
  });

  final String codeVerifier;
  final String codeChallenge;
  final String state;

  static String _randomBase64Url(int byteLength, [Random? random]) {
    final rng = random ?? Random.secure();
    final bytes = List<int>.generate(byteLength, (_) => rng.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  /// Computes `base64url(sha256(verifier))` without `=` padding.
  static String challengeFor(String verifier) {
    final digest = sha256.convert(utf8.encode(verifier));
    return base64Url.encode(digest.bytes).replaceAll('=', '');
  }

  factory PkcePair.generate([Random? random]) {
    final verifier = _randomBase64Url(32, random);
    return PkcePair(
      codeVerifier: verifier,
      codeChallenge: challengeFor(verifier),
      state: _randomBase64Url(16, random),
    );
  }
}

/// Builds the Connect with Hazy browser approval URL.
Uri buildConnectAuthorizeUri({
  required String webAppUrl,
  required String clientName,
  required String redirectUri,
  required String codeChallenge,
  required String state,
}) {
  final base = webAppUrl.replaceAll(RegExp(r'/+$'), '');
  return Uri.parse('$base/connector/add').replace(
    queryParameters: {
      'client_name': clientName,
      'redirect_uri': redirectUri,
      'code_challenge': codeChallenge,
      'code_challenge_method': 'S256',
      'state': state,
    },
  );
}

/// Holds the active Connect with Hazy (`hz_...`) bearer token and notifies
/// `go_router` when auth state changes.
///
/// Replaces the previous Clerk-based `ClerkAuthBridge` per `docs/hazy-info.md`.
class HazyAuthBridge {
  HazyAuthBridge._();

  static const _tokenKey = 'hazy_api_token';
  static const _clientNameKey = 'hazy_client_name';
  static const defaultClientName = 'Hazy Mobile';

  static String? _token;
  static String? _clientName;
  static bool _initialized = false;
  static HttpServer? _activeCallbackServer;

  static final ValueNotifier<int> _tick = ValueNotifier(0);
  static Listenable get listenable => _tick;

  static bool get isInitialized => _initialized;
  static bool get isSignedIn => _token != null && _token!.isNotEmpty;
  static String? get clientName => _clientName;

  static void _notify() => _tick.value++;

  /// Loads any persisted API token from [SharedPreferences].
  static Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(_tokenKey)?.trim();
      _token = (stored != null && stored.isNotEmpty) ? stored : null;
      _clientName = prefs.getString(_clientNameKey);
    } catch (_) {
      _token = null;
      _clientName = null;
    } finally {
      _initialized = true;
      _notify();
    }
  }

  /// Persists [token] and marks the user as signed in.
  static Future<void> setToken(
    String token, {
    String clientName = defaultClientName,
  }) async {
    final trimmed = token.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Token must not be empty');
    }
    _token = trimmed;
    _clientName = clientName;
    _initialized = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, trimmed);
      await prefs.setString(_clientNameKey, clientName);
    } catch (_) {
      // Keep the in-memory session even if persistence fails.
    }
    _notify();
  }

  /// Clears the persisted token and signs out locally.
  static Future<void> signOut() async {
    await cancelPendingConnect();
    _token = null;
    _clientName = null;
    _initialized = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
      await prefs.remove(_clientNameKey);
    } catch (_) {
      // Ignore storage errors during sign-out.
    }
    _notify();
  }

  /// Returns the current bearer token for `ApiClient`, or `null` if signed out.
  static Future<String?> getToken() async => _token;

  /// Stops an in-flight loopback OAuth callback server if one is running.
  static Future<void> cancelPendingConnect() async {
    final server = _activeCallbackServer;
    _activeCallbackServer = null;
    if (server != null) {
      await server.close(force: true);
    }
  }

  /// Runs the Connect with Hazy PKCE S256 flow using a loopback HTTP callback
  /// (`http://127.0.0.1:<port>/callback`), which satisfies the backend rule in
  /// `docs/hazy-info.md` §2 (`https://` or loopback `http://`, no fragments).
  static Future<ConnectTokenResult> connectWithBrowser({
    required Future<ConnectTokenResult> Function({
      required String code,
      required String codeVerifier,
      required String redirectUri,
    }) exchangeCode,
    String clientName = defaultClientName,
    Duration timeout = const Duration(minutes: 5),
  }) async {
    await cancelPendingConnect();

    final pkce = PkcePair.generate();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _activeCallbackServer = server;
    final redirectUri = 'http://127.0.0.1:${server.port}/callback';
    final authorizeUri = buildConnectAuthorizeUri(
      webAppUrl: AppConfig.normalizedWebAppUrl,
      clientName: clientName,
      redirectUri: redirectUri,
      codeChallenge: pkce.codeChallenge,
      state: pkce.state,
    );

    final completer = Completer<String>();
    final sub = server.listen((request) async {
      if (request.uri.path != '/callback') {
        request.response
          ..statusCode = HttpStatus.notFound
          ..close();
        return;
      }

      final params = request.uri.queryParameters;
      final error = params['error'];
      final returnedState = params['state'];
      final code = params['code'];

      if (error != null) {
        await _respondHtml(
          request,
          statusCode: HttpStatus.badRequest,
          title: 'Connection cancelled',
          body: 'Authorization was declined ($error). You can close this tab and return to Hazy.',
        );
        if (!completer.isCompleted) {
          completer.completeError(
            StateError('Authorization failed: $error'),
          );
        }
        return;
      }

      if (returnedState != pkce.state || code == null || code.isEmpty) {
        await _respondHtml(
          request,
          statusCode: HttpStatus.badRequest,
          title: 'Invalid callback',
          body: 'The authorization response was invalid. Please try again from the Hazy app.',
        );
        if (!completer.isCompleted) {
          completer.completeError(
            StateError('Invalid OAuth callback (state mismatch or missing code).'),
          );
        }
        return;
      }

      await _respondHtml(
        request,
        statusCode: HttpStatus.ok,
        title: 'Connected to Hazy',
        body: 'Returning to the Hazy app…',
        autoReturnToApp: true,
      );
      if (!completer.isCompleted) {
        completer.complete(code);
      }
    });

    try {
      final launched = await launchUrl(
        authorizeUri,
        mode: LaunchMode.inAppBrowserView,
      );
      if (!launched) {
        final fallbackLaunched = await launchUrl(
          authorizeUri,
          mode: LaunchMode.externalApplication,
        );
        if (!fallbackLaunched) {
          throw StateError('Could not open browser for authorization.');
        }
      }

      final code = await completer.future.timeout(timeout);
      // Best-effort close if the browser opened in an in-app tab/Custom Tab.
      unawaited(closeInAppWebView().catchError((_) {}));
      await _waitForForeground();
      final result = await exchangeWithRetry(
        () => exchangeCode(
          code: code,
          codeVerifier: pkce.codeVerifier,
          redirectUri: redirectUri,
        ),
      );
      await setToken(result.accessToken, clientName: result.clientName);
      return result;
    } finally {
      await sub.cancel();
      if (identical(_activeCallbackServer, server)) {
        _activeCallbackServer = null;
      }
      await server.close(force: true);
    }
  }

  static Future<void> _respondHtml(
    HttpRequest request, {
    required int statusCode,
    required String title,
    required String body,
    bool autoReturnToApp = false,
  }) async {
    final safeTitle = const HtmlEscape().convert(title);
    final safeBody = const HtmlEscape().convert(body);
    const androidReturnIntent =
        'intent://return#Intent;scheme=hazymobile;package=me.nknighta.apps.hazy;end';
    const customSchemeUri = 'hazymobile://return';
    final returnHead = autoReturnToApp
        ? '<meta http-equiv="refresh" content="0;url=$customSchemeUri">'
        : '';
    final returnControls = autoReturnToApp
        ? '<p style="margin-top:20px"><a href="$androidReturnIntent" '
            'style="display:inline-block;padding:12px 20px;border-radius:8px;'
            'background:#6d28d9;color:#fff;text-decoration:none;font-weight:600">'
            'Open Hazy</a></p>'
            '<script>'
            'setTimeout(function(){'
            'try{window.location.replace("$androidReturnIntent");}catch(_){}'
            '},150);'
            'setTimeout(function(){'
            'try{window.close();}catch(_){}'
            '},600);'
            '</script>'
        : '';
    request.response
      ..statusCode = statusCode
      ..headers.contentType = ContentType.html
      ..write(
        '<!doctype html><html><head><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width,initial-scale=1">'
        '$returnHead'
        '<title>$safeTitle</title>'
        '<style>body{font-family:system-ui,sans-serif;max-width:460px;margin:15vh auto;padding:24px;text-align:center;color:#18181b}p{color:#52525b;line-height:1.5}</style>'
        '</head><body><h1>$safeTitle</h1><p>$safeBody</p>$returnControls</body></html>',
      );
    await request.response.close();
  }

  /// Waits until the app returns to [AppLifecycleState.resumed] so Android's
  /// background network/DNS restrictions are lifted before exchanging the code.
  static Future<void> _waitForForeground({
    Duration timeout = const Duration(seconds: 5),
    Duration settleDelay = const Duration(milliseconds: 250),
  }) async {
    WidgetsBinding binding;
    try {
      binding = WidgetsBinding.instance;
    } catch (_) {
      return;
    }
    final state = binding.lifecycleState;
    if (state == null || state == AppLifecycleState.resumed) {
      return;
    }
    final completer = Completer<void>();
    final observer = _ForegroundResumeObserver(completer);
    binding.addObserver(observer);
    try {
      await completer.future.timeout(timeout);
    } on TimeoutException {
      // Proceed and let exchangeWithRetry handle any transient network error.
    } finally {
      binding.removeObserver(observer);
    }
    await Future<void>.delayed(settleDelay);
  }

  @visibleForTesting
  static Future<ConnectTokenResult> exchangeWithRetry(
    Future<ConnectTokenResult> Function() run, {
    List<Duration> retryDelays = const [
      Duration(milliseconds: 350),
      Duration(milliseconds: 800),
      Duration(milliseconds: 1500),
    ],
  }) async {
    for (var attempt = 0; ; attempt++) {
      try {
        return await run();
      } catch (e) {
        final isTransientNetwork = e is SocketException ||
            (e is ApiException &&
                e.code == 'network_error' &&
                e.httpStatus == null &&
                !e.message.contains('Malformed'));
        if (!isTransientNetwork || attempt >= retryDelays.length) {
          rethrow;
        }
        await Future<void>.delayed(retryDelays[attempt]);
      }
    }
  }
}

class _ForegroundResumeObserver with WidgetsBindingObserver {
  _ForegroundResumeObserver(this._completer);

  final Completer<void> _completer;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_completer.isCompleted) {
      _completer.complete();
    }
  }
}
