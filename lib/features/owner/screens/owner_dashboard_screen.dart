import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../providers/owner_provider.dart';
import '../widgets/revenue_card.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/router/app_router.dart';
import '../../../models/purchase_model.dart';
import '../../../core/services/fcm_service.dart';
import '../../../core/services/firestore_service.dart';
import '../../../models/restaurant_model.dart';
import '../../user/providers/restaurant_provider.dart';
import '../../user/widgets/export_button.dart';

class OwnerDashboardScreen extends ConsumerStatefulWidget {
  const OwnerDashboardScreen({super.key});

  @override
  ConsumerState<OwnerDashboardScreen> createState() =>
      _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends ConsumerState<OwnerDashboardScreen> {
  // Track known purchase IDs to detect new arrivals
  Set<String>? _knownPurchaseIds;
  // _restaurant is now sourced from ownerRestaurantProvider (shared with profile
  // screen) so payment-detail changes made on the profile page are reflected
  // here immediately without any local reload.

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = ref.watch(authProvider).user;
    // Use the shared provider — no local field or manual load needed.
    final restaurant = ref.watch(ownerRestaurantProvider).value;
    final analyticsAsync = ref.watch(ownerAnalyticsProvider);
    final dateFmt = DateFormat('MMM d');
    final pendingCount = ref.watch(recentTransactionsProvider).maybeWhen(
      data: (list) => list
          .where((t) => t.status == PurchaseStatus.pendingPayment)
          .length,
      orElse: () => 0,
    );

    // ── Listen for new purchases (real-time) → fire local notification ────────
    ref.listen<AsyncValue<List<PurchaseModel>>>(
      ownerPurchaseStreamProvider,
      (prev, next) {
        next.whenData((purchases) {
          final currentIds = purchases.map((p) => p.id).toSet();
          if (_knownPurchaseIds == null) {
            // First snapshot — just record existing IDs, don't notify
            _knownPurchaseIds = currentIds;
            return;
          }
          final newPurchases = purchases
              .where((p) => !_knownPurchaseIds!.contains(p.id))
              .toList();
          for (final p in newPurchases) {
            FcmService.notifyNewPurchase(p.packageTitle, p.amountPaid);
          }
          _knownPurchaseIds = currentIds;
        });
      },
    );

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text('Welcome, ${user?.name.split(' ').first ?? 'Owner'}'),
          automaticallyImplyLeading: context.canPop(),
          actions: [
            IconButton(
              icon: const Icon(Icons.person_outline, color: Colors.white),
              tooltip: 'Profile',
              onPressed: () => context.push(AppRoutes.profile),
            ),
            IconButton(
              icon: const Icon(Icons.logout, color: Colors.white),
              onPressed: () => ref.read(authProvider.notifier).logout(),
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(ownerAnalyticsProvider);
            ref.invalidate(recentTransactionsProvider);
            ref.read(ownerRestaurantProvider.notifier).load();
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Stats
              analyticsAsync.when(
                data: (analytics) => RevenueStatRow(
                  totalRevenue: analytics.totalRevenue,
                  totalRedemptions: analytics.totalRedemptions,
                  activePackages: analytics.activePackages,
                ),
                loading: () => const SizedBox(
                  height: 80,
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => RevenueStatRow(
                  totalRevenue: 0,
                  totalRedemptions: 0,
                  activePackages: 0,
                ),
              ),
              const SizedBox(height: 16),

              // ── Payment Details banner ──────────────────────────────────
              _PaymentDetailsBanner(restaurant: restaurant),
              const SizedBox(height: 16),

              // Browse Meals card — owner can purchase meals as a customer
              Card(
                color: AppColors.secondary.withValues(alpha: 0.08),
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.secondary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.storefront_outlined,
                      color: AppColors.warning,
                    ),
                  ),
                  title: const Text(
                    'Browse Meals as Customer',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: const Text('Purchase meal packages for yourself'),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  onTap: () => context.push(AppRoutes.home),
                ),
              ),
              const SizedBox(height: 20),

              // Revenue chart
              Text(
                'Revenue — Last 7 Days',
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: 12),
              Container(
                height: 200,
                padding: const EdgeInsets.fromLTRB(8, 16, 16, 0),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: theme.dividerColor),
                ),
                child: analyticsAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) =>
                      const Center(child: Text('Failed to load chart')),
                  data: (analytics) => analytics.revenueByDay.isEmpty
                      ? const Center(child: Text('No data yet'))
                      : BarChart(
                          BarChartData(
                            gridData: FlGridData(
                              show: true,
                              drawVerticalLine: false,
                              getDrawingHorizontalLine: (_) => FlLine(
                                color: theme.dividerColor,
                                strokeWidth: 1,
                              ),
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
                                    final idx = v.toInt();
                                    if (idx < analytics.revenueByDay.length) {
                                      return Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Text(
                                          dateFmt.format(
                                            analytics.revenueByDay[idx].date,
                                          ),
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
                            barGroups: analytics.revenueByDay
                                .asMap()
                                .entries
                                .map(
                                  (e) => BarChartGroupData(
                                    x: e.key,
                                    barRods: [
                                      BarChartRodData(
                                        toY: e.value.revenue,
                                        color: AppColors.primary,
                                        width: 18,
                                        borderRadius:
                                            const BorderRadius.vertical(
                                              top: Radius.circular(4),
                                            ),
                                      ),
                                    ],
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 24),

              // ── Transaction History (tabbed) ────────────────────────────────
              Text(
                'Transaction History',
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: 10),

              // Tab bar inside the scroll view
              Container(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: theme.dividerColor),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    TabBar(
                      labelColor: AppColors.primary,
                      unselectedLabelColor: AppColors.textMuted,
                      indicatorColor: AppColors.primary,
                      indicatorSize: TabBarIndicatorSize.tab,
                      dividerColor: theme.dividerColor,
                      tabs: [
                        Tab(
                          icon: Badge(
                            isLabelVisible: pendingCount > 0,
                            label: Text('$pendingCount'),
                            child: const Icon(Icons.payments_outlined, size: 18),
                          ),
                          text: 'Payments',
                        ),
                        const Tab(
                          icon: Icon(Icons.verified_outlined, size: 18),
                          text: 'Redeemed',
                        ),
                      ],
                    ),
                    SizedBox(
                      height: 340,
                      child: TabBarView(
                        children: [
                          _PaymentsTab(ref: ref),
                          _RedeemedTab(ref: ref),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 80),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Payments tab ──────────────────────────────────────────────────────────────
class _PaymentsTab extends StatefulWidget {
  final WidgetRef ref;
  const _PaymentsTab({required this.ref});

  @override
  State<_PaymentsTab> createState() => _PaymentsTabState();
}

class _PaymentsTabState extends State<_PaymentsTab> {
  final Set<String> _confirming = {};

  Future<void> _confirm(BuildContext ctx, PurchaseModel t) async {
    final ok = await showDialog<bool>(
      context: ctx,
      builder: (c) => AlertDialog(
        title: const Text('Confirm Payment?'),
        content: Text(
          'Have you received RWF ${NumberFormat('#,##0', 'en_US').format(t.amountPaid)} '
          'from the customer for "${t.packageTitle}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Not yet'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Yes, Confirm'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _confirming.add(t.id));
    try {
      await FirestoreService.confirmPayment(t.id);
      widget.ref.invalidate(recentTransactionsProvider);
    } finally {
      if (mounted) setState(() => _confirming.remove(t.id));
    }
  }

  Future<void> _reject(BuildContext ctx, PurchaseModel t) async {
    final ok = await showDialog<bool>(
      context: ctx,
      builder: (c) => AlertDialog(
        title: const Text('Reject Payment?'),
        content: const Text(
          'This will mark the order as expired. '
          'The customer will need to re-order after settling payment.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await FirestoreService.rejectPayment(t.id);
    widget.ref.invalidate(recentTransactionsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final transactionsAsync = widget.ref.watch(recentTransactionsProvider);
    final theme = Theme.of(context);
    final currFmt = NumberFormat('#,##0', 'en_US');
    final dateFmt = DateFormat('d MMM yyyy');

    return transactionsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Text(
          'Error: $e',
          style: const TextStyle(color: AppColors.error),
        ),
      ),
      data: (transactions) {
        if (transactions.isEmpty) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  size: 40,
                  color: AppColors.textMuted,
                ),
                SizedBox(height: 8),
                Text(
                  'No payments yet',
                  style: TextStyle(color: AppColors.textMuted),
                ),
              ],
            ),
          );
        }

        final pending = transactions
            .where((t) => t.status == PurchaseStatus.pendingPayment)
            .toList();
        final others = transactions
            .where((t) => t.status != PurchaseStatus.pendingPayment)
            .toList();

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            // ── Pending section ──────────────────────────────────────
            if (pending.isNotEmpty) ...[
              Row(
                children: [
                  const Icon(
                    Icons.pending_outlined,
                    size: 16,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Awaiting Confirmation (${pending.length})',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: AppColors.warning,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ...pending.map(
                (t) => Card(
                  color: AppColors.warning.withValues(alpha: 0.06),
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                t.packageTitle,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Text(
                              'RWF ${currFmt.format(t.amountPaid)}',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          dateFmt.format(t.purchasedAt),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _reject(context, t),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.error,
                                  side: const BorderSide(
                                    color: AppColors.error,
                                  ),
                                ),
                                child: const Text('Reject'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _confirming.contains(t.id)
                                  ? const Center(
                                      child: SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    )
                                  : ElevatedButton(
                                      onPressed: () => _confirm(context, t),
                                      child: const Text('Confirm Payment'),
                                    ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const Divider(),
              const SizedBox(height: 4),
            ],

            // ── Other transactions ───────────────────────────────────
            ...others.map((t) {
              Color statusColor;
              String statusLabel;
              switch (t.status) {
                case PurchaseStatus.pendingPayment:
                  statusColor = AppColors.warning;
                  statusLabel = 'Pending';
                case PurchaseStatus.active:
                  statusColor = AppColors.success;
                  statusLabel = 'Active';
                case PurchaseStatus.redeemed:
                  statusColor = AppColors.info;
                  statusLabel = 'Redeemed';
                case PurchaseStatus.expired:
                  statusColor = AppColors.textMuted;
                  statusLabel = 'Expired';
              }

              return InkWell(
                onTap: () => _showTransactionDetail(context, t),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 4,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.shopping_bag_outlined,
                          color: AppColors.primary,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t.packageTitle,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Text(
                                  dateFmt.format(t.purchasedAt),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: statusColor.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    statusLabel,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: statusColor,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'RWF ${currFmt.format(t.amountPaid)}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: AppColors.primary,
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right,
                            size: 16,
                            color: AppColors.textMuted,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }
}

// ── Redeemed tab ──────────────────────────────────────────────────────────────
class _RedeemedTab extends StatelessWidget {
  final WidgetRef ref;
  const _RedeemedTab({required this.ref});

  @override
  Widget build(BuildContext context) {
    final redeemedAsync = ref.watch(ownerRedeemedTransactionsProvider);
    final theme = Theme.of(context);
    final currFmt = NumberFormat('#,##0', 'en_US');
    final dateFmt = DateFormat('d MMM yyyy, HH:mm');

    return redeemedAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Text(
          'Error: $e',
          style: const TextStyle(color: AppColors.error),
        ),
      ),
      data: (redeemed) {
        if (redeemed.isEmpty) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.verified_outlined,
                  size: 40,
                  color: AppColors.textMuted,
                ),
                SizedBox(height: 8),
                Text(
                  'No meals redeemed yet',
                  style: TextStyle(color: AppColors.textMuted),
                ),
              ],
            ),
          );
        }

        return Column(
          children: [
            // Export bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${redeemed.length} redemption(s)',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                  ExportButton(
                    purchases: redeemed,
                    filename: 'restaurant_redemptions',
                    tooltip: 'Export redemptions as CSV',
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: redeemed.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (ctx, i) {
                  final t = redeemed[i];
                  return InkWell(
                    onTap: () => _showTransactionDetail(ctx, t),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 4,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.success.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.verified,
                              color: AppColors.success,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t.packageTitle,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  t.lastRedeemedAt != null
                                      ? 'Redeemed ${dateFmt.format(t.lastRedeemedAt!)}'
                                      : 'Redeemed',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: AppColors.success,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                'RWF ${currFmt.format(t.amountPaid)}',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: AppColors.primary,
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right,
                                size: 16,
                                color: AppColors.textMuted,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

// ── Shared transaction detail dialog ─────────────────────────────────────────
void _showTransactionDetail(BuildContext context, PurchaseModel t) {
  final currFmt = NumberFormat('#,##0', 'en_US');
  final dateFmt = DateFormat('d MMM yyyy');
  final timeFmt = DateFormat('d MMM yyyy, HH:mm');

  Color statusColor;
  String statusLabel;
  IconData statusIcon;
  switch (t.status) {
    case PurchaseStatus.pendingPayment:
      statusColor = AppColors.warning;
      statusLabel = 'Pending Payment';
      statusIcon = Icons.pending_outlined;
    case PurchaseStatus.active:
      statusColor = AppColors.success;
      statusLabel = 'Active';
      statusIcon = Icons.check_circle;
    case PurchaseStatus.redeemed:
      statusColor = AppColors.info;
      statusLabel = 'Redeemed';
      statusIcon = Icons.verified;
    case PurchaseStatus.expired:
      statusColor = AppColors.textMuted;
      statusLabel = 'Expired';
      statusIcon = Icons.cancel_outlined;
  }

  showDialog(
    context: context,
    builder: (_) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Expanded(
            child: Text(t.packageTitle, style: const TextStyle(fontSize: 16)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(statusIcon, size: 12, color: statusColor),
                const SizedBox(width: 4),
                Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 11,
                    color: statusColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _DetailRow(
            icon: Icons.storefront_outlined,
            label: 'Restaurant',
            value: t.restaurantName,
          ),
          const Divider(height: 16),
          _DetailRow(
            icon: Icons.payments_outlined,
            label: 'Amount Paid',
            value: 'RWF ${currFmt.format(t.amountPaid)}',
            valueColor: AppColors.primary,
          ),
          const Divider(height: 16),
          _DetailRow(
            icon: Icons.shopping_bag_outlined,
            label: 'Quantity',
            value: '${t.quantity} meal${t.quantity > 1 ? 's' : ''}',
          ),
          const Divider(height: 16),
          _DetailRow(
            icon: Icons.calendar_today_outlined,
            label: 'Purchased',
            value: dateFmt.format(t.purchasedAt),
          ),
          const Divider(height: 16),
          _DetailRow(
            icon: Icons.timer_outlined,
            label: 'Expires',
            value: dateFmt.format(t.expiresAt),
          ),
          if (t.lastRedeemedAt != null) ...[
            const Divider(height: 16),
            _DetailRow(
              icon: Icons.verified,
              label: 'Last Redeemed',
              value: timeFmt.format(t.lastRedeemedAt!),
              valueColor: AppColors.info,
            ),
          ],
          if (t.redemptionCodes.isNotEmpty) ...[
            const Divider(height: 16),
            _DetailRow(
              icon: Icons.pin_outlined,
              label: t.quantity > 1
                  ? 'Codes (${t.redeemedCount}/${t.quantity} used)'
                  : 'Code',
              value: t.redemptionCodes.join(' · '),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: AppColors.textMuted),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }
}

// ── Payment details banner ────────────────────────────────────────────────────
class _PaymentDetailsBanner extends StatelessWidget {
  final RestaurantModel? restaurant;
  const _PaymentDetailsBanner({required this.restaurant});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasMtn = restaurant?.mtnMomoNumber != null;
    final hasAirtel = restaurant?.airtelMoneyNumber != null;
    final hasAny = hasMtn || hasAirtel;

    if (!hasAny) {
      // Warning card — nudge owner to set payment details
      return Card(
        color: AppColors.warning.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AppColors.warning.withValues(alpha: 0.35)),
        ),
        margin: EdgeInsets.zero,
        child: ListTile(
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.warning_amber_rounded,
                color: AppColors.warning, size: 20),
          ),
          title: const Text('Payment details not set',
              style: TextStyle(
                  fontWeight: FontWeight.w600, fontSize: 13)),
          subtitle: const Text(
              'Customers need your MoMo number to pay. Add it in Profile → Payment Details.',
              style: TextStyle(fontSize: 12)),
          trailing: const Icon(Icons.chevron_right,
              color: AppColors.textMuted, size: 18),
          onTap: () => context.push(AppRoutes.profile),
        ),
      );
    }

    // Show current payment numbers
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.mobile_friendly,
                      color: AppColors.success, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Your Payment Numbers',
                      style: theme.textTheme.labelLarge
                          ?.copyWith(fontWeight: FontWeight.bold)),
                ),
                TextButton(
                  onPressed: () => context.push(AppRoutes.profile),
                  style: TextButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      padding: EdgeInsets.zero),
                  child: const Text('Edit', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            if (restaurant?.paymentAccountName != null) ...[
              const SizedBox(height: 8),
              Text(
                restaurant!.paymentAccountName!,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 14),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (hasMtn)
                  _NumberChip(
                    label: 'MTN',
                    number: restaurant!.mtnMomoNumber!,
                    color: const Color(0xFFFFCC00),
                    textColor: Colors.black87,
                  ),
                if (hasAirtel)
                  _NumberChip(
                    label: 'Airtel',
                    number: restaurant!.airtelMoneyNumber!,
                    color: const Color(0xFFE40000),
                    textColor: Colors.white,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Customers see these numbers when they check out.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _NumberChip extends StatelessWidget {
  final String label;
  final String number;
  final Color color;
  final Color textColor;

  const _NumberChip({
    required this.label,
    required this.number,
    required this.color,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              style: TextStyle(
                  color: textColor,
                  fontSize: 11,
                  fontWeight: FontWeight.bold)),
          const SizedBox(width: 6),
          Text(number,
              style: TextStyle(
                  color: textColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5)),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: () {
              Clipboard.setData(ClipboardData(text: number));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('$label number copied'),
                  duration: const Duration(seconds: 2),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            child: Icon(Icons.copy_outlined, size: 14, color: textColor),
          ),
        ],
      ),
    );
  }
}
