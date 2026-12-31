import 'package:flutter/material.dart' show AppBar, Scaffold;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../core/auth/hazy_auth.dart';
import '../../core/config/app_config.dart';
import '../../core/localization/app_strings.dart';
import '../../core/providers.dart';

/// Connects the mobile client to Hazy using the Connect with Hazy PKCE S256
/// flow (`docs/hazy-info.md` §2), with a manual `hz_...` token fallback for
/// development and devices where a loopback browser callback is inconvenient.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _tokenController = TextEditingController();
  bool _isConnecting = false;
  bool _isSavingToken = false;
  String? _error;

  @override
  void dispose() {
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _connectWithBrowser() async {
    setState(() {
      _isConnecting = true;
      _error = null;
    });
    final api = ref.read(apiClientProvider);
    final s = AppStrings.of(context);
    try {
      await HazyAuthBridge.connectWithBrowser(
        exchangeCode: ({
          required code,
          required codeVerifier,
          required redirectUri,
        }) =>
            api.exchangeConnectCode(
          code: code,
          codeVerifier: codeVerifier,
          redirectUri: redirectUri,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '${s.connectFailed}\n$e');
    } finally {
      if (mounted) {
        setState(() => _isConnecting = false);
      }
    }
  }

  Future<void> _cancelConnect() async {
    await HazyAuthBridge.cancelPendingConnect();
    if (mounted) {
      setState(() => _isConnecting = false);
    }
  }

  Future<void> _submitToken() async {
    final s = AppStrings.of(context);
    final token = _tokenController.text.trim();
    if (token.isEmpty) {
      setState(() => _error = s.invalidTokenError);
      return;
    }

    setState(() {
      _isSavingToken = true;
      _error = null;
    });
    try {
      await HazyAuthBridge.setToken(token, clientName: 'API token');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '${s.connectFailed}\n$e');
    } finally {
      if (mounted) {
        setState(() => _isSavingToken = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final s = AppStrings.of(context);
    final busy = _isConnecting || _isSavingToken;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.signInToHazy),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    LucideIcons.link2,
                    size: 40,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    s.signInToHazy,
                    style: theme.textTheme.h3,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    s.connectSubtitle,
                    style: theme.textTheme.muted,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  ShadButton(
                    onPressed: busy ? null : _connectWithBrowser,
                    leading: const Icon(LucideIcons.externalLink),
                    child: Text(
                      _isConnecting
                          ? s.connectingWaitingForBrowser
                          : s.connectWithHazy,
                    ),
                  ),
                  if (_isConnecting) ...[
                    const SizedBox(height: 8),
                    ShadButton.outline(
                      onPressed: _cancelConnect,
                      child: Text(s.cancelConnection),
                    ),
                  ],
                  const SizedBox(height: 24),
                  const ShadSeparator.horizontal(),
                  const SizedBox(height: 20),
                  Text(s.orPasteToken, style: theme.textTheme.small),
                  const SizedBox(height: 8),
                  ShadInput(
                    controller: _tokenController,
                    placeholder: Text(s.apiTokenPlaceholder),
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    onSubmitted: (_) {
                      if (!busy) _submitToken();
                    },
                  ),
                  const SizedBox(height: 12),
                  ShadButton.outline(
                    onPressed: busy ? null : _submitToken,
                    leading: const Icon(LucideIcons.keyRound),
                    child: Text(s.connectWithToken),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _error!,
                      style: theme.textTheme.small.copyWith(
                        color: theme.colorScheme.destructive,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  Text(
                    AppConfig.normalizedApiBaseUrl,
                    style: theme.textTheme.muted,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
