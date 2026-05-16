import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../providers/purchase_provider.dart';
import '../widgets/purchase_tile.dart';
import '../../../models/purchase_model.dart';
import '../../../models/user_model.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/router/app_router.dart';
import '../../../core/services/fcm_service.dart';
import '../../auth/providers/auth_provider.dart';
import '../widgets/export_button.dart';

String _friendlyErr(Object e) {
  String msg = e.toString();
  if (msg.startsWith('Exception: ')) msg = msg.substring(11);
  if (msg.contains('permission-denied') || msg.contains('PERMISSION_DENIED')) {
    return 'You don\'t have permission to view purchases.';
  }
  if (msg.contains('network') || msg.contains('unavailable')) {
    return 'Network error. Check your connection and try again.';
  }
  return msg;
}

class MyPurchasesScreen extends ConsumerStatefulWidget {
  const MyPurchasesScreen({super.key});

  @override
  ConsumerState<MyPurchasesScreen> createState() => _MyPurchasesScreenState();
}

class _MyPurchasesScreenState extends ConsumerState<MyPurchasesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  // Track IDs whose status we've already seen, to detect changes
  final Map<String, PurchaseStatus> _knownStatuses = {};
  // Track IDs for which we've already scheduled expiry warnings
  final Set<String> _scheduledExpiry = {};

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  /// Schedule expiry warnings for purchases that haven't been scheduled yet.
  void _scheduleExpiryWarnings(List<PurchaseModel> purchases) {
    for (final p in purchases) {
      if (_scheduledExpiry.contains(p.id)) continue;
      if (p.status != PurchaseStatus.active) continue;
      if (p.expiresAt.isBefore(DateTime.now())) continue;
      _scheduledExpiry.add(p.id);
      FcmService.scheduleExpiryWarning(
        purchaseId: p.id,
        packageTitle: p.packageTitle,
        restaurantName: p.restaurantName,
        expiresAt: p.expiresAt,
        isSubscription: p.isSubscription,
      );
      // Schedule daily reminder for subscription packages
      if (p.isSubscription && p.mealsPerDay > 0) {
        FcmService.scheduleDailyMealReminder(
          purchaseId: p.id,
          packageTitle: p.packageTitle,
          restaurantName: p.restaurantName,
          mealsPerDay: p.mealsPerDay,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final purchasesAsync = ref.watch(purchaseProvider);

    // ── Listen for payment-confirmation / rejection status changes ────────────
    ref.listen<AsyncValue<List<PurchaseModel>>>(
      customerPurchaseStreamProvider,
      (prev, next) {
        next.whenData((purchases) {
          bool anyChanged = false;
          for (final p in purchases) {
            final prevStatus = _knownStatuses[p.id];
            if (prevStatus == null) {
              _knownStatuses[p.id] = p.status;
              continue;
            }
            if (prevStatus == p.status) continue;
            _knownStatuses[p.id] = p.status;
            anyChanged = true;
            if (prevStatus == PurchaseStatus.pendingPayment &&
                p.status == PurchaseStatus.active) {
              FcmService.notifyPaymentConfirmed(p.packageTitle);
            } else if (prevStatus == PurchaseStatus.pendingPayment &&
                p.status == PurchaseStatus.expired) {
              FcmService.notifyPaymentRejected(p.packageTitle);
            } else if (p.status == PurchaseStatus.redeemed) {
              FcmService.notifyRedemptionSuccess(p.packageTitle);
            }
          }
          // Refresh the displayed list whenever any status changed so the
          // Active tab reflects the new state without a manual pull-to-refresh.
          if (anyChanged) {
            ref.read(purchaseProvider.notifier).load();
          }
        });
      },
    );

    // ── Listen for owner approval/rejection (owner role only) ────────────────
    final user = ref.watch(authProvider).user;
    if (user?.role == UserRole.owner) {
      ref.listen<AsyncValue<Map<String, dynamic>?>>(
        userDocStreamProvider,
        (prev, next) {
          final prevData = prev?.asData?.value;
          final nextData = next.asData?.value;
          if (prevData == null || nextData == null) return;
          final prevStatus = prevData['ownerStatus'] as String?;
          final nextStatus = nextData['ownerStatus'] as String?;
          if (prevStatus == nextStatus) return;
          if (nextStatus == 'approved') FcmService.notifyOwnerApproved();
          if (nextStatus == 'rejected') FcmService.notifyOwnerRejected();
        },
      );
    }
    final isOwner = user?.role == UserRole.owner;

    final allPurchases = purchasesAsync.asData?.value ?? const [];
    final pendingCount = allPurchases
        .where((p) => p.status == PurchaseStatus.pendingPayment)
        .length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Purchases'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios),
          tooltip: isOwner ? 'Owner Dashboard' : 'All Meals',
          onPressed: () {
            if (isOwner) {
              context.go(AppRoutes.ownerDashboard);
            } else {
              context.go(AppRoutes.home);
            }
          },
        ),
        actions: [
          ExportButton(
            purchases: [...allPurchases]
              ..sort((a, b) => b.purchasedAt.compareTo(a.purchasedAt)),
            filename: 'my_purchases',
            tooltip: 'Export history as CSV',
          ),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          indicatorColor: AppColors.secondary,
          tabs: [
            Tab(
              child: Badge(
                isLabelVisible: pendingCount > 0,
                label: Text('$pendingCount'),
                child: const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Text('Active'),
                ),
              ),
            ),
            const Tab(text: 'Payments'),
            const Tab(text: 'Redeemed'),
          ],
        ),
      ),
      body: purchasesAsync.when(
        loading: () =>
            const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline,
                  size: 48, color: AppColors.error),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  _friendlyErr(e),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textMuted),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () =>
                    ref.read(purchaseProvider.notifier).load(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (purchases) {
          // Schedule expiry warnings for active packages
          _scheduleExpiryWarnings(purchases);

          // Sort helpers
          final sorted = [...purchases]
            ..sort((a, b) => b.purchasedAt.compareTo(a.purchasedAt));
          final redeemed = purchases
              .where((p) => p.status == PurchaseStatus.redeemed)
              .toList()
            ..sort((a, b) => (b.lastRedeemedAt ?? b.purchasedAt)
                .compareTo(a.lastRedeemedAt ?? a.purchasedAt));

          return TabBarView(
            controller: _tabCtrl,
            children: [
              // ── Active tab (includes pendingPayment) ────────────
              _ActiveList(
                purchases: purchases
                    .where((p) =>
                        p.status == PurchaseStatus.active ||
                        p.status == PurchaseStatus.pendingPayment)
                    .toList(),
              ),

              // ── Payment History tab ─────────────────────────────
              _PaymentHistoryList(purchases: sorted),

              // ── Redemption History tab ──────────────────────────
              _RedemptionHistoryList(purchases: redeemed),
            ],
          );
        },
      ),
    );
  }
}

// ── Active tab: full PurchaseTile with code generation ───────────────────────
class _ActiveList extends StatelessWidget {
  final List<PurchaseModel> purchases;
  const _ActiveList({required this.purchases});

  @override
  Widget build(BuildContext context) {
    if (purchases.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.shopping_bag_outlined,
                size: 56, color: AppColors.textMuted),
            SizedBox(height: 12),
            Text('No active purchases',
                style: TextStyle(color: AppColors.textMuted)),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 10),
      itemCount: purchases.length,
      itemBuilder: (_, i) => PurchaseTile(purchase: purchases[i]),
    );
  }
}

// ── Payment History tab: receipt-style list of ALL purchases ─────────────────
class _PaymentHistoryList extends StatelessWidget {
  final List<PurchaseModel> purchases;
  const _PaymentHistoryList({required this.purchases});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currFmt = NumberFormat('#,##0', 'en_US');
    final dateFmt = DateFormat('d MMM yyyy');

    if (purchases.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.receipt_long_outlined,
                size: 56, color: AppColors.textMuted),
            SizedBox(height: 12),
            Text('No payment history yet',
                style: TextStyle(color: AppColors.textMuted)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
      itemCount: purchases.length,
      itemBuilder: (ctx, i) {
        final p = purchases[i];

        Color statusColor;
        String statusLabel;
        switch (p.status) {
          case PurchaseStatus.pendingPayment:
            statusColor = AppColors.warning;
            statusLabel = 'Pending Payment';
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

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _showDetail(ctx, p),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  // Date column
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        dateFmt.format(p.purchasedAt).split(' ')[0],
                        style: theme.textTheme.headlineMedium?.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${dateFmt.format(p.purchasedAt).split(' ')[1]} '
                        '${dateFmt.format(p.purchasedAt).split(' ')[2]}',
                        style: theme.textTheme.labelSmall
                            ?.copyWith(color: AppColors.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(width: 14),
                  const VerticalDivider(width: 1, thickness: 1),
                  const SizedBox(width: 14),
                  // Details
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.packageTitle,
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 2),
                        Text(p.restaurantName,
                            style: theme.textTheme.labelSmall
                                ?.copyWith(color: AppColors.textMuted)),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            // Status chip
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(statusLabel,
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: statusColor,
                                      fontWeight: FontWeight.w600)),
                            ),
                            if (p.quantity > 1) ...[
                              const SizedBox(width: 6),
                              Text('× ${p.quantity}',
                                  style: theme.textTheme.labelSmall
                                      ?.copyWith(
                                          color: AppColors.textMuted)),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Amount
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'RWF',
                        style: theme.textTheme.labelSmall
                            ?.copyWith(color: AppColors.textMuted),
                      ),
                      Text(
                        currFmt.format(p.amountPaid),
                        style: theme.textTheme.headlineMedium?.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showDetail(BuildContext context, PurchaseModel p) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PurchaseDetailSheet(purchase: p),
    );
  }
}

// ── Redemption History tab: checkmark-style list of redeemed only ─────────────
class _RedemptionHistoryList extends StatelessWidget {
  final List<PurchaseModel> purchases;
  const _RedemptionHistoryList({required this.purchases});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currFmt = NumberFormat('#,##0', 'en_US');
    final dateFmt = DateFormat('d MMM yyyy, HH:mm');

    if (purchases.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.verified_outlined,
                size: 56, color: AppColors.textMuted),
            SizedBox(height: 12),
            Text('No meals redeemed yet',
                style: TextStyle(color: AppColors.textMuted)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
      itemCount: purchases.length,
      itemBuilder: (ctx, i) {
        final p = purchases[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => showModalBottomSheet(
              context: ctx,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => PurchaseDetailSheet(purchase: p),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  // Check icon
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.verified,
                        color: AppColors.success, size: 26),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.packageTitle,
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 2),
                        Text('at ${p.restaurantName}',
                            style: theme.textTheme.labelSmall
                                ?.copyWith(color: AppColors.textMuted)),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.event_available,
                                size: 12, color: AppColors.success),
                            const SizedBox(width: 4),
                            Text(
                              p.lastRedeemedAt != null
                                  ? 'Redeemed ${dateFmt.format(p.lastRedeemedAt!)}'
                                  : 'Redeemed',
                              style: theme.textTheme.labelSmall?.copyWith(
                                  color: AppColors.success),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'RWF ${currFmt.format(p.amountPaid)}',
                    style: theme.textTheme.labelMedium
                        ?.copyWith(color: AppColors.primary),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
