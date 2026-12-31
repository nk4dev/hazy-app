import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

/// Nocturne design tokens from `docs/hazy-ui.md` (matches `apps/hazy`).
class HzColors {
  const HzColors._();

  static const background = Color(0xFF0F101A);
  static const foreground = Color(0xFFE9E9ED);
  static const card = Color(0xFF161826);
  static const popover = Color(0xFF1C1E2C);
  static const primary = Color(0xFF9184D9);
  static const primaryForeground = Color(0xFF161826);
  static const secondary = Color(0xFF232532);
  static const secondaryForeground = Color(0xFFE9E9ED);
  static const muted = Color(0xFF232532);
  static const mutedForeground = Color(0x8CE9E9ED); // 55%
  static const accent2 = Color(0xFFA7A1DB);
  static const destructive = Color(0xFFFF6467);
  static const border = Color(0x29E9E9ED); // 16%
  static const borderSubtle = Color(0x1AE9E9ED); // ~10%
  static const accent100 = Color(0xFFF5F4FF);
  static const accent800 = Color(0xFF423A6A);
  static const accent900 = Color(0xFF2B2741);

  static const jaFontFallback = [
    'Noto Sans CJK JP',
    'Noto Sans JP',
    'Hiragino Kaku Gothic ProN',
    'Hiragino Sans',
    'Yu Gothic',
    'sans-serif',
  ];
}

ShadThemeData buildNocturneShadTheme({required bool isJa}) {
  final scheme = ShadColorScheme(
    background: HzColors.background,
    foreground: HzColors.foreground,
    card: HzColors.card,
    cardForeground: HzColors.foreground,
    popover: HzColors.popover,
    popoverForeground: HzColors.foreground,
    primary: HzColors.primary,
    primaryForeground: HzColors.primaryForeground,
    secondary: HzColors.secondary,
    secondaryForeground: HzColors.secondaryForeground,
    muted: HzColors.muted,
    mutedForeground: HzColors.mutedForeground,
    accent: HzColors.secondary,
    accentForeground: HzColors.foreground,
    destructive: HzColors.destructive,
    destructiveForeground: HzColors.foreground,
    border: HzColors.border,
    input: HzColors.border,
    ring: HzColors.primary,
    selection: HzColors.primary.withValues(alpha: 0.35),
  );

  final base = ShadThemeData(
    brightness: Brightness.dark,
    colorScheme: scheme,
    radius: BorderRadius.circular(10),
    textTheme: isJa ? ShadTextTheme(family: 'Noto Sans CJK JP') : null,
  );

  if (!isJa) return base;
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      h1Large: base.textTheme.h1Large.copyWith(fontFamilyFallback: HzColors.jaFontFallback),
      h1: base.textTheme.h1.copyWith(fontFamilyFallback: HzColors.jaFontFallback),
      h2: base.textTheme.h2.copyWith(fontFamilyFallback: HzColors.jaFontFallback),
      h3: base.textTheme.h3.copyWith(fontFamilyFallback: HzColors.jaFontFallback),
      h4: base.textTheme.h4.copyWith(fontFamilyFallback: HzColors.jaFontFallback),
      p: base.textTheme.p.copyWith(fontFamilyFallback: HzColors.jaFontFallback),
      blockquote: base.textTheme.blockquote.copyWith(fontFamilyFallback: HzColors.jaFontFallback),
      table: base.textTheme.table.copyWith(fontFamilyFallback: HzColors.jaFontFallback),
      list: base.textTheme.list.copyWith(fontFamilyFallback: HzColors.jaFontFallback),
      lead: base.textTheme.lead.copyWith(fontFamilyFallback: HzColors.jaFontFallback),
      large: base.textTheme.large.copyWith(fontFamilyFallback: HzColors.jaFontFallback),
      small: base.textTheme.small.copyWith(fontFamilyFallback: HzColors.jaFontFallback),
      muted: base.textTheme.muted.copyWith(fontFamilyFallback: HzColors.jaFontFallback),
    ),
  );
}

ThemeData buildNocturneMaterialTheme(ThemeData base) {
  final textTheme = base.textTheme.apply(
    bodyColor: HzColors.foreground,
    displayColor: HzColors.foreground,
    fontFamilyFallback: HzColors.jaFontFallback,
  );
  return base.copyWith(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: HzColors.background,
    canvasColor: HzColors.background,
    cardColor: HzColors.card,
    dividerColor: HzColors.borderSubtle,
    textTheme: textTheme,
    colorScheme: const ColorScheme.dark(
      primary: HzColors.primary,
      onPrimary: HzColors.primaryForeground,
      secondary: HzColors.secondary,
      onSecondary: HzColors.secondaryForeground,
      surface: HzColors.card,
      onSurface: HzColors.foreground,
      error: HzColors.destructive,
      onError: HzColors.foreground,
      outline: HzColors.border,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: HzColors.background,
      foregroundColor: HzColors.foreground,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: HzColors.popover,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: HzColors.border),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: HzColors.popover,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
    ),
  );
}
