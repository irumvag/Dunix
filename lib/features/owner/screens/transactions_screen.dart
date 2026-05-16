import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/router/app_router.dart';
import '../../../core/services/pdf_report_service.dart';
import '../../../models/purchase_model.dart';
import '../../user/providers/restaurant_provider.dart';
import '../providers/owner_provider.dart';

/// Dedicated transactions/payments history for the logged-in owner.
/// Filterable by status (All / Pending / Active / Redeemed / Expired).
String _txFriendlyErr(Object e, {String? prefix}) {
  String msg = e.toString();
  if (msg.startsWith('Exception: ')) msg = msg.substring(11);
  if (msg.contains('permission-denied') || msg.contains('PERMISSION_DENIED')) {
    msg = 'You don\'t have permission to view transactions.';
  } else if (msg.contains('network') || msg.contains('unavailable')) {
    msg = 'Network error. Check your connection and try again.';
  }
  return prefix != null ? '$prefix: $msg' : msg;
}

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  PurchaseStatus? _filter;
  bool _exporting = false;

  String get _filterLabel => switch (_filter) {
        null => 'All',
        PurchaseStatus.pendingPayment => 'Pending',
        PurchaseStatus.active => 'Active',
        PurchaseStatus.redeemed => 'Redeemed',
        PurchaseStatus.expired => 'Expired',
      };

  Future<void> _exportPdf() async {
    final messenger = ScaffoldMessenger.of(context);
    final restaurant = ref.read(ownerRestaurantProvider).value;
    if (restaurant == null) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Set up your restaurant before exporting.'),
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }

    setState(() => _exporting = true);
    try {
      final all = await ref.read(recentTransactionsProvider.future);
      final list =
          _filter == null ? all : all.where((p) => p.status == _filter).toList();

      final bytes = await PdfReportService.buildTransactionsReport(
        restaurant: restaurant,
        purchases: list,
        statusLabel: _filterLabel,
      );
      final filename =
          'dineix_${restaurant.name.replaceAll(RegExp(r'\s+'), "_").toLowerCase()}_${_filterLabel.toLowerCase()}_${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf';
      await PdfReportService.shareReport(bytes: bytes, filename: filename);
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(
          content: Text(_txFriendlyErr(e, prefix: 'Failed to export PDF')),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final txAsync = ref.watch(recentTransactionsProvider);
    final money = NumberFormat('#,##0', 'en_US');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Transactions'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back to dashboard',
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.ownerDashboard);
            }
          },
        ),
        actions: [
          IconButton(
            icon: _exporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.picture_as_pdf_outlined),
            tooltip: 'Download PDF report',
            onPressed: _exporting ? null : _exportPdf,
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Filter chips ──────────────────────────────────────────────────
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                _filterChip(theme, 'All', null),
                _filterChip(theme, 'Pending', PurchaseStatus.pendingPayment),
                _filterChip(theme, 'Active', PurchaseStatus.active),
                _filterChip(theme, 'Redeemed', PurchaseStatus.redeemed),
                _filterChip(theme, 'Expired', PurchaseStatus.expired),
              ],
            ),
          ),
          const Divider(height: 1),

          // ── List ──────────────────────────────────────────────────────────
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => ref.invalidate(recentTransactionsProvider),
              child: txAsync.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (e, _) => ListView(
                  children: [
                    const SizedBox(height: 80),
                    Center(
                      child: Column(
                        children: [
                          const Icon(Icons.error_outline, size: 48, color: AppColors.error),
                          const SizedBox(height: 12),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 32),
                            child: Text(
                              _txFriendlyErr(e),
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: AppColors.textMuted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                data: (all) {
                  final list = _filter == null
                      ? all
                      : all.where((p) => p.status == _filter).toList();

                  if (list.isEmpty) {
                    return ListView(
                      children: [
                        const SizedBox(height: 80),
                        Center(
                          child: Column(
                            children: [
                              Icon(Icons.receipt_long_outlined,
                                  size: 64,
                                  color: AppColors.textMuted
                                      .withValues(alpha: 0.6)),
                              const SizedBox(height: 16),
                              Text(
                                _filter == null
                                    ? 'No transactions yet'
                                    : 'No ${_filter!.name} transactions',
                                style: theme.textTheme.titleLarge,
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }

                  // Aggregate header (visible totals for current filter).
                  final totalRevenue = list
                      .where((p) =>
                          p.status == PurchaseStatus.active ||
                          p.status == PurchaseStatus.redeemed)
                      .fold<double>(0, (sum, p) => sum + p.amountPaid);

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    itemCount: list.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      if (i == 0) {
                        return Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color:
                                AppColors.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment:
                                MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${list.length} ${list.length == 1 ? "transaction" : "transactions"}',
                                style: theme.textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              Text(
                                'RWF ${money.format(totalRevenue)}',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                      final p = list[i - 1];
                      return _TransactionTile(purchase: p);
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(ThemeData theme, String label, PurchaseStatus? status) {
    final selected = _filter == status;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _filter = status),
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  final PurchaseModel purchase;
  const _TransactionTile({required this.purchase});

  Color get _statusColor => switch (purchase.status) {
        PurchaseStatus.active => AppColors.info,
        PurchaseStatus.redeemed => AppColors.success,
        PurchaseStatus.expired => AppColors.error,
        PurchaseStatus.pendingPayment => AppColors.warning,
      };

  String get _statusLabel => switch (purchase.status) {
        PurchaseStatus.active => 'Paid',
        PurchaseStatus.redeemed => 'Redeemed',
        PurchaseStatus.expired => 'Expired',
        PurchaseStatus.pendingPayment => 'Pending',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final money = NumberFormat('#,##0', 'en_US');
    final dateFmt = DateFormat('d MMM, HH:mm');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    purchase.packageTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _statusLabel,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: _statusColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  dateFmt.format(purchase.purchasedAt),
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: AppColors.textMuted),
                ),
                Text(
                  'RWF ${money.format(purchase.amountPaid)}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            if (purchase.quantity > 1) ...[
              const SizedBox(height: 4),
              Text(
                '${purchase.usedCodes.length}/${purchase.quantity} meals redeemed',
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: AppColors.textMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
