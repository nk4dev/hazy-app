/// Runtime configuration, supplied via `--dart-define` at build/run time.
///
/// Defaults point at the deployed Hazy production services documented in
/// `docs/hazy-info.md`. Override them for local development against
/// `apps/api` (`:8787`) and `apps/hazy` (`:3100`).
class AppConfig {
  const AppConfig._();

  /// Base URL for `/v1/**`, e.g. `https://api.hz.nknighta.me/v1` or
  /// `http://10.0.2.2:8787/v1` for the Android emulator against a local
  /// `apps/api` dev server.
  static const String apiBaseUrl = String.fromEnvironment(
    'HAZY_API_BASE_URL',
    defaultValue: 'https://api.hz.nknighta.me/v1',
  );

  /// Base URL for the Hazy web SPA (`apps/hazy`), used as the entry point
  /// for the Connect with Hazy (PKCE S256) approval flow:
  /// `{webAppUrl}/connector/add?...`.
  static const String webAppUrl = String.fromEnvironment(
    'HAZY_WEB_APP_URL',
    defaultValue: 'https://hz.nknighta.me',
  );

  /// Normalized API base URL with trailing slashes stripped.
  static String get normalizedApiBaseUrl =>
      apiBaseUrl.replaceAll(RegExp(r'/+$'), '');

  /// Normalized web SPA URL with trailing slashes stripped.
  static String get normalizedWebAppUrl =>
      webAppUrl.replaceAll(RegExp(r'/+$'), '');

  /// True when both service URLs are non-empty.
  static bool get isConfigured =>
      normalizedApiBaseUrl.isNotEmpty && normalizedWebAppUrl.isNotEmpty;
}
