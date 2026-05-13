import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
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
    final currencyFmt = NumberFormat('#,##0', 'en_US');
    final daysLeft = package.expiresAt.difference(DateTime.now()).inDays;
    final isLowStock =
        package.remainingSlots <= 3 && package.remainingSlots > 0;
    final isSoldOut = package.remainingSlots == 0;
    final isExpiringSoon = daysLeft <= 1 && daysLeft >= 0;
    final hasDiscount = package.discountPercent > 0;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: package.isAvailable ? onTap : null,
        child: Stack(
          children: [
            Opacity(
              opacity: package.isAvailable ? 1.0 : 0.55,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title row
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            package.title,
                            style: theme.textTheme.headlineMedium,
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'RWF ${currencyFmt.format(package.price)}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            if (hasDiscount) ...[
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.secondary
                                      .withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '${package.discountPercent}% off 2+',
                                  style: GoogleFonts.lato(
                                    fontSize: 10,
                                    color: AppColors.warning,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),

                    if (!compact) ...[
                      const SizedBox(height: 6),
                      Text(
                        package.description,
                        style: theme.textTheme.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],

                    const SizedBox(height: 10),

                    // Status chips row
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        // Subscription type badge
                        if (package.packageType != PackageType.oneTime)
                          _chip(
                            package.packageType.label,
                            const Color(0xFF6750A4), // purple accent
                            Icons.autorenew,
                          ),
                        if (isSoldOut)
                          _chip('Sold Out', AppColors.error,
                              Icons.block_outlined)
                        else if (isLowStock)
                          _chip('${package.remainingSlots} left!',
                              AppColors.warning,
                              Icons.local_fire_department)
                        else
                          _chip('${package.remainingSlots} available',
                              AppColors.success, Icons.check_circle_outline),
                        if (isExpiringSoon)
                          _chip('Expires today!', AppColors.warning,
                              Icons.timer_outlined)
                        else
                          _chip(
                            daysLeft == 0
                                ? 'Last day!'
                                : 'Expires in $daysLeft day${daysLeft == 1 ? '' : 's'}',
                            daysLeft <= 2
                                ? AppColors.warning
                                : AppColors.textMuted,
                            Icons.calendar_today_outlined,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Sold-out overlay
            if (isSoldOut && !package.isActive)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'SOLD OUT',
                        style: GoogleFonts.lato(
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
      ),
    );
  }

  Widget _chip(String label, Color color, IconData icon) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                  fontSize: 11, color: color, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
}
