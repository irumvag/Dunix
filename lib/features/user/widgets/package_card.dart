import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shimmer/shimmer.dart';
import 'package:intl/intl.dart';
import '../../../models/meal_package_model.dart';
import '../../../core/constants/app_colors.dart';

class PackageCard extends StatelessWidget {
  final MealPackageModel package;
  final VoidCallback? onTap;
  final bool compact;

  const PackageCard({
    super.key,
    required this.package,
    this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currFmt = NumberFormat('#,##0', 'en_US');
    final daysLeft =
        package.expiresAt.difference(DateTime.now()).inDays.clamp(0, 9999);
    final isLowStock = package.remainingSlots <= 3 && package.remainingSlots > 0;
    final isSoldOut = package.remainingSlots == 0;
    final hasDiscount = package.discountPercent > 0;
    final isExpiringSoon = daysLeft <= 1;
    final isSubscription = package.packageType != PackageType.oneTime;

    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: InkWell(
        onTap: package.isAvailable ? onTap : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Image with overlaid badges ────────────────────────────────────
            if (!compact)
              Stack(
                children: [
                  AspectRatio(
                    aspectRatio: 4 / 3,
                    child: package.imageUrl != null
                        ? CachedNetworkImage(
                            imageUrl: package.imageUrl!,
                            fit: BoxFit.cover,
                            placeholder: (_, _) => Shimmer.fromColors(
                              baseColor: Colors.grey.shade200,
                              highlightColor: Colors.grey.shade50,
                              child: Container(color: Colors.white),
                            ),
                            errorWidget: (_, _, _) => _imagePlaceholder(),
                          )
                        : _imagePlaceholder(),
                  ),

                  // Subscription type tag — top left
                  if (isSubscription)
                    Positioned(
                      top: 10,
                      left: 10,
                      child: _imageBadge(
                          package.packageType.label, const Color(0xFF6750A4)),
                    ),

                  // Discount badge — top right
                  if (hasDiscount)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: _imageBadge(
                          '${package.discountPercent}% OFF', AppColors.error),
                    ),

                  // Sold-out overlay
                  if (isSoldOut)
                    Positioned.fill(
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.42),
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppColors.error,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'SOLD OUT',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),

            // ── Card content ──────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title + price row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          package.title,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                          maxLines: compact ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'RWF ${currFmt.format(package.price)}',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: compact ? 13 : 15,
                        ),
                      ),
                    ],
                  ),

                  if (!compact) ...[
                    const SizedBox(height: 5),
                    Text(
                      package.description,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: AppColors.textMuted),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],

                  // Includes chips — key visual from the reference design
                  if (!compact && package.includedItems.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'INCLUDES',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: package.includedItems
                          .take(5)
                          .map((item) => _includeChip(item))
                          .toList(),
                    ),
                  ],

                  const SizedBox(height: 10),

                  // Status chips row
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: [
                      if (isSoldOut)
                        _statusChip(
                            'Sold Out', AppColors.error, Icons.block_outlined)
                      else if (isLowStock)
                        _statusChip('${package.remainingSlots} left!',
                            AppColors.warning, Icons.local_fire_department)
                      else
                        _statusChip('${package.remainingSlots} slots',
                            AppColors.success, Icons.check_circle_outline),
                      if (isExpiringSoon)
                        _statusChip('Expires today!', AppColors.warning,
                            Icons.timer_outlined)
                      else
                        _statusChip(
                          'Expires in $daysLeft day${daysLeft == 1 ? '' : 's'}',
                          daysLeft <= 2 ? AppColors.warning : AppColors.textMuted,
                          Icons.calendar_today_outlined,
                        ),
                      if (!compact && hasDiscount)
                        _statusChip('${package.discountPercent}% off 2+',
                            AppColors.success, Icons.discount_outlined),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _imagePlaceholder() => Container(
        color: AppColors.primary.withValues(alpha: 0.08),
        child: const Center(
          child: Icon(Icons.restaurant_menu, size: 40, color: AppColors.primary),
        ),
      );

  Widget _imageBadge(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          text,
          style: const TextStyle(
              color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
        ),
      );

  Widget _includeChip(String item) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Text(
          item,
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.textDark,
            fontWeight: FontWeight.w500,
          ),
        ),
      );

  Widget _statusChip(String label, Color color, IconData icon) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 3),
            Text(
              label,
              style: TextStyle(
                  fontSize: 10, color: color, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
}
