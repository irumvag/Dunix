import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';

class StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: theme.textTheme.labelSmall
                          ?.copyWith(color: AppColors.textMuted)),
                  const SizedBox(height: 2),
                  Text(value,
                      style: theme.textTheme.headlineMedium?.copyWith(
                          color: color, fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RevenueStatRow extends StatelessWidget {
  final double totalRevenue;
  final int totalRedemptions;
  final int activePackages;
  final int mealsRedeemed;
  final int mealsPending;

  const RevenueStatRow({
    super.key,
    required this.totalRevenue,
    required this.totalRedemptions,
    required this.activePackages,
    this.mealsRedeemed = 0,
    this.mealsPending = 0,
  });

  @override
  Widget build(BuildContext context) {
    final currFmt = NumberFormat('#,##0', 'en_US');
    return Column(
      children: [
        StatCard(
          label: 'Total Revenue',
          value: 'RWF ${currFmt.format(totalRevenue)}',
          icon: Icons.payments_outlined,
          color: AppColors.primary,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'Meals Redeemed',
                value: '$mealsRedeemed',
                icon: Icons.qr_code_scanner,
                color: AppColors.success,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatCard(
                label: 'Meals Pending',
                value: '$mealsPending',
                icon: Icons.pending_outlined,
                color: AppColors.warning,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'Active Packages',
                value: '$activePackages',
                icon: Icons.restaurant_menu,
                color: AppColors.secondary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatCard(
                label: 'Orders Redeemed',
                value: '$totalRedemptions',
                icon: Icons.verified_outlined,
                color: AppColors.info,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
