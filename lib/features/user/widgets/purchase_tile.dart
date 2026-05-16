import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../providers/purchase_provider.dart';
import '../providers/restaurant_provider.dart';
import '../../../models/purchase_model.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/router/app_router.dart';
import '../../../core/services/fcm_service.dart';

class PurchaseTile extends ConsumerStatefulWidget {
  final PurchaseModel purchase;

  const PurchaseTile({super.key, required this.purchase});

  @override
  ConsumerState<PurchaseTile> createState() => _PurchaseTileState();
}

class _PurchaseTileState extends ConsumerState<PurchaseTile> {
  bool _generatingCodes = false;
  bool _cancelling = false;

  Future<void> _cancelOrder(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Order?'),
        content: const Text(
            'Are you sure you want to cancel this order? The slot will be returned to the restaurant.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel Order'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _cancelling = true);
    try {
      await ref
          .read(purchaseServiceProvider)
          .cancelPurchase(widget.purchase.id);
      unawaited(ref.read(purchaseProvider.notifier).load());
      if (mounted) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Order cancelled'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Failed to cancel: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  Future<void> _generateCode() async {
    setState(() => _generatingCodes = true);
    try {
      final code = await ref
          .read(purchaseServiceProvider)
          .generateNextCode(widget.purchase.id);

      final updatedCodes = [...widget.purchase.redemptionCodes, code];
      ref
          .read(purchaseProvider.notifier)
          .updateCodes(widget.purchase.id, updatedCodes);

      unawaited(HapticFeedback.heavyImpact());
      unawaited(FcmService.notifyCodeGenerated(widget.purchase.packageTitle, code));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Failed to generate code: $e'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _generatingCodes = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final purchase = widget.purchase;
    final theme = Theme.of(context);
    final dateFmt = DateFormat('d MMM yyyy');
    final currFmt = NumberFormat('#,##0', 'en_US');

    Color statusColor;
    IconData statusIcon;
    String statusLabel;

    switch (purchase.status) {
      case PurchaseStatus.pendingPayment:
        statusColor = AppColors.warning;
        statusIcon = Icons.pending_outlined;
        statusLabel = 'Awaiting Confirmation';
      case PurchaseStatus.active:
        statusColor = AppColors.success;
        statusIcon = Icons.check_circle;
        statusLabel = purchase.hasGeneratedCodes &&
                purchase.redeemedCount > 0
            ? '${purchase.redeemedCount}/${purchase.quantity} redeemed'
            : 'Active';
      case PurchaseStatus.redeemed:
        statusColor = AppColors.info;
        statusIcon = Icons.verified;
        statusLabel = 'Redeemed';
      case PurchaseStatus.expired:
        statusColor = AppColors.textMuted;
        statusIcon = Icons.cancel_outlined;
        statusLabel = 'Expired';
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => PurchaseDetailSheet(purchase: purchase),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Title + status badge
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(purchase.packageTitle,
                            style: theme.textTheme.headlineMedium),
                        if (purchase.quantity > 1) ...[
                          const SizedBox(height: 2),
                          Text(
                            '${purchase.quantity} meal${purchase.quantity > 1 ? 's' : ''}',
                            style: theme.textTheme.labelSmall
                                ?.copyWith(color: AppColors.textMuted),
                          ),
                        ],
                      ],
                    ),
                  ),
                  _StatusBadge(
                      color: statusColor,
                      icon: statusIcon,
                      label: statusLabel),
                ],
              ),
              const SizedBox(height: 4),
              Text(purchase.restaurantName,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: AppColors.textMuted)),
              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 10),

              // ── Code section ─────────────────────────────────────────────
              if (purchase.status == PurchaseStatus.pendingPayment) ...[
                // Payment instructions
                _PaymentInfoSection(restaurantId: purchase.restaurantId),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: AppColors.warning.withValues(alpha: 0.3)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.info_outline,
                          size: 14, color: AppColors.warning),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Pay via Mobile Money then wait for restaurant confirmation.',
                          style: TextStyle(
                              fontSize: 12, color: AppColors.warning),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                // Cancel order button (only if not yet rejected)
                if (!purchase.wasPaymentRejected)
                  _cancelling
                      ? const SizedBox(
                          height: 36,
                          child: Center(
                              child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2))),
                        )
                      : OutlinedButton.icon(
                          onPressed: () => _cancelOrder(context),
                          icon: const Icon(Icons.cancel_outlined, size: 16),
                          label: const Text('Cancel Order'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.error,
                            side:
                                const BorderSide(color: AppColors.error),
                            minimumSize:
                                const Size(double.infinity, 36),
                          ),
                        ),
                const SizedBox(height: 4),
                // Show Dispute button when payment was explicitly rejected
                if (purchase.wasPaymentRejected) ...[
                  _DisputeButton(purchase: purchase),
                  const SizedBox(height: 10),
                ],
              ] else if (purchase.status == PurchaseStatus.expired &&
                  purchase.wasPaymentRejected) ...[
                // Also show on expired tab when rejected
                _DisputeButton(purchase: purchase),
                const SizedBox(height: 10),
              ] else if (purchase.status == PurchaseStatus.active) ...[
                if (purchase.activeCode != null) ...[
                  // Customer has an unused code — show progress only.
                  _CodesProgressRow(purchase: purchase),
                ] else if (purchase.canGenerateNextCode) ...[
                  _GenerateCodeButton(
                    isLoading: _generatingCodes,
                    mealNumber: purchase.usedCodes.length + 1,
                    quantity: purchase.quantity,
                    isFirst: !purchase.hasGeneratedCodes,
                    onTap: _generatingCodes ? null : _generateCode,
                  ),
                ] else if (purchase.cooldownSecondsRemaining > 0) ...[
                  _CooldownCountdown(purchase: purchase),
                ] else if (purchase.hasGeneratedCodes) ...[
                  _CodesProgressRow(purchase: purchase),
                ],
                const SizedBox(height: 10),
              ] else if (purchase.status == PurchaseStatus.redeemed) ...[
                Row(
                  children: [
                    const Icon(Icons.verified, size: 14, color: AppColors.info),
                    const SizedBox(width: 4),
                    Text(
                      'All ${purchase.quantity} meal${purchase.quantity > 1 ? 's' : ''} redeemed'
                      '${purchase.lastRedeemedAt != null ? ' · ${DateFormat('d MMM').format(purchase.lastRedeemedAt!)}' : ''}',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: AppColors.info),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
              ],

              // Meta row
              Row(
                children: [
                  const Icon(Icons.calendar_today_outlined,
                      size: 12, color: AppColors.textMuted),
                  const SizedBox(width: 4),
                  Text(
                    dateFmt.format(purchase.purchasedAt),
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: AppColors.textMuted),
                  ),
                  const Spacer(),
                  Text(
                    'RWF ${currFmt.format(purchase.amountPaid)}',
                    style: theme.textTheme.labelMedium?.copyWith(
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
  }
}

// ── Code progress row on tile ─────────────────────────────────────────────────
class _CodesProgressRow extends StatelessWidget {
  final PurchaseModel purchase;
  const _CodesProgressRow({required this.purchase});

  @override
  Widget build(BuildContext context) {
    final remaining = purchase.remainingCount;
    final firstUnused = purchase.redemptionCodes
        .where((c) => !purchase.isCodeUsed(c))
        .firstOrNull;

    if (remaining == 0 || firstUnused == null) {
      return Row(
        children: [
          const Icon(Icons.verified, size: 14, color: AppColors.info),
          const SizedBox(width: 6),
          Text('All codes redeemed',
              style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.info,
                  fontWeight: FontWeight.w600)),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '$remaining of ${purchase.quantity} meal${purchase.quantity > 1 ? 's' : ''} remaining',
              style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.success,
                  fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            Text('Tap to view code',
                style: const TextStyle(
                    fontSize: 11, color: AppColors.textMuted)),
          ],
        ),
        if (purchase.isSubscription && purchase.mealsPerDay > 0) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(
                Icons.today_outlined,
                size: 12,
                color: purchase.canRedeemToday
                    ? AppColors.success
                    : AppColors.error,
              ),
              const SizedBox(width: 4),
              Text(
                'Today: ${purchase.todayRedemptions}/${purchase.mealsPerDay} meals',
                style: TextStyle(
                  fontSize: 11,
                  color: purchase.canRedeemToday
                      ? AppColors.success
                      : AppColors.error,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (!purchase.canRedeemToday) ...[
                const SizedBox(width: 6),
                const Text(
                  '· limit reached',
                  style: TextStyle(fontSize: 11, color: AppColors.error),
                ),
              ],
            ],
          ),
        ],
        const SizedBox(height: 6),
        // Show first unused code inline
        GestureDetector(
          onTap: () {
            Clipboard.setData(ClipboardData(text: firstUnused));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Code copied to clipboard'),
                duration: Duration(seconds: 2),
                behavior: SnackBarBehavior.floating,
              ),
            );
          },
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.codeBackground,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  firstUnused,
                  style: TextStyle(fontFamily: 'monospace',
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.codeText,
                    letterSpacing: 4,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.copy, size: 14, color: AppColors.textMuted),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ── Restaurant payment info for pending orders ────────────────────────────────
class _PaymentInfoSection extends ConsumerWidget {
  final String restaurantId;
  const _PaymentInfoSection({required this.restaurantId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final restaurantAsync =
        ref.watch(restaurantPaymentInfoProvider(restaurantId));
    return restaurantAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (r) {
        if (r == null) return const SizedBox.shrink();
        final hasMtn = r.mtnMomoNumber != null;
        final hasAirtel = r.airtelMoneyNumber != null;
        if (!hasMtn && !hasAirtel) return const SizedBox.shrink();
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.info.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.info.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.mobile_friendly, size: 13, color: AppColors.info),
                  SizedBox(width: 6),
                  Text('Payment Details',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: AppColors.info)),
                ],
              ),
              const SizedBox(height: 6),
              if (r.paymentAccountName != null)
                Text('Account: ${r.paymentAccountName}',
                    style: const TextStyle(fontSize: 12)),
              if (hasMtn) ...[
                const SizedBox(height: 2),
                Text('MTN MoMo: ${r.mtnMomoNumber}',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600)),
              ],
              if (hasAirtel) ...[
                const SizedBox(height: 2),
                Text('Airtel Money: ${r.airtelMoneyNumber}',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600)),
              ],
            ],
          ),
        );
      },
    );
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────
class _StatusBadge extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String label;

  const _StatusBadge(
      {required this.color, required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 11, color: color, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _GenerateCodeButton extends StatelessWidget {
  final bool isLoading;
  final bool isFirst;
  final int mealNumber;
  final int quantity;
  final VoidCallback? onTap;

  const _GenerateCodeButton({
    required this.isLoading,
    required this.mealNumber,
    required this.quantity,
    required this.isFirst,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final label = isLoading
        ? 'Generating...'
        : isFirst
            ? (quantity > 1 ? 'Generate Meal 1 Code' : 'Generate My Code')
            : 'Generate Code for Meal $mealNumber';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.primary, Color(0xFFD32F2F)],
          ),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.35),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2),
              )
            else
              const Icon(Icons.qr_code_2_rounded,
                  color: Colors.white, size: 22),
            const SizedBox(width: 10),
            Text(
              label,
              style: GoogleFonts.lato(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Purchase Detail Sheet (public — used by my_purchases_screen too) ──────────
class PurchaseDetailSheet extends StatelessWidget {
  final PurchaseModel purchase;

  const PurchaseDetailSheet({super.key, required this.purchase});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currFmt = NumberFormat('#,##0', 'en_US');
    final dateFmt = DateFormat('d MMM yyyy');
    final timeFmt = DateFormat('d MMM yyyy, HH:mm');
    final p = purchase;

    Color statusColor;
    IconData statusIcon;
    String statusLabel;
    switch (p.status) {
      case PurchaseStatus.pendingPayment:
        statusColor = AppColors.warning;
        statusIcon = Icons.pending_outlined;
        statusLabel = 'Awaiting Confirmation';
      case PurchaseStatus.active:
        statusColor = AppColors.success;
        statusIcon = Icons.check_circle;
        statusLabel = 'Active';
      case PurchaseStatus.redeemed:
        statusColor = AppColors.info;
        statusIcon = Icons.verified;
        statusLabel = 'Fully Redeemed';
      case PurchaseStatus.expired:
        statusColor = AppColors.textMuted;
        statusIcon = Icons.cancel_outlined;
        statusLabel = 'Expired';
    }

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (_, scrollCtrl) => Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius:
              const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 40),
          children: [
            // Drag handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Header
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.packageTitle,
                        style: theme.textTheme.headlineLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.storefront_outlined,
                              size: 13, color: AppColors.textMuted),
                          const SizedBox(width: 4),
                          Text(
                            p.restaurantName,
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                _StatusBadge(
                    color: statusColor,
                    icon: statusIcon,
                    label: statusLabel),
              ],
            ),
            const SizedBox(height: 20),

            // Info grid
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                children: [
                  _InfoRow(
                    icon: Icons.payments_outlined,
                    label: 'Amount Paid',
                    value: 'RWF ${currFmt.format(p.amountPaid)}',
                    valueColor: AppColors.primary,
                  ),
                  const Divider(height: 20),
                  _InfoRow(
                    icon: Icons.shopping_bag_outlined,
                    label: 'Quantity',
                    value:
                        '${p.quantity} meal${p.quantity > 1 ? 's' : ''}',
                  ),
                  if (p.quantity > 1 && p.hasGeneratedCodes) ...[
                    const Divider(height: 20),
                    _InfoRow(
                      icon: Icons.qr_code_scanner,
                      label: 'Redeemed',
                      value: '${p.redeemedCount} of ${p.quantity}',
                      valueColor: p.isFullyRedeemed
                          ? AppColors.info
                          : AppColors.success,
                    ),
                  ],
                  const Divider(height: 20),
                  _InfoRow(
                    icon: Icons.calendar_today_outlined,
                    label: 'Purchased',
                    value: dateFmt.format(p.purchasedAt),
                  ),
                  const Divider(height: 20),
                  _InfoRow(
                    icon: Icons.timer_outlined,
                    label: 'Expires',
                    value: dateFmt.format(p.expiresAt),
                    valueColor: p.expiresAt.isBefore(DateTime.now())
                        ? AppColors.error
                        : null,
                  ),
                  if (p.lastRedeemedAt != null) ...[
                    const Divider(height: 20),
                    _InfoRow(
                      icon: Icons.verified,
                      label: 'Last Redeemed',
                      value: timeFmt.format(p.lastRedeemedAt!),
                      valueColor: AppColors.info,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ── Codes section ────────────────────────────────────────────
            if (p.status == PurchaseStatus.active &&
                !p.hasGeneratedCodes) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.secondary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: AppColors.secondary.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.qr_code_2_rounded,
                        color: AppColors.secondary, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Go to the Active tab and tap "Generate Code" when you\'re at the restaurant to get one code per meal.',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: AppColors.textMuted),
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (p.hasGeneratedCodes) ...[
              if (p.quantity > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      const Icon(Icons.restaurant_menu, size: 14,
                          color: AppColors.textMuted),
                      const SizedBox(width: 6),
                      Text(
                        '${p.redeemedCount} of ${p.quantity} meals redeemed',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
              if (p.activeCode != null) ...[
                Text(
                  p.quantity > 1
                      ? 'Current Code — Meal ${p.redeemedCount + 1}'
                      : 'Your Code',
                  style: theme.textTheme.labelMedium
                      ?.copyWith(color: AppColors.textMuted),
                ),
                const SizedBox(height: 10),
                _CodeCard(
                  code: p.activeCode!,
                  mealNumber: p.redeemedCount + 1,
                  isUsed: false,
                  context: context,
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.info.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: AppColors.info.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.verified,
                          color: AppColors.info, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          p.isFullyRedeemed
                              ? 'All ${p.quantity} meal${p.quantity > 1 ? 's' : ''} have been redeemed.'
                              : 'No active code — go to Active tab to generate the next code.',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: AppColors.textMuted),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

// ── Per-code card in detail sheet ─────────────────────────────────────────────
class _CodeCard extends StatelessWidget {
  final String code;
  final int mealNumber;
  final bool isUsed;
  final BuildContext context;

  const _CodeCard({
    required this.code,
    required this.mealNumber,
    required this.isUsed,
    required this.context,
  });

  @override
  Widget build(BuildContext ctx) {
    final theme = Theme.of(ctx);
    return Opacity(
      opacity: isUsed ? 0.55 : 1.0,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isUsed
              ? Colors.grey.shade100
              : AppColors.codeBackground,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isUsed
                ? Colors.grey.shade300
                : AppColors.codeText.withValues(alpha: 0.3),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Meal $mealNumber',
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: AppColors.textMuted),
                ),
                const Spacer(),
                if (isUsed)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.info.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(Icons.verified, size: 12, color: AppColors.info),
                        SizedBox(width: 4),
                        Text('Used',
                            style: TextStyle(
                                fontSize: 11,
                                color: AppColors.info,
                                fontWeight: FontWeight.bold)),
                      ],
                    ),
                  )
                else
                  GestureDetector(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: code));
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(
                          content: Text('Code copied!'),
                          behavior: SnackBarBehavior.floating,
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                    child: const Icon(Icons.copy,
                        size: 16, color: AppColors.textMuted),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              code,
              style: TextStyle(fontFamily: 'monospace',
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: isUsed ? AppColors.textMuted : AppColors.codeText,
                letterSpacing: 6,
              ),
            ),
            if (!isUsed) ...[
              const SizedBox(height: 12),
              Center(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: QrImageView(
                    data: 'DINEIX:$code',
                    version: QrVersions.auto,
                    size: 140,
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Dispute button ────────────────────────────────────────────────────────────
class _DisputeButton extends StatelessWidget {
  final PurchaseModel purchase;
  const _DisputeButton({required this.purchase});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push(
        AppRoutes.disputePath(purchase.id),
        extra: purchase,
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.flag_outlined, size: 16, color: AppColors.error),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Payment rejected — tap to dispute this charge',
                style: const TextStyle(fontSize: 12, color: AppColors.error),
              ),
            ),
            const Icon(Icons.chevron_right, size: 16, color: AppColors.error),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.textMuted),
        const SizedBox(width: 10),
        Text(label,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: AppColors.textMuted)),
        const Spacer(),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

// ── Cooldown countdown — ticks every second until the customer can generate
// the next code on a multi-meal purchase.
class _CooldownCountdown extends StatefulWidget {
  final PurchaseModel purchase;
  const _CooldownCountdown({required this.purchase});

  @override
  State<_CooldownCountdown> createState() => _CooldownCountdownState();
}

class _CooldownCountdownState extends State<_CooldownCountdown> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (widget.purchase.cooldownSecondsRemaining == 0) _ticker?.cancel();
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String _format(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secs = widget.purchase.cooldownSecondsRemaining;
    final mealNumber = widget.purchase.usedCodes.length + 1;
    final total = widget.purchase.quantity;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.hourglass_top_outlined,
              size: 20, color: AppColors.warning),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  total > 1
                      ? 'Next code (meal $mealNumber of $total) in'
                      : 'Next code in',
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: AppColors.warning),
                ),
                const SizedBox(height: 2),
                Text(
                  _format(secs),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.warning,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
