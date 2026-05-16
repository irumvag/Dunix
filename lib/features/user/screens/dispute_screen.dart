import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/cloudinary_storage_service.dart';
import '../../../models/purchase_model.dart';
import '../../../models/dispute_model.dart';
import '../../../services/dispute_service.dart';
import '../../auth/providers/auth_provider.dart';

// ── Provider ───────────────────────────────────────────────────────────────────
final _disputeServiceProvider = Provider<DisputeService>(
  (_) => buildDisputeService(),
);

String _friendlyDisputeErr(Object e) {
  String msg = e.toString();
  if (msg.startsWith('Exception: ')) msg = msg.substring(11);
  if (msg.contains('permission-denied') || msg.contains('PERMISSION_DENIED')) {
    return 'Permission denied. Please sign in and try again.';
  }
  if (msg.contains('network') || msg.contains('unavailable')) {
    return 'Network error. Check your connection and try again.';
  }
  return 'Failed to submit dispute: $msg';
}

/// Screen shown when a customer's payment was rejected.
/// They can attach a proof screenshot and write an explanation,
/// then submit to admin for review.
class DisputeScreen extends ConsumerStatefulWidget {
  /// The purchase that was rejected.
  final PurchaseModel purchase;

  const DisputeScreen({super.key, required this.purchase});

  @override
  ConsumerState<DisputeScreen> createState() => _DisputeScreenState();
}

class _DisputeScreenState extends ConsumerState<DisputeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _noteCtrl = TextEditingController();
  File? _proofImage;
  bool _submitting = false;
  bool _submitted = false;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (picked != null && mounted) {
      setState(() => _proofImage = File(picked.path));
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _submitting = true);
    try {
      final user = ref.read(authProvider).user!;
      final p = widget.purchase;
      final disputeId = FirebaseFirestore.instance.collection('disputes').doc().id;

      String? proofUrl;
      if (_proofImage != null) {
        proofUrl = await CloudinaryStorageService.uploadDisputeProof(
          user.id,
          disputeId,
          _proofImage!,
        );
      }

      final dispute = DisputeModel(
        id: disputeId,
        purchaseId: p.id,
        customerId: user.id,
        customerName: user.name,
        customerEmail: user.email,
        ownerId: '',            // resolved by service from purchase.restaurantId
        restaurantId: p.restaurantId,
        restaurantName: p.restaurantName,
        packageTitle: p.packageTitle,
        amountPaid: p.amountPaid,
        proofImageUrl: proofUrl,
        customerNote: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
        createdAt: DateTime.now(),
      );

      await ref.read(_disputeServiceProvider).submitDispute(dispute);

      if (mounted) setState(() => _submitted = true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_friendlyDisputeErr(e)),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Dispute Payment')),
      body: _submitted ? _buildSuccessView(theme) : _buildForm(theme),
    );
  }

  // ── Success state ─────────────────────────────────────────────────────────────
  Widget _buildSuccessView(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle_outline,
                  size: 48, color: AppColors.success),
            ),
            const SizedBox(height: 24),
            Text('Dispute Submitted',
                style: theme.textTheme.headlineMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Text(
              'Our admin team will review your claim and payment proof. '
              'You will be notified of the outcome.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: AppColors.textMuted),
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: () => context.pop(),
              child: const Text('Back to Purchases'),
            ),
          ],
        ),
      ),
    );
  }

  // ── Form ──────────────────────────────────────────────────────────────────────
  Widget _buildForm(ThemeData theme) {
    final p = widget.purchase;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Info card ────────────────────────────────────────────────────
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.error.withValues(alpha: 0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.cancel_outlined,
                          color: AppColors.error, size: 18),
                      const SizedBox(width: 8),
                      Text('Payment Rejected',
                          style: theme.textTheme.labelLarge
                              ?.copyWith(color: AppColors.error)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(p.packageTitle,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  Text(p.restaurantName,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: AppColors.textMuted)),
                  const SizedBox(height: 4),
                  Text(
                    'RWF ${p.amountPaid.toStringAsFixed(0)}',
                    style: theme.textTheme.labelLarge
                        ?.copyWith(color: AppColors.primary),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            Text(
              'Submit a Dispute',
              style: theme.textTheme.headlineMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              'If you believe you made the correct payment, attach your proof '
              'and describe what happened. Our team will investigate.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: AppColors.textMuted),
            ),
            const SizedBox(height: 24),

            // ── Proof image picker ───────────────────────────────────────────
            Text('Payment Proof Screenshot',
                style: theme.textTheme.labelLarge),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: _pickImage,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 160,
                decoration: BoxDecoration(
                  color: _proofImage != null
                      ? Colors.transparent
                      : theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _proofImage != null
                        ? AppColors.success.withValues(alpha: 0.4)
                        : theme.dividerColor,
                    width: 1.5,
                  ),
                ),
                child: _proofImage != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(13),
                        child: Stack(
                          children: [
                            Image.file(_proofImage!,
                                width: double.infinity,
                                height: double.infinity,
                                fit: BoxFit.cover),
                            Positioned(
                              top: 8,
                              right: 8,
                              child: GestureDetector(
                                onTap: () =>
                                    setState(() => _proofImage = null),
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    color: Colors.black54,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.close,
                                      color: Colors.white, size: 16),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.add_photo_alternate_outlined,
                              size: 40, color: AppColors.textMuted),
                          const SizedBox(height: 8),
                          Text('Tap to select screenshot',
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: AppColors.textMuted)),
                          const SizedBox(height: 2),
                          Text('MoMo receipt, bank transfer proof, etc.',
                              style: theme.textTheme.labelSmall
                                  ?.copyWith(color: AppColors.textMuted)),
                        ],
                      ),
              ),
            ),

            const SizedBox(height: 20),

            // ── Note ─────────────────────────────────────────────────────────
            Text('Your Explanation', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            TextFormField(
              controller: _noteCtrl,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(
                hintText:
                    'e.g. "I sent RWF 5,000 to 078XXXXXXX on 9 May at 10:35 AM. '
                    'The restaurant said they didn\'t receive it."',
              ),
              validator: (v) {
                if (v == null || v.trim().length < 10) {
                  return 'Please describe what happened (at least 10 characters)';
                }
                return null;
              },
            ),

            const SizedBox(height: 32),

            // ── Submit ───────────────────────────────────────────────────────
            ElevatedButton.icon(
              onPressed: _submitting ? null : _submit,
              icon: _submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2),
                    )
                  : const Icon(Icons.send_outlined),
              label: Text(_submitting ? 'Submitting…' : 'Submit Dispute'),
            ),
          ],
        ),
      ),
    );
  }
}
