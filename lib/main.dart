import 'dart:async';

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/widgets.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'core/auth/hazy_auth.dart';
import 'core/config/app_config.dart';
import 'core/localization/app_locale_provider.dart';
import 'core/localization/app_strings.dart';
import 'core/router/app_router.dart';
import 'core/theme/nocturne_theme.dart';
import 'features/auth/config_gate_screen.dart';
import 'features/share_intake/share_intake_listener.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: binding);
  try {
    await HazyAuthBridge.initialize().timeout(
      const Duration(milliseconds: 1500),
    );
  } catch (_) {
    // Proceed even if auth initialization times out or fails; SplashScreen
    // handles retry/timeout fallback.
  } finally {
    FlutterNativeSplash.remove();
  }
  // Defer locale data initialization until after the first frame renders.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(initializeDateFormatting('ja'));
  });
  runApp(const ProviderScope(child: HazyApp()));
}

class HazyApp extends ConsumerWidget {
  const HazyApp({super.key});

  Locale _flutterLocale(AppLocale locale) =>
      locale == AppLocale.ja ? const Locale('ja', 'JP') : const Locale('en', 'US');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(appLocaleProvider);
    final isJa = locale == AppLocale.ja;
    final nocturne = buildNocturneShadTheme(isJa: isJa);
    final flutterLocale = _flutterLocale(locale);

    if (!AppConfig.isConfigured) {
      return AppStringsScope(
        locale: locale,
        child: ShadApp(
          title: 'Hazy',
          locale: flutterLocale,
          supportedLocales: const [Locale('en', 'US'), Locale('ja', 'JP')],
          theme: nocturne,
          darkTheme: nocturne,
          themeMode: ThemeMode.dark,
          materialThemeBuilder: (context, theme) =>
              buildNocturneMaterialTheme(theme),
          debugShowCheckedModeBanner: false,
          home: const ConfigGateScreen(),
        ),
      );
    }

    return AppStringsScope(
      locale: locale,
      child: ShareIntakeListener(
        child: ShadApp.router(
          title: 'Hazy',
          locale: flutterLocale,
          supportedLocales: const [Locale('en', 'US'), Locale('ja', 'JP')],
          theme: nocturne,
          darkTheme: nocturne,
          themeMode: ThemeMode.dark,
          materialThemeBuilder: (context, theme) =>
              buildNocturneMaterialTheme(theme),
          debugShowCheckedModeBanner: false,
          routerConfig: appRouter,
        ),
      ),
    );
  }
}
