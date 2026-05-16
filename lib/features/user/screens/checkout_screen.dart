import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../providers/purchase_provider.dart';
import '../providers/restaurant_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../models/meal_package_model.dart';
import '../../../models/purchase_model.dart';
import '../../../models/restaurant_model.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/router/app_router.dart';
import '../../../core/services/fcm_service.dart';
import '../../../core/widgets/primary_button.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  final MealPackageModel package;
  final int quantity;

  const CheckoutScreen({super.key, required this.package, this.quantity = 1});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen>
    with SingleTickerProviderStateMixin {
  bool _isLoading = false;
  PurchaseModel? _completedPurchase;
  RestaurantModel? _restaurant;
  bool _loadingRestaurant = true;
  bool _restaurantLoadError = false;
  late AnimationController _checkAnim;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _checkAnim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600));
    _scaleAnim = CurvedAnimation(parent: _checkAnim, curve: Curves.elasticOut);
    _fetchRestaurant();
  }

  @override
  void dispose() {
    _checkAnim.dispose();
    super.dispose();
  }

  Future<void> _fetchRestaurant() async {
    try {
      final service = ref.read(restaurantServiceProvider);
      final r = await service.getRestaurantById(widget.package.restaurantId);
      if (mounted) setState(() { _restaurant = r; _loadingRestaurant = false; });
    } catch (_) {
      if (mounted) setState(() { _loadingRestaurant = false; _restaurantLoadError = true; });
    }
  }

  Future<void> _confirmPurchase() async {
    setState(() => _isLoading = true);
    try {
      final userId = ref.read(authProvider).user!.id;
      final purchase = await ref
          .read(purchaseServiceProvider)
          .createPurchase(widget.package, userId, quantity: widget.quantity);

      ref.read(purchaseProvider.notifier).addPurchase(purchase);
      await FcmService.notifyPurchaseConfirmed(purchase.packageTitle);

      setState(() => _completedPurchase = purchase);
      unawaited(_checkAnim.forward());
      unawaited(HapticFeedback.heavyImpact());
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString()),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _completedPurchase != null
        ? _buildSuccess(context, _completedPurchase!)
        : _buildConfirm(context);
  }

  // ── Success screen ──────────────────────────────────────────────────────────
  Widget _buildSuccess(BuildContext context, PurchaseModel purchase) {
    final theme = Theme.of(context);
    final hasPaymentInfo = _restaurant?.mtnMomoNumber != null ||
        _restaurant?.airtelMoneyNumber != null;
    final currFmt = NumberFormat('#,##0', 'en_US');
    final totalStr = 'RWF ${currFmt.format(purchase.amountPaid)}';

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),

              // Animated checkmark
              Center(
                child: ScaleTransition(
                  scale: _scaleAnim,
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      color: AppColors.success,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.success.withValues(alpha: 0.35),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.check_rounded,
                        color: Colors.white, size: 48),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              Center(
                child: Text('Order Placed!',
                    style: theme.textTheme.displaySmall
                        ?.copyWith(color: AppColors.success)),
              ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  '"${purchase.packageTitle}" at ${purchase.restaurantName}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: AppColors.textMuted),
                ),
              ),
              const SizedBox(height: 28),

              // ── Payment instructions ──────────────────────────────────────
              if (hasPaymentInfo) ...[
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppColors.primary.withValues(alpha: 0.08),
                        AppColors.secondary.withValues(alpha: 0.05),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.2)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.mobile_friendly,
                                color: AppColors.primary, size: 18),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Complete Your Payment',
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Amount due
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            vertical: 10, horizontal: 14),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          children: [
                            const Text('Amount to Send',
                                style: TextStyle(
                                    color: Colors.white70, fontSize: 12)),
                            const SizedBox(height: 4),
                            Text(
                              totalStr,
                              style: GoogleFonts.lato(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Payment numbers
                      if (_restaurant?.paymentAccountName != null) ...[
                        _PayInfoRow(
                          icon: Icons.person_outline,
                          label: 'Account Name',
                          value: _restaurant!.paymentAccountName!,
                          copyable: false,
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (_restaurant?.mtnMomoNumber != null) ...[
                        _PayInfoRow(
                          icon: Icons.phone_outlined,
                          label: 'MTN Mobile Money',
                          value: _restaurant!.mtnMomoNumber!,
                          highlight: true,
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (_restaurant?.airtelMoneyNumber != null) ...[
                        _PayInfoRow(
                          icon: Icons.phone_outlined,
                          label: 'Airtel Money',
                          value: _restaurant!.airtelMoneyNumber!,
                          highlight: true,
                        ),
                        const SizedBox(height: 8),
                      ],

                      const SizedBox(height: 6),
                      const Divider(),
                      const SizedBox(height: 8),

                      // Step-by-step instructions
                      _StepRow(
                          step: '1',
                          text:
                              'Open your Mobile Money app (MTN or Airtel)'),
                      const SizedBox(height: 6),
                      _StepRow(
                          step: '2',
                          text: 'Send $totalStr to the number above'),
                      const SizedBox(height: 6),
                      _StepRow(
                          step: '3',
                          text:
                              'The restaurant will confirm your payment and activate your package'),
                      const SizedBox(height: 6),
                      _StepRow(
                          step: '4',
                          text:
                              'You\'ll be notified once confirmed — then generate your code at the restaurant'),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ] else ...[
                // No payment details set — show generic message
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: AppColors.warning.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline,
                          size: 18, color: AppColors.warning),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Contact the restaurant directly for payment '
                          'instructions. Once you\'ve paid, the restaurant '
                          'will confirm and activate your package.',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: AppColors.warning),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              PrimaryButton(
                label: 'View My Purchases',
                onPressed: () => context.go(AppRoutes.myPurchases),
                icon: Icons.receipt_long_outlined,
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => context.go(AppRoutes.home),
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50)),
                child: const Text('Back to Home'),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  // ── Confirm screen ──────────────────────────────────────────────────────────
  Widget _buildConfirm(BuildContext context) {
    final theme = Theme.of(context);
    final pkg = widget.package;
    final currFmt = NumberFormat('#,##0', 'en_US');
    final totalAmount = pkg.totalPrice(widget.quantity);
    final totalStr = 'RWF ${currFmt.format(totalAmount)}';
    final hasPaymentInfo = _restaurant?.mtnMomoNumber != null ||
        _restaurant?.airtelMoneyNumber != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Confirm & Pay'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios),
          onPressed: () => context.pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Order Summary', style: theme.textTheme.headlineLarge),
            const SizedBox(height: 16),

            // Package summary card
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pkg.title, style: theme.textTheme.headlineMedium),
                    const SizedBox(height: 4),
                    Text(pkg.restaurantName,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: AppColors.textMuted)),
                    const Divider(height: 20),
                    ...pkg.includedItems.map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            const Icon(Icons.circle,
                                size: 5, color: AppColors.secondary),
                            const SizedBox(width: 8),
                            Text(item, style: theme.textTheme.bodyMedium),
                          ],
                        ),
                      ),
                    ),
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Quantity', style: theme.textTheme.labelLarge),
                        Text('× ${widget.quantity}',
                            style: theme.textTheme.bodyMedium),
                      ],
                    ),
                    if (widget.quantity > 1 && pkg.discountPercent > 0) ...[
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Discount',
                              style: theme.textTheme.labelLarge?.copyWith(
                                  color: AppColors.success)),
                          Text('${pkg.discountPercent}% off',
                              style: theme.textTheme.bodyMedium
                                  ?.copyWith(color: AppColors.success)),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Total',
                            style: theme.textTheme.labelLarge
                                ?.copyWith(fontWeight: FontWeight.bold)),
                        Text(
                          totalStr,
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
            const SizedBox(height: 20),

            // ── Payment method preview ─────────────────────────────────────
            Text('Pay via Mobile Money',
                style: theme.textTheme.headlineMedium),
            const SizedBox(height: 10),

            if (_loadingRestaurant)
              const Center(
                  child: Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: CircularProgressIndicator(),
              ))
            else if (_restaurantLoadError && _restaurant == null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded,
                        size: 16, color: AppColors.warning),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Could not load payment details. You can still place your order and contact the restaurant.',
                        style:
                            TextStyle(fontSize: 12, color: AppColors.warning),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: _fetchRestaurant,
                      child: const Text('Retry',
                          style: TextStyle(
                              fontSize: 12,
                              color: AppColors.info,
                              fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              )
            else if (hasPaymentInfo) ...[
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Amount highlight
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            vertical: 12, horizontal: 16),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          children: [
                            const Text('You will send',
                                style: TextStyle(
                                    color: Colors.white70, fontSize: 12)),
                            const SizedBox(height: 4),
                            Text(
                              totalStr,
                              style: GoogleFonts.lato(
                                  color: Colors.white,
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (_restaurant?.paymentAccountName != null) ...[
                        _PayInfoRow(
                          icon: Icons.person_outline,
                          label: 'Account Name',
                          value: _restaurant!.paymentAccountName!,
                          copyable: false,
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (_restaurant?.mtnMomoNumber != null) ...[
                        _PayInfoRow(
                          icon: Icons.phone_outlined,
                          label: 'MTN Mobile Money',
                          value: _restaurant!.mtnMomoNumber!,
                          highlight: true,
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (_restaurant?.airtelMoneyNumber != null)
                        _PayInfoRow(
                          icon: Icons.phone_outlined,
                          label: 'Airtel Money',
                          value: _restaurant!.airtelMoneyNumber!,
                          highlight: true,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.info.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: AppColors.info.withValues(alpha: 0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('How it works',
                        style: theme.textTheme.labelMedium?.copyWith(
                            color: AppColors.info,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    _StepRow(
                        step: '1',
                        text:
                            'Tap "Place Order" — your order will be reserved'),
                    const SizedBox(height: 5),
                    _StepRow(
                        step: '2',
                        text:
                            'Send $totalStr via Mobile Money to the number above'),
                    const SizedBox(height: 5),
                    _StepRow(
                        step: '3',
                        text:
                            'The restaurant confirms your payment on their end'),
                    const SizedBox(height: 5),
                    _StepRow(
                        step: '4',
                        text:
                            'You get notified → generate your code → eat!'),
                  ],
                ),
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.3)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline,
                        size: 16, color: AppColors.warning),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'This restaurant hasn\'t added payment details yet. '
                        'Place your order and contact them directly to arrange payment.',
                        style: TextStyle(
                            fontSize: 12, color: AppColors.warning),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 24),

            PrimaryButton(
              label: hasPaymentInfo
                  ? 'Place Order — Pay $totalStr via MoMo'
                  : 'Place Order',
              onPressed: _isLoading ? null : _confirmPurchase,
              isLoading: _isLoading,
              icon: Icons.mobile_friendly,
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                'Your package will be activated after payment is confirmed.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: AppColors.textMuted),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

// ── Payment info row with copy button ─────────────────────────────────────────
class _PayInfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool highlight;
  final bool copyable;

  const _PayInfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.highlight = false,
    this.copyable = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: highlight
            ? AppColors.success.withValues(alpha: 0.07)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: highlight
              ? AppColors.success.withValues(alpha: 0.25)
              : Colors.grey.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        children: [
          Icon(icon,
              size: 18,
              color:
                  highlight ? AppColors.success : AppColors.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textMuted)),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(fontFamily: 'monospace',
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: highlight ? AppColors.success : null,
                    letterSpacing: 1.5,
                  ),
                ),
              ],
            ),
          ),
          if (copyable)
            GestureDetector(
              onTap: () {
                Clipboard.setData(ClipboardData(text: value));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('$label copied to clipboard'),
                    duration: const Duration(seconds: 2),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Icon(Icons.copy_outlined,
                    size: 16, color: AppColors.primary),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Step instruction row ──────────────────────────────────────────────────────
class _StepRow extends StatelessWidget {
  final String step;
  final String text;

  const _StepRow({required this.step, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: AppColors.primary,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(step,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text,
              style: const TextStyle(fontSize: 13, height: 1.4)),
        ),
      ],
    );
  }
}
