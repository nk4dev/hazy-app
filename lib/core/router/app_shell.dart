import 'dart:ui';

import 'package:flutter/material.dart'
    show Scaffold, showModalBottomSheet, Divider;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../features/library/save_url_dialog.dart';
import '../../features/settings/settings_providers.dart';
import '../auth/hazy_auth.dart';
import '../localization/app_strings.dart';
import '../offline/offline_mode.dart';
import '../profile/profile_provider.dart';
import '../theme/nocturne_theme.dart';

/// 5-slot Nocturne bottom navigation bar matching `docs/hazy-ui.md` §6:
///   Library | Ask | (+) Save Link | Notes | Menu
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  Future<void> _openMenuSheet(BuildContext context, WidgetRef ref) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: HzColors.popover,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => const _MenuSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(userMeProvider);
    ref.watch(profilesProvider);

    final isOffline = ref.watch(isOfflineProvider);
    final s = AppStrings.of(context);
    final current = navigationShell.currentIndex;

    return Scaffold(
      backgroundColor: HzColors.background,
      extendBody: true,
      body: Column(
        children: [
          if (isOffline)
            SafeArea(
              bottom: false,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                color: HzColors.secondary,
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.wifiOff,
                      size: 14,
                      color: HzColors.foreground,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.offlineBanner,
                        style: const TextStyle(
                          fontSize: 12,
                          color: HzColors.foreground,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(child: navigationShell),
        ],
      ),
      bottomNavigationBar: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            decoration: BoxDecoration(
              color: HzColors.background.withValues(alpha: 0.90),
              border: Border(
                top: BorderSide(
                  color: HzColors.border.withValues(alpha: 0.7),
                  width: 1,
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                height: 64,
                child: Row(
                  children: [
                    _NavItem(
                      icon: LucideIcons.library,
                      label: s.navLibrary,
                      active: current == 0,
                      onTap: () => navigationShell.goBranch(
                        0,
                        initialLocation: current == 0,
                      ),
                    ),
                    _NavItem(
                      icon: LucideIcons.sparkle,
                      label: s.navAsk,
                      active: current == 1,
                      onTap: () => navigationShell.goBranch(
                        1,
                        initialLocation: current == 1,
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: _CenterAddButton(
                          onTap: () => showSaveUrlDialog(context, ref),
                        ),
                      ),
                    ),
                    _NavItem(
                      icon: LucideIcons.fileText,
                      label: s.navNotes,
                      active: current == 2,
                      onTap: () => navigationShell.goBranch(
                        2,
                        initialLocation: current == 2,
                      ),
                    ),
                    _NavItem(
                      icon: LucideIcons.menu,
                      label: s.navMenu,
                      active: false,
                      onTap: () => _openMenuSheet(context, ref),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 56,
              height: 32,
              decoration: BoxDecoration(
                color: active
                    ? HzColors.primary.withValues(alpha: 0.15)
                    : const Color(0x00000000),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Icon(
                icon,
                size: 20,
                color: active ? HzColors.primary : HzColors.mutedForeground,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w400,
                color: active ? HzColors.foreground : HzColors.mutedForeground,
                fontFamilyFallback: HzColors.jaFontFallback,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CenterAddButton extends StatefulWidget {
  const _CenterAddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_CenterAddButton> createState() => _CenterAddButtonState();
}

class _CenterAddButtonState extends State<_CenterAddButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.90 : 1.0,
        duration: const Duration(milliseconds: 120),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: HzColors.primary,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: HzColors.primary.withValues(alpha: 0.25),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Icon(
            LucideIcons.plus,
            size: 24,
            color: HzColors.primaryForeground,
          ),
        ),
      ),
    );
  }
}

class _MenuSheet extends ConsumerWidget {
  const _MenuSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final profilesAsync = ref.watch(profilesProvider);
    final activeProfileId = ref.watch(activeProfileIdProvider);
    final meAsync = ref.watch(userMeProvider);
    final isOffline = ref.watch(offlineModeProvider);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: HzColors.border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _MenuRow(
              icon: LucideIcons.layers,
              label: s.collectionsTitle,
              onTap: () {
                Navigator.of(context).pop();
                context.push('/library/collections');
              },
            ),
            _MenuRow(
              icon: LucideIcons.settings,
              label: s.settingsTitle,
              onTap: () {
                Navigator.of(context).pop();
                context.push('/settings');
              },
            ),
            _MenuRow(
              icon: isOffline ? LucideIcons.wifiOff : LucideIcons.wifi,
              label: '${s.offlineMode}: ${isOffline ? "ON" : "OFF"}',
              onTap: () => ref
                  .read(offlineModeProvider.notifier)
                  .setEnabled(!isOffline),
            ),
            const Divider(color: HzColors.borderSubtle, height: 20),
            if (profilesAsync is AsyncData && profilesAsync.value!.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Text(
                  s.profilesSection,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: HzColors.mutedForeground,
                  ),
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in profilesAsync.value!)
                    _ProfileChip(
                      label: p.name,
                      selected: p.id == activeProfileId,
                      onTap: () {
                        ref
                            .read(activeProfileIdProvider.notifier)
                            .setProfileId(p.id);
                      },
                    ),
                ],
              ),
              const Divider(color: HzColors.borderSubtle, height: 24),
            ],
            if (meAsync case AsyncData(:final value))
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.circleUser,
                      size: 22,
                      color: HzColors.mutedForeground,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        value.displayName ?? value.email ?? s.signedInFallback,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          color: HzColors.foreground,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            _MenuRow(
              icon: LucideIcons.logOut,
              label: s.signOut,
              destructive: true,
              showChevron: false,
              onTap: () async {
                Navigator.of(context).pop();
                await ref
                    .read(activeProfileIdProvider.notifier)
                    .setProfileId(null);
                ref.invalidate(profilesProvider);
                await HazyAuthBridge.signOut();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
    this.showChevron = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final color = destructive ? HzColors.destructive : HzColors.foreground;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: 52,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    color: color,
                    fontFamilyFallback: HzColors.jaFontFallback,
                  ),
                ),
              ),
              if (showChevron)
                const Icon(
                  LucideIcons.chevronRight,
                  size: 18,
                  color: HzColors.mutedForeground,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileChip extends StatelessWidget {
  const _ProfileChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? HzColors.primary.withValues(alpha: 0.12)
              : HzColors.secondary,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? HzColors.primary.withValues(alpha: 0.5)
                : HzColors.borderSubtle,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[
              const Icon(LucideIcons.check, size: 13, color: HzColors.primary),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                color: selected ? HzColors.primary : HzColors.foreground,
                fontFamilyFallback: HzColors.jaFontFallback,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
