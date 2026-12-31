import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../core/theme/nocturne_theme.dart';

/// Matches `.hz-surface` in `docs/hazy-ui.md`:
/// `#161826` background + `1px` border ring + `radius 14`.
class HzSurface extends StatelessWidget {
  const HzSurface({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius = 14,
    this.borderColor,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;
  final Color? borderColor;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? HzColors.card,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: borderColor ?? HzColors.border),
      ),
      child: child,
    );
  }
}

/// Matches `.hz-eyebrow`: 10.5px medium uppercase label with wide tracking.
class HzEyebrow extends StatelessWidget {
  const HzEyebrow(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.84,
        color: color ?? HzColors.mutedForeground,
        fontFamilyFallback: HzColors.jaFontFallback,
      ),
    );
  }
}

/// Favicon badge with `#232532` base and `Globe` fallback.
class HzFavicon extends StatelessWidget {
  const HzFavicon({
    super.key,
    required this.faviconUrl,
    this.size = 32,
    this.iconSize = 16,
    this.borderRadius = 8,
  });

  final String? faviconUrl;
  final double size;
  final double iconSize;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final fallback = Icon(
      LucideIcons.globe,
      size: iconSize,
      color: HzColors.mutedForeground,
    );

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: HzColors.secondary,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: faviconUrl != null && faviconUrl!.isNotEmpty
          ? ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: CachedNetworkImage(
                imageUrl: faviconUrl!,
                width: iconSize,
                height: iconSize,
                fit: BoxFit.contain,
                errorWidget: (_, __, ___) => fallback,
                placeholder: (_, __) => fallback,
              ),
            )
          : fallback,
    );
  }
}
