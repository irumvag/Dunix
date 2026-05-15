import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/owner_provider.dart';
import '../../../models/user_model.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/services/fcm_service.dart';
import '../../../services/purchase_service.dart';

enum _RedemptionState { idle, loading, success, error }

class RedemptionScreen extends ConsumerStatefulWidget {
  const RedemptionScreen({super.key});

  @override
  ConsumerState<RedemptionScreen> createState() => _RedemptionScreenState();
}

class _RedemptionScreenState extends ConsumerState<RedemptionScreen>
    with SingleTickerProviderStateMixin {
  final _codeCtrl = TextEditingController();
  bool _isScannerOpen = false;
  _RedemptionState _state = _RedemptionState.idle;
  String? _resultMessage;
  String? _resultPackage;
  late AnimationController _checkAnim;

  @override
  void initState() {
    super.initState();
    _checkAnim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _checkAnim.dispose();
    super.dispose();
  }

  Future<void> _validate() async {
    final code = _codeCtrl.text.trim().toUpperCase();
    if (code.length != 6) return;

    setState(() {
      _state = _RedemptionState.loading;
      _resultMessage = null;
    });

    try {
      final user = ref.read(authProvider).user!;
      String restaurantId;
      if (user.role == UserRole.worker) {
        if (user.restaurantId == null) throw const AppException('You are not assigned to a restaurant.');
        restaurantId = user.restaurantId!;
      } else {
        final rSnap = await FirebaseFirestore.instance
            .collection('restaurants')
            .where('ownerId', isEqualTo: user.id)
            .limit(1)
            .get();
        if (rSnap.docs.isEmpty) throw const AppException('No restaurant found for your account.');
        restaurantId = rSnap.docs.first.id;
      }

      final service = buildPurchaseService();
      final result = await service.redeemCode(code, restaurantId);

      await FcmService.notifyRedemptionSuccess(result.purchase.packageTitle);

      final mealProgress = result.totalMeals > 1
          ? ' · Meal ${result.mealNumber} of ${result.totalMeals}'
          : '';

      setState(() {
        _state = _RedemptionState.success;
        _resultPackage = result.purchase.packageTitle;
        _resultMessage =
            'Redeemed for ${result.purchase.restaurantName}$mealProgress';
      });
      // Refresh dashboard analytics and transaction history
      ref.invalidate(ownerAnalyticsProvider);
      ref.invalidate(recentTransactionsProvider);
      unawaited(_checkAnim.forward(from: 0));
      unawaited(HapticFeedback.heavyImpact());
    } catch (e) {
      setState(() {
        _state = _RedemptionState.error;
        _resultMessage = _friendlyError(e);
      });
      unawaited(HapticFeedback.vibrate());
    }
  }

  String _friendlyError(Object e) {
    final raw = e.toString();
    if (raw.contains('permission-denied') || raw.contains('PERMISSION_DENIED')) {
      return 'Permission denied. Ensure your account has the correct role.';
    }
    if (raw.contains('unavailable') || raw.contains('network')) {
      return 'Network error. Check your connection and try again.';
    }
    if (raw.startsWith('Exception: ')) return raw.substring(11);
    return raw;
  }

  void _reset() {
    setState(() {
      _state = _RedemptionState.idle;
      _resultMessage = null;
      _resultPackage = null;
    });
    _codeCtrl.clear();
    _checkAnim.reset();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Redeem Code'),
        automaticallyImplyLeading: false,
      ),
      body: _isScannerOpen ? _buildScanner() : _buildEntry(theme),
    );
  }

  // ── Scanner overlay ─────────────────────────────────────────────────────────
  Widget _buildScanner() {
    return Stack(
      children: [
        MobileScanner(
          onDetect: (capture) {
            final barcode = capture.barcodes.first;
            final raw = barcode.rawValue ?? '';
            // Strip 'DINEIX:' prefix if present
            final code = raw.startsWith('DINEIX:')
                ? raw.substring(7).toUpperCase()
                : raw.toUpperCase();

            if (RegExp(r'^[A-Z0-9]{6}$').hasMatch(code)) {
              _codeCtrl.text = code;
              setState(() => _isScannerOpen = false);
              _validate();
            }
          },
        ),
        // Viewfinder overlay
        Center(
          child: Container(
            width: 220,
            height: 220,
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.secondary, width: 3),
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            title: const Text('Scan QR Code',
                style: TextStyle(color: Colors.white)),
            leading: IconButton(
              icon:
                  const Icon(Icons.arrow_back_ios, color: Colors.white),
              onPressed: () => setState(() => _isScannerOpen = false),
            ),
          ),
        ),
        Positioned(
          bottom: 60,
          left: 0,
          right: 0,
          child: Center(
            child: Text(
              'Point camera at the QR code',
              style: GoogleFonts.lato(color: Colors.white, fontSize: 14),
            ),
          ),
        ),
      ],
    );
  }

  // ── Manual entry ─────────────────────────────────────────────────────────────
  Widget _buildEntry(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 16),

          // Code input
          TextField(
            controller: _codeCtrl,
            maxLength: 6,
            textCapitalization: TextCapitalization.characters,
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'monospace',
              fontSize: 32,
              fontWeight: FontWeight.bold,
              letterSpacing: 10,
              color: AppColors.primary,
            ),
            decoration: InputDecoration(
              hintText: '_ _ _ _ _ _',
              hintStyle: TextStyle(fontFamily: 'monospace',
                  fontSize: 28, letterSpacing: 8, color: Colors.grey.shade400),
              counterText: '',
              filled: true,
              fillColor: Colors.grey.shade100,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide:
                    const BorderSide(color: AppColors.primary, width: 2),
              ),
            ),
            onChanged: (v) {
              // Auto-uppercase
              final upper = v.toUpperCase();
              if (v != upper) {
                _codeCtrl.value = _codeCtrl.value.copyWith(
                  text: upper,
                  selection:
                      TextSelection.collapsed(offset: upper.length),
                );
              }
              if (upper.length == 6) _validate();
              setState(() {});
            },
          ),
          const SizedBox(height: 20),

          // Validate button
          if (_state != _RedemptionState.loading)
            PrimaryButton(
              label: 'Validate Code',
              onPressed: _codeCtrl.text.length == 6 ? _validate : null,
              icon: Icons.check_circle_outline,
            ),

          const SizedBox(height: 24),

          // Result area
          if (_state == _RedemptionState.loading)
            const CircularProgressIndicator()
          else if (_state == _RedemptionState.success)
            _buildSuccess()
          else if (_state == _RedemptionState.error)
            _buildError(),

          const SizedBox(height: 32),

          // Scan QR button
          OutlinedButton.icon(
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Scan QR Code Instead'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              side: const BorderSide(color: AppColors.primary),
            ),
            onPressed: () => setState(() => _isScannerOpen = true),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccess() {
    return AnimatedBuilder(
      animation: _checkAnim,
      builder: (_, child) => Transform.scale(
        scale: Curves.elasticOut.transform(_checkAnim.value),
        child: child,
      ),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.success, width: 1.5),
        ),
        child: Column(
          children: [
            const Icon(Icons.check_circle, size: 56, color: AppColors.success),
            const SizedBox(height: 12),
            Text(
              'Redeemed Successfully!',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.success,
                  ),
            ),
            const SizedBox(height: 4),
            Text(_resultPackage ?? '',
                style: const TextStyle(
                    color: AppColors.success, fontWeight: FontWeight.w500)),
            const SizedBox(height: 4),
            Text(_resultMessage ?? '',
                style: const TextStyle(color: AppColors.textMuted)),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _reset,
              child: const Text('Redeem Another'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError() {
    IconData icon;
    Color color;
    if (_resultMessage?.contains('expired') == true) {
      icon = Icons.timer_off;
      color = AppColors.warning;
    } else if (_resultMessage?.contains('already') == true) {
      icon = Icons.block;
      color = AppColors.info;
    } else if (_resultMessage?.contains('different') == true) {
      icon = Icons.store_mall_directory_outlined;
      color = AppColors.error;
    } else {
      icon = Icons.search_off;
      color = AppColors.error;
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Column(
        children: [
          Icon(icon, size: 48, color: color),
          const SizedBox(height: 12),
          Text(
            _resultMessage ?? 'Error',
            textAlign: TextAlign.center,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: _reset,
            style: OutlinedButton.styleFrom(foregroundColor: color),
            child: const Text('Try Again'),
          ),
        ],
      ),
    );
  }
}
