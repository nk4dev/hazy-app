import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../core/theme/nocturne_theme.dart';
import '../models/saved_url.dart';
import 'hz_components.dart';

/// 2-column grid card matching `ItemCard` in `docs/hazy-ui.md` §7.2.
class SavedUrlGridCard extends StatelessWidget {
  const SavedUrlGridCard({
    super.key,
    required this.item,
    required this.onTap,
  });

  final SavedUrl item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasOgImage = item.ogImageUrl != null && item.ogImageUrl!.isNotEmpty;

    return GestureDetector(
      onTap: onTap,
      child: HzSurface(
        borderRadius: 14,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: hasOgImage
                    ? CachedNetworkImage(
                        imageUrl: item.ogImageUrl!,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => _FallbackThumb(
                          faviconUrl: item.faviconUrl,
                        ),
                        placeholder: (_, __) => Container(
                          color: HzColors.secondary,
                        ),
                      )
                    : _FallbackThumb(faviconUrl: item.faviconUrl),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.displayTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          height: 1.35,
                          color: HzColors.foreground,
                          fontFamilyFallback: HzColors.jaFontFallback,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        [
                          if (item.domain != null) item.domain!,
                          if (item.estimatedReadMinutes != null)
                            '${item.estimatedReadMinutes} min',
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: HzColors.mutedForeground,
                          fontFamilyFallback: HzColors.jaFontFallback,
                        ),
                      ),
                      if (item.tags.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: [
                            for (final tag in item.tags.take(3))
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: HzColors.secondary,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  tag,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: HzColors.mutedForeground,
                                    fontFamilyFallback: HzColors.jaFontFallback,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FallbackThumb extends StatelessWidget {
  const _FallbackThumb({required this.faviconUrl});

  final String? faviconUrl;

  @override
  Widget build(BuildContext context) {
    final globe = const Icon(
      LucideIcons.globe,
      size: 26,
      color: HzColors.mutedForeground,
    );

    return Container(
      color: HzColors.secondary,
      alignment: Alignment.center,
      child: faviconUrl != null && faviconUrl!.isNotEmpty
          ? ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: CachedNetworkImage(
                imageUrl: faviconUrl!,
                width: 30,
                height: 30,
                fit: BoxFit.contain,
                errorWidget: (_, __, ___) => globe,
                placeholder: (_, __) => globe,
              ),
            )
          : globe,
    );
  }
}

/// List row matching `ItemRow` in `docs/hazy-ui.md` §7.2.
class SavedUrlCard extends StatelessWidget {
  const SavedUrlCard({
    super.key,
    required this.item,
    required this.onTap,
    this.trailing,
  });

  final SavedUrl item;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: GestureDetector(
        onTap: onTap,
        child: HzSurface(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HzFavicon(faviconUrl: item.faviconUrl),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.displayTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w500,
                        height: 1.35,
                        color: HzColors.foreground,
                        fontFamilyFallback: HzColors.jaFontFallback,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (item.domain != null) item.domain!,
                        if (item.estimatedReadMinutes != null)
                          '${item.estimatedReadMinutes} min',
                        if (item.fetchStatus == FetchStatus.error) 'fetch failed',
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: item.fetchStatus == FetchStatus.error
                            ? HzColors.destructive
                            : HzColors.mutedForeground,
                        fontFamilyFallback: HzColors.jaFontFallback,
                      ),
                    ),
                    if (item.description != null &&
                        item.description!.trim().isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        item.description!.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: HzColors.foreground.withValues(alpha: 0.75),
                          fontFamilyFallback: HzColors.jaFontFallback,
                        ),
                      ),
                    ],
                    if (item.tags.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final tag in item.tags.take(4))
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: HzColors.secondary,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                tag,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: HzColors.mutedForeground,
                                  fontFamilyFallback: HzColors.jaFontFallback,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing ??
                  Icon(
                    LucideIcons.arrowUpRight,
                    size: 16,
                    color: HzColors.mutedForeground.withValues(alpha: 0.6),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
