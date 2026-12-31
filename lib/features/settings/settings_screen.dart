import 'package:flutter/material.dart'
    show Scaffold, AppBar, ListView, ListTile, ThemeMode;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../core/auth/hazy_auth.dart';
import '../../core/localization/app_strings.dart';
import '../../core/offline/offline_mode.dart';
import '../../core/profile/profile_provider.dart';
import '../../core/theme/theme_mode_provider.dart';
import '../../models/user_me.dart';
import '../../widgets/error_view.dart';
import '../../widgets/loading_view.dart';
import '../notes/notes_providers.dart';
import 'settings_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(userMeProvider);
    final s = AppStrings.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(s.settingsTitle)),
      body: switch (state) {
        AsyncData(:final value) => _SettingsBody(me: value),
        AsyncError(:final error) => ErrorView(
            error: error,
            onRetry: () => ref.invalidate(userMeProvider),
          ),
        _ => const LoadingView(),
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title, {this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.small.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _SettingSwitchRow extends StatelessWidget {
  const _SettingSwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.p),
                Text(subtitle, style: theme.textTheme.muted),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ShadSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _ProfilesSection extends ConsumerWidget {
  const _ProfilesSection();

  Future<void> _showCreateDialog(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final s = AppStrings.of(context);
    final name = await showShadDialog<String>(
      context: context,
      builder: (dialogContext) => ShadDialog(
        title: Text(s.newProfile),
        actions: [
          ShadButton.outline(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(s.cancel),
          ),
          ShadButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: Text(s.create),
          ),
        ],
        child: ShadInput(
          controller: controller,
          placeholder: Text(s.profileNamePlaceholder),
          autofocus: true,
        ),
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    final created = await ref.read(profilesProvider.notifier).create(name);
    await ref.read(activeProfileIdProvider.notifier).setProfileId(created.id);
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    String id,
    String name,
  ) async {
    final s = AppStrings.of(context);
    final confirmed = await showShadDialog<bool>(
      context: context,
      builder: (dialogContext) => ShadDialog.alert(
        title: Text(s.deleteProfileConfirmTitle),
        description: Text(name),
        actions: [
          ShadButton.outline(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(s.cancel),
          ),
          ShadButton.destructive(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(s.delete),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(profilesProvider.notifier).delete(id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final theme = ShadTheme.of(context);
    final profilesState = ref.watch(profilesProvider);
    final activeId = ref.watch(activeProfileIdProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          s.profilesSection,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ShadIconButton.ghost(
                icon: const Icon(LucideIcons.refreshCw, size: 16),
                onPressed: () => ref.read(profilesProvider.notifier).refresh(),
              ),
              ShadButton.ghost(
                onPressed: () => _showCreateDialog(context, ref),
                leading: const Icon(LucideIcons.plus, size: 16),
                child: Text(s.newProfile),
              ),
            ],
          ),
        ),
        switch (profilesState) {
          AsyncData(:final value) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ShadRadioGroup<String>(
                    key: ValueKey(activeId ?? ''),
                    initialValue: activeId ?? '',
                    onChanged: (selected) {
                      if (selected == null) return;
                      ref.read(activeProfileIdProvider.notifier).setProfileId(
                            selected.isEmpty ? null : selected,
                          );
                    },
                    items: [
                      ShadRadio(value: '', label: Text(s.defaultProfile)),
                      for (final profile in value)
                        ShadRadio(
                          value: profile.id,
                          label: Text(profile.name),
                        ),
                    ],
                  ),
                  if (value.length > 1 && activeId != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: ShadButton.outline(
                        leading: const Icon(LucideIcons.trash2, size: 14),
                        onPressed: () {
                          final selected =
                              value.where((p) => p.id == activeId).firstOrNull;
                          if (selected == null) return;
                          _confirmDelete(
                            context,
                            ref,
                            selected.id,
                            selected.name,
                          );
                        },
                        child: Text(s.delete),
                      ),
                    ),
                ],
              ),
            ),
          AsyncError(:final error) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${s.couldNotLoadProfiles}\n$error',
                    style: theme.textTheme.muted,
                  ),
                  const SizedBox(height: 8),
                  ShadButton.outline(
                    onPressed: () =>
                        ref.read(profilesProvider.notifier).refresh(),
                    leading: const Icon(LucideIcons.refreshCw, size: 14),
                    child: Text(s.retry),
                  ),
                ],
              ),
            ),
          _ => const Padding(
              padding: EdgeInsets.all(16),
              child: LoadingView(),
            ),
        },
      ],
    );
  }
}

class _SettingsBody extends ConsumerWidget {
  const _SettingsBody({required this.me});

  final UserMe me;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = me.preferences;
    final notifier = ref.read(userMeProvider.notifier);
    final themeMode = ref.watch(themeModeProvider);
    final themeNotifier = ref.read(themeModeProvider.notifier);
    final s = AppStrings.of(context);

    return ListView(
      children: [
        ListTile(
          leading: const Icon(LucideIcons.circleUser),
          title: Text(me.displayName ?? me.email ?? s.signedInFallback),
          subtitle: me.email != null ? Text(me.email!) : null,
        ),
        const ShadSeparator.horizontal(),
        const _ProfilesSection(),
        const ShadSeparator.horizontal(),
        _SectionHeader(s.offlineSection),
        _SettingSwitchRow(
          title: s.offlineMode,
          subtitle: s.offlineModeSubtitle,
          value: ref.watch(offlineModeProvider),
          onChanged: (checked) async {
            await ref.read(offlineModeProvider.notifier).setEnabled(checked);
            if (!checked) {
              ref.read(networkOfflineProvider.notifier).setOffline(false);
              ref.read(notesProvider.notifier).syncInBackground();
            }
          },
        ),
        const ShadSeparator.horizontal(),
        _SectionHeader(s.appearanceSection),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ShadRadioGroup<ThemeMode>(
            key: ValueKey(themeMode),
            initialValue: themeMode,
            onChanged: (value) {
              if (value != null) themeNotifier.setThemeMode(value);
            },
            items: [
              ShadRadio(value: ThemeMode.system, label: Text(s.followSystem)),
              ShadRadio(value: ThemeMode.light, label: Text(s.light)),
              ShadRadio(value: ThemeMode.dark, label: Text(s.dark)),
            ],
          ),
        ),
        const ShadSeparator.horizontal(),
        _SectionHeader(s.languageSection),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ShadRadioGroup<InterfaceLocale>(
            key: ValueKey(prefs.interfaceLocale),
            initialValue: prefs.interfaceLocale,
            onChanged: (value) {
              if (value != null) notifier.updatePreferences(interfaceLocale: value);
            },
            // Language names are conventionally shown in their own
            // language regardless of the current UI language.
            items: const [
              ShadRadio(value: InterfaceLocale.en, label: Text('English')),
              ShadRadio(value: InterfaceLocale.ja, label: Text('日本語')),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _SettingSwitchRow(
          title: s.answerInSourceLanguage,
          subtitle: s.answerInSourceLanguageSubtitle,
          value: prefs.answerLanguageMode == AnswerLanguageMode.source,
          onChanged: (checked) => notifier.updatePreferences(
            answerLanguageMode:
                checked ? AnswerLanguageMode.source : AnswerLanguageMode.interface,
          ),
        ),
        const ShadSeparator.horizontal(),
        _SectionHeader(s.notificationsSection),
        _SettingSwitchRow(
          title: s.readLaterDigest,
          subtitle: s.notYetSent,
          value: prefs.notifyReadLaterDigest,
          onChanged: (checked) =>
              notifier.updatePreferences(notifyReadLaterDigest: checked),
        ),
        _SettingSwitchRow(
          title: s.weeklyStats,
          subtitle: s.notYetSent,
          value: prefs.notifyWeeklyStats,
          onChanged: (checked) =>
              notifier.updatePreferences(notifyWeeklyStats: checked),
        ),
        const ShadSeparator.horizontal(),
        Padding(
          padding: const EdgeInsets.all(16),
          child: ShadButton.outline(
            width: double.infinity,
            leading: const Icon(LucideIcons.logOut),
            onPressed: () async {
              await ref
                  .read(activeProfileIdProvider.notifier)
                  .setProfileId(null);
              ref.invalidate(profilesProvider);
              await HazyAuthBridge.signOut();
            },
            child: Text(s.signOut),
          ),
        ),
      ],
    );
  }
}
