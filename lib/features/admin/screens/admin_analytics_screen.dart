import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../providers/admin_provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../models/analytics_model.dart';

String _analyticsFriendlyErr(Object e) {
  String msg = e.toString();
  if (msg.startsWith('Exception: ')) msg = msg.substring(11);
  if (msg.contains('permission-denied') || msg.contains('PERMISSION_DENIED')) {
    return 'Admin access required to view analytics.';
  }
  if (msg.contains('network') || msg.contains('unavailable')) {
    return 'Network error. Check your connection and try again.';
  }
  return msg;
}

class AdminAnalyticsScreen extends ConsumerWidget {
  const AdminAnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final analyticsAsync = ref.watch(adminAnalyticsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('System Analytics'),
        automaticallyImplyLeading: false,
      ),
      body: analyticsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48, color: AppColors.error),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  _analyticsFriendlyErr(e),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textMuted),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => ref.read(adminAnalyticsProvider.notifier).load(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (analytics) => RefreshIndicator(
          onRefresh: () => ref.read(adminAnalyticsProvider.notifier).load(),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Summary cards grid
              _StatGrid(analytics: analytics),
              const SizedBox(height: 24),

              // Revenue line chart
              Text(
                'Revenue — Last 7 Days',
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: 12),
              _RevenueLineChart(data: analytics.revenueByDay),
              const SizedBox(height: 24),

              // Redemption bar chart
              Text(
                'Redemptions — Last 7 Days',
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: 12),
              _RedemptionBarChart(data: analytics.revenueByDay),
              const SizedBox(height: 80),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Stats grid ─────────────────────────────────────────────────────────────────
class _StatGrid extends StatelessWidget {
  final AdminAnalytics analytics;

  const _StatGrid({required this.analytics});

  @override
  Widget build(BuildContext context) {
    final currFmt = NumberFormat('#,##0', 'en_US');
    final pctFmt = NumberFormat('#.0', 'en_US');

    final stats = [
      (
        'Total Users',
        '${analytics.totalUsers}',
        Icons.people_outline,
        AppColors.primary,
      ),
      (
        'Restaurants',
        '${analytics.totalRestaurants}',
        Icons.restaurant_outlined,
        AppColors.secondary,
      ),
      (
        'Packages Sold',
        '${analytics.totalPackagesSold}',
        Icons.shopping_bag_outlined,
        AppColors.success,
      ),
      (
        'Redemption Rate',
        '${pctFmt.format(analytics.redemptionRate)}%',
        Icons.qr_code_scanner,
        AppColors.info,
      ),
      (
        'Total Revenue',
        'RWF ${currFmt.format(analytics.totalRevenue)}',
        Icons.payments_outlined,
        AppColors.primary,
      ),
      (
        'Pending Requests',
        '${analytics.pendingOwnerRequests}',
        Icons.pending_outlined,
        AppColors.warning,
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.6,
      ),
      itemCount: stats.length,
      itemBuilder: (_, i) {
        final (label, value, icon, color) = stats[i];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(height: 6),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ── Revenue line chart ─────────────────────────────────────────────────────────
class _RevenueLineChart extends StatelessWidget {
  final List<RevenueDataPoint> data;

  const _RevenueLineChart({required this.data});

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) return const SizedBox.shrink();
    final dateFmt = DateFormat('MMM d');

    return Container(
      height: 200,
      padding: const EdgeInsets.fromLTRB(4, 16, 16, 0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: LineChart(
        LineChartData(
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) =>
                FlLine(color: Colors.grey.shade200, strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 44,
                getTitlesWidget: (v, _) => Text(
                  v >= 1000
                      ? '${(v / 1000).toStringAsFixed(0)}k'
                      : v.toInt().toString(),
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (v, _) {
                  final i = v.toInt();
                  if (i >= 0 && i < data.length) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        dateFmt.format(data[i].date),
                        style: const TextStyle(
                          fontSize: 9,
                          color: AppColors.textMuted,
                        ),
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
            ),
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: data
                  .asMap()
                  .entries
                  .map((e) => FlSpot(e.key.toDouble(), e.value.revenue))
                  .toList(),
              isCurved: true,
              color: AppColors.primary,
              barWidth: 3,
              dotData: FlDotData(
                getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                  radius: 4,
                  color: AppColors.primary,
                  strokeWidth: 2,
                  strokeColor: Colors.white,
                ),
              ),
              belowBarData: BarAreaData(
                show: true,
                color: AppColors.primary.withValues(alpha: 0.08),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Redemption bar chart ───────────────────────────────────────────────────────
class _RedemptionBarChart extends StatelessWidget {
  final List<RevenueDataPoint> data;

  const _RedemptionBarChart({required this.data});

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) return const SizedBox.shrink();
    final dateFmt = DateFormat('MMM d');

    return Container(
      height: 180,
      padding: const EdgeInsets.fromLTRB(4, 16, 16, 0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: BarChart(
        BarChartData(
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) =>
                FlLine(color: Colors.grey.shade200, strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (v, _) => Text(
                  v.toInt().toString(),
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (v, _) {
                  final i = v.toInt();
                  if (i >= 0 && i < data.length) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        dateFmt.format(data[i].date),
                        style: const TextStyle(
                          fontSize: 9,
                          color: AppColors.textMuted,
                        ),
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
            ),
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
          ),
          barGroups: data
              .asMap()
              .entries
              .map(
                (e) => BarChartGroupData(
                  x: e.key,
                  barRods: [
                    BarChartRodData(
                      toY: e.value.redemptions.toDouble(),
                      color: AppColors.secondary,
                      width: 18,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(4),
                      ),
                    ),
                  ],
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}
