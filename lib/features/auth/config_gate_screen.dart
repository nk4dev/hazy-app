import 'package:flutter/material.dart' show Scaffold, SelectableText;
import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../core/config/app_config.dart';

/// Shown when [AppConfig.isConfigured] is false (for example if an empty
/// `--dart-define=HAZY_API_BASE_URL=` override was passed at build time).
class ConfigGateScreen extends StatelessWidget {
  const ConfigGateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  LucideIcons.settings2,
                  size: 40,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text("Hazy isn't configured yet", style: theme.textTheme.h3),
                const SizedBox(height: 12),
                Text(
                  'This build has an empty API or web app URL. Run the app with:',
                  style: theme.textTheme.p,
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.muted,
                    borderRadius: theme.radius,
                  ),
                  child: const SelectableText(
                    'flutter run \\\n'
                    '  --dart-define=HAZY_API_BASE_URL=https://api.hz.nknighta.me/v1 \\\n'
                    '  --dart-define=HAZY_WEB_APP_URL=https://hz.nknighta.me',
                    style: TextStyle(fontFamily: 'monospace', fontSize: 12),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Current API base URL: ${AppConfig.apiBaseUrl}',
                  style: theme.textTheme.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
