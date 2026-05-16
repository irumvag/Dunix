import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../providers/auth_provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/cloudinary_storage_service.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../models/user_model.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _bizNameCtrl = TextEditingController();
  final _bizRegCtrl = TextEditingController();

  UserRole _selectedRole = UserRole.user;
  bool _obscurePass = true;
  bool _isLoading = false;
  String? _errorMessage;
  File? _businessDoc;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    _bizNameCtrl.dispose();
    _bizRegCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDocument() async {
    final picker = ImagePicker();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a Photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final picked = await picker.pickImage(
        source: source, imageQuality: 80, maxWidth: 1200);
    if (picked != null && mounted) {
      setState(() => _businessDoc = File(picked.path));
    }
  }

  Future<void> _register() async {
    // Clear previous error
    setState(() => _errorMessage = null);

    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedRole == UserRole.owner && _businessDoc == null) {
      setState(() =>
          _errorMessage = 'Please upload your business registration document.');
      return;
    }

    setState(() => _isLoading = true);
    try {
      await ref.read(authProvider.notifier).register(
            _nameCtrl.text.trim(),
            _emailCtrl.text.trim(),
            _passCtrl.text,
            _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
            _selectedRole,
            businessName: _selectedRole == UserRole.owner
                ? _bizNameCtrl.text.trim()
                : null,
            businessRegistrationNumber: _selectedRole == UserRole.owner
                ? _bizRegCtrl.text.trim()
                : null,
            // Upload happens AFTER register so we have a valid uid for the
            // storage path and the user is signed in.
            businessDocumentUrl: null,
          );

      // Owner accounts: upload the business doc to Firebase Storage and patch
      // the user record with the resulting download URL.
      if (_selectedRole == UserRole.owner && _businessDoc != null) {
        final uid = ref.read(authProvider).user?.id;
        if (uid != null) {
          final url = await CloudinaryStorageService.uploadBusinessDocument(
              uid, _businessDoc!);
          await FirebaseFirestore.instance.collection('users').doc(uid).update({
            'businessDocumentUrl': url,
            'businessDocumentUploadedAt': DateTime.now().toIso8601String(),
          });
        }
      }

      // For owner accounts: show pending-approval dialog (navigation is
      // handled by GoRouter redirect after the state change, but owners land
      // on a pending screen — show an informational dialog first).
      if (mounted && _selectedRole == UserRole.owner) {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Row(
              children: [
                Icon(Icons.hourglass_top_rounded,
                    color: AppColors.warning, size: 22),
                SizedBox(width: 8),
                Text('Account Under Review'),
              ],
            ),
            content: const Text(
              'Your restaurant owner account has been created successfully.\n\n'
              'An admin will review your business documents and approve your '
              'account. You will be notified once reviewed.\n\n'
              'You can log in now and check back later.',
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Got it'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        // Friendly error messages
        String msg = e.toString();
        if (msg.contains('email-already-in-use') ||
            msg.contains('email_taken') ||
            msg.toLowerCase().contains('already in use')) {
          msg = 'This email is already registered. Try signing in instead.';
        } else if (msg.contains('weak-password') ||
            msg.contains('weak_password')) {
          msg = 'Password is too weak. Use at least 6 characters.';
        } else if (msg.contains('network') || msg.contains('Network')) {
          msg = 'No internet connection. Please try again.';
        } else if (msg.startsWith('Exception: ')) {
          msg = msg.replaceFirst('Exception: ', '');
        }
        setState(() => _errorMessage = msg);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Stack(
      children: [
        Scaffold(
          appBar: AppBar(
            title: const Text('Create Account'),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios),
              onPressed: () => context.pop(),
            ),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Join Duneix', style: theme.textTheme.displaySmall),
                  const SizedBox(height: 4),
                  Text('Create your account to get started',
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: AppColors.textMuted)),
                  const SizedBox(height: 20),

                  // ── Inline error banner ─────────────────────────────────
                  if (_errorMessage != null) ...[
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: AppColors.error.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.error_outline,
                              color: AppColors.error, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: AppColors.error),
                            ),
                          ),
                          GestureDetector(
                            onTap: () =>
                                setState(() => _errorMessage = null),
                            child: const Icon(Icons.close,
                                size: 16, color: AppColors.error),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  const SizedBox(height: 8),

              // ── Personal details ────────────────────────────────────────
              TextFormField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Full Name',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) => (v == null || v.trim().length < 2)
                    ? 'Enter your full name'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Email Address',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Email is required';
                  if (!v.contains('@')) return 'Enter a valid email';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Phone Number (optional)',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _passCtrl,
                obscureText: _obscurePass,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePass
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined),
                    onPressed: () =>
                        setState(() => _obscurePass = !_obscurePass),
                  ),
                ),
                validator: (v) {
                  if (v == null || v.length < 6) {
                    return 'Password must be at least 6 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _confirmCtrl,
                obscureText: true,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Confirm Password',
                  prefixIcon: Icon(Icons.lock_outline),
                ),
                validator: (v) =>
                    v != _passCtrl.text ? 'Passwords do not match' : null,
              ),
              const SizedBox(height: 24),

              // ── Role selector ───────────────────────────────────────────
              Text('I want to…', style: theme.textTheme.labelLarge),
              const SizedBox(height: 10),
              Row(
                children: [
                  _roleChip(UserRole.user, 'Browse & Buy',
                      Icons.shopping_bag_outlined),
                  const SizedBox(width: 10),
                  _roleChip(UserRole.owner, 'Sell Packages',
                      Icons.restaurant_outlined),
                ],
              ),

              // ── Owner KYC section ───────────────────────────────────────
              if (_selectedRole == UserRole.owner) ...[
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: AppColors.warning.withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.business_center_outlined,
                              color: AppColors.warning, size: 18),
                          const SizedBox(width: 8),
                          Text('Business Verification',
                              style: theme.textTheme.labelLarge?.copyWith(
                                  color: AppColors.warning,
                                  fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Required for admin approval. Submit your official '
                        'business registration document (RDB certificate or equivalent).',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: AppColors.textMuted),
                      ),
                      const SizedBox(height: 16),

                      // Business name
                      TextFormField(
                        controller: _bizNameCtrl,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Business / Company Name',
                          prefixIcon: Icon(Icons.storefront_outlined),
                        ),
                        validator: (v) {
                          if (_selectedRole == UserRole.owner &&
                              (v == null || v.trim().isEmpty)) {
                            return 'Business name is required';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),

                      // Registration number
                      TextFormField(
                        controller: _bizRegCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Registration Number (e.g. RDB ID)',
                          prefixIcon: Icon(Icons.numbers_outlined),
                        ),
                        validator: (v) {
                          if (_selectedRole == UserRole.owner &&
                              (v == null || v.trim().isEmpty)) {
                            return 'Registration number is required';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),

                      // Document upload tile
                      GestureDetector(
                        onTap: _pickDocument,
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _businessDoc != null
                                ? AppColors.success.withValues(alpha: 0.08)
                                : theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _businessDoc != null
                                  ? AppColors.success.withValues(alpha: 0.5)
                                  : Colors.grey.shade300,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: (_businessDoc != null
                                          ? AppColors.success
                                          : AppColors.primary)
                                      .withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  _businessDoc != null
                                      ? Icons.check_circle_outline
                                      : Icons.upload_file_outlined,
                                  color: _businessDoc != null
                                      ? AppColors.success
                                      : AppColors.primary,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _businessDoc != null
                                          ? 'Document uploaded'
                                          : 'Upload Registration Document',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                        color: _businessDoc != null
                                            ? AppColors.success
                                            : AppColors.primary,
                                      ),
                                    ),
                                    Text(
                                      _businessDoc != null
                                          ? _businessDoc!.path
                                              .split(Platform.pathSeparator)
                                              .last
                                          : 'Photo or scan of your certificate',
                                      style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textMuted),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right,
                                color: AppColors.textMuted,
                                size: 18,
                              ),
                            ],
                          ),
                        ),
                      ),

                      if (_businessDoc != null) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(
                            _businessDoc!,
                            height: 140,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.secondary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline,
                          size: 14, color: AppColors.warning),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Owner accounts require admin approval. '
                          'You will be notified once reviewed.',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: AppColors.warning),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 32),

              PrimaryButton(
                label: 'Create Account',
                onPressed: _register,
                isLoading: _isLoading,
                icon: Icons.person_add_outlined,
              ),
              const SizedBox(height: 16),

              Center(
                child: TextButton(
                  onPressed: () => context.pop(),
                  child: RichText(
                    text: TextSpan(
                      text: 'Already have an account? ',
                      style: theme.textTheme.bodyMedium,
                      children: [
                        TextSpan(
                          text: 'Sign In',
                          style: TextStyle(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
        ),

        // ── Full-screen loading overlay ─────────────────────────────────────
        if (_isLoading)
          Container(
            color: Colors.black.withValues(alpha: 0.45),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 32, vertical: 28),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 20,
                    )
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 42,
                      height: 42,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Creating your account…',
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _roleChip(UserRole role, String label, IconData icon) {
    final selected = _selectedRole == role;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedRole = role),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.primary : Colors.grey.shade300,
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon,
                  size: 18, color: selected ? Colors.white : Colors.grey),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : Colors.grey.shade700,
                  fontWeight:
                      selected ? FontWeight.bold : FontWeight.normal,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
