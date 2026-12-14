import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/pdp_api.dart';

/// One buyer review: stars, verified badge, size and fit, text, photos.
class ReviewCard extends StatelessWidget {
  const ReviewCard({required this.item, super.key});

  final ReviewItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.outline.withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              for (int i = 0; i < 5; i++)
                Icon(
                  i < item.rating ? Icons.star : Icons.star_border,
                  size: 16,
                  color: AppColors.primary,
                ),
              const SizedBox(width: AppSpacing.xs),
              if (item.isVerifiedPurchase)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primaryContainer,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                  ),
                  child: Text(
                    'Verified buyer',
                    style: AppTypography.labelBold.copyWith(
                      fontSize: 10,
                      color: AppColors.onPrimaryContainer,
                    ),
                  ),
                ),
            ],
          ),
          if (item.fitTag != null || item.purchasedNominalSize != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              <String>[
                if (item.purchasedNominalSize != null) 'Size ${item.purchasedNominalSize}',
                if (item.fitTag != null) item.fitTag!.label,
              ].join(' • '),
              style: AppTypography.bodyMd.copyWith(
                fontSize: 12,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ],
          if (item.body != null && item.body!.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(item.body!, style: AppTypography.bodyMd),
          ],
          if (item.media.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            SizedBox(
              height: 64,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: item.media.length,
                separatorBuilder: (BuildContext _, int __) => const SizedBox(width: AppSpacing.xs),
                itemBuilder: (BuildContext context, int index) {
                  final MediaItem media = item.media[index];
                  return GestureDetector(
                    onTap: () => _showPhoto(context, media),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      child: CachedNetworkImage(
                        imageUrl: media.url,
                        width: 64,
                        height: 64,
                        fit: BoxFit.cover,
                        errorWidget: (BuildContext _, String __, Object ___) => Container(
                          width: 64,
                          height: 64,
                          color: AppColors.surfaceContainerLowest,
                          child: const Icon(Icons.broken_image_outlined, size: 20),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          if (item.reviewerName != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              '— ${item.reviewerName}',
              style: AppTypography.bodyMd.copyWith(
                fontSize: 12,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showPhoto(BuildContext context, MediaItem media) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (BuildContext ctx) => GestureDetector(
        onTap: () => Navigator.of(ctx).pop(),
        child: InteractiveViewer(
          child: Center(
            child: CachedNetworkImage(imageUrl: media.url, fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }
}
