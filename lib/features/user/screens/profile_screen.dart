import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/providers/theme_provider.dart';
import '../../../core/router/app_router.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../models/user_model.dart';
import '../../../models/restaurant_model.dart';
import '../providers/restaurant_provider.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _businessNameCtrl;
  late TextEditingController _businessRegCtrl;
  late TextEditingController _mtnCtrl;
  late TextEditingController _airtelCtrl;
  late TextEditingController _payAccountNameCtrl;
  bool _isEditing = false;
  bool _isSaving = false;
  // Controllers are pre-filled from ownerRestaurantProvider; no local
  // _ownerRestaurant field is needed — use the shared provider instead.
  bool _paymentControllersReady = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authProvider).user;
    _nameCtrl = TextEditingController(text: user?.name ?? '');
    _phoneCtrl = TextEditingController(text: user?.phone ?? '');
    _businessNameCtrl =
        TextEditingController(text: user?.businessName ?? '');
    _businessRegCtrl = TextEditingController(
        text: user?.businessRegistrationNumber ?? '');
    _mtnCtrl = TextEditingController();
    _airtelCtrl = TextEditingController();
    _payAccountNameCtrl = TextEditingController();
    // Pre-fill payment controllers if restaurant is already loaded
    if (user?.role == UserRole.owner) {
      ref.read(ownerRestaurantProvider).whenData((r) {
        if (r != null && mounted) _fillPaymentControllers(r);
      });
    }
  }

  void _fillPaymentControllers(RestaurantModel r) {
    _mtnCtrl.text = r.mtnMomoNumber ?? '';
    _airtelCtrl.text = r.airtelMoneyNumber ?? '';
    _payAccountNameCtrl.text = r.paymentAccountName ?? '';
    if (!_paymentControllersReady) setState(() => _paymentControllersReady = true);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _businessNameCtrl.dispose();
    _businessRegCtrl.dispose();
    _mtnCtrl.dispose();
    _airtelCtrl.dispose();
    _payAccountNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _savePaymentDetails() async {
    final restaurantAsync = ref.read(ownerRestaurantProvider);
    final restaurant = restaurantAsync.value;
    if (restaurant == null) {
      // Provider still loading or in error state — give the user feedback
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(restaurantAsync.hasError
                ? 'Could not load restaurant: ${restaurantAsync.error}'
                : 'Restaurant data is still loading — please wait and try again'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    setState(() => _isSaving = true);
    try {
      final service = ref.read(restaurantServiceProvider);
      final mtn = _mtnCtrl.text.trim();
      final airtel = _airtelCtrl.text.trim();
      final name = _payAccountNameCtrl.text.trim();
      await service.updatePaymentDetails(
        restaurant.id,
        mtnMomoNumber: mtn.isEmpty ? null : mtn,
        airtelMoneyNumber: airtel.isEmpty ? null : airtel,
        paymentAccountName: name.isEmpty ? null : name,
      );
      // Update the shared provider so the owner dashboard reflects the change
      // immediately without a network round-trip.
      final updated = restaurant.copyWith(
        mtnMomoNumber: mtn.isEmpty ? null : mtn,
        clearMtnMomoNumber: mtn.isEmpty,
        airtelMoneyNumber: airtel.isEmpty ? null : airtel,
        clearAirtelMoneyNumber: airtel.isEmpty,
        paymentAccountName: name.isEmpty ? null : name,
        clearPaymentAccountName: name.isEmpty,
      );
      ref.read(ownerRestaurantProvider.notifier).updateLocal(updated);
      if (mounted) setState(() => _isEditing = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Payment details saved'),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSaving = true);
    try {
      final user = ref.read(authProvider).user!;
      await ref.read(authProvider.notifier).updateProfile(
        _nameCtrl.text.trim(),
        _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
        businessName: user.role == UserRole.owner &&
                _businessNameCtrl.text.trim().isNotEmpty
            ? _businessNameCtrl.text.trim()
            : null,
        businessRegistrationNumber: user.role == UserRole.owner &&
                _businessRegCtrl.text.trim().isNotEmpty
            ? _businessRegCtrl.text.trim()
            : null,
      );
      if (mounted) {
        setState(() => _isEditing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile updated successfully'),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _resetPassword() async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    try {
      await ref.read(authProvider.notifier).resetPassword(user.email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Password reset email sent to ${user.email}'),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = ref.watch(authProvider).user;
    final themeMode = ref.watch(themeModeProvider);
    final themeNotifier = ref.read(themeModeProvider.notifier);
    final isOwner = user?.role == UserRole.owner;

    // Watch the shared restaurant provider so the payment section re-renders
    // when data arrives or when another widget (e.g. dashboard) reloads it.
    final restaurantAsync = isOwner ? ref.watch(ownerRestaurantProvider) : null;
    final ownerRestaurant = restaurantAsync?.value;
    final loadingRestaurant = restaurantAsync?.isLoading ?? false;
    final restaurantError  = restaurantAsync?.hasError == true
        ? restaurantAsync!.error
        : null;

    // Pre-fill controllers whenever restaurant data first becomes available.
    // Only owners have a restaurant, so this listener is guarded to avoid
    // triggering an unnecessary Firestore query for workers/customers.
    if (isOwner) {
      ref.listen<AsyncValue<RestaurantModel?>>(ownerRestaurantProvider,
          (_, next) {
        next.whenData((r) {
          if (r == null) return;
          final controllersEmpty = _mtnCtrl.text.isEmpty &&
              _airtelCtrl.text.isEmpty &&
              _payAccountNameCtrl.text.isEmpty;
          if (!_isEditing || controllersEmpty) {
            _fillPaymentControllers(r);
          }
        });
      });
    }

    final isAdmin = user?.role == UserRole.admin;

    String fallbackRoute() {
      if (isAdmin) return AppRoutes.adminPanel;
      if (isOwner) return AppRoutes.ownerDashboard;
      if (user?.role == UserRole.worker) return AppRoutes.workerDashboard;
      return AppRoutes.home;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(fallbackRoute());
            }
          },
        ),
        actions: [
          if (!_isEditing)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit Profile',
              onPressed: () => setState(() => _isEditing = true),
            )
          else
            TextButton(
              onPressed: () {
                // Reset controllers to current values
                final u = ref.read(authProvider).user;
                _nameCtrl.text = u?.name ?? '';
                _phoneCtrl.text = u?.phone ?? '';
                _businessNameCtrl.text = u?.businessName ?? '';
                _businessRegCtrl.text = u?.businessRegistrationNumber ?? '';
                setState(() => _isEditing = false);
              },
              child: const Text('Cancel'),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          children: [
            // ── Avatar ────────────────────────────────────────────────────────
            Center(
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 44,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                    child: Text(
                      (user?.name.isNotEmpty == true)
                          ? user!.name[0].toUpperCase()
                          : '?',
                      style: theme.textTheme.headlineLarge?.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (isOwner &&
                      user?.ownerStatus == OwnerStatus.approved)
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: AppColors.success,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.verified,
                            color: Colors.white, size: 16),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (!_isEditing) ...[
              Center(
                child: Text(user?.name ?? '—',
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 4),
              Center(
                child: Text(user?.email ?? '—',
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: AppColors.textMuted)),
              ),
              if (user?.phone != null) ...[
                const SizedBox(height: 2),
                Center(
                  child: Text(user!.phone!,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: AppColors.textMuted)),
                ),
              ],
              if (isOwner) ...[
                const SizedBox(height: 8),
                Center(child: _ownerStatusChip(user!)),
              ],
            ],

            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 8),

            // ── Edit Profile section ──────────────────────────────────────────
            if (_isEditing) ...[
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text('Edit Profile',
                    style: theme.textTheme.labelLarge
                        ?.copyWith(color: AppColors.textMuted, letterSpacing: 0.8)),
              ),
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Full Name',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Name is required'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone Number (optional)',
                          prefixIcon: Icon(Icons.phone_outlined),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Business fields for owners
              if (isOwner) ...[
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Text('Business Info',
                      style: theme.textTheme.labelLarge?.copyWith(
                          color: AppColors.textMuted, letterSpacing: 0.8)),
                ),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _businessNameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Business Name',
                            prefixIcon: Icon(Icons.storefront_outlined),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _businessRegCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Business Registration Number',
                            prefixIcon: Icon(Icons.badge_outlined),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isSaving ? null : _save,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(_isSaving ? 'Saving…' : 'Save Changes'),
                ),
              ),
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 8),
            ],

            // ── Business profile (read-only for owners) ───────────────────────
            if (isOwner && !_isEditing) ...[
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text('Business',
                    style: theme.textTheme.labelLarge
                        ?.copyWith(color: AppColors.textMuted, letterSpacing: 0.8)),
              ),
              Card(
                margin: EdgeInsets.zero,
                child: Column(
                  children: [
                    _infoTile(
                      icon: Icons.storefront_outlined,
                      label: 'Business Name',
                      value: user?.businessName ?? '—',
                    ),
                    const Divider(height: 1, indent: 56),
                    _infoTile(
                      icon: Icons.badge_outlined,
                      label: 'Registration No.',
                      value: user?.businessRegistrationNumber ?? '—',
                    ),
                    const Divider(height: 1, indent: 56),
                    _infoTile(
                      icon: Icons.verified_outlined,
                      label: 'Approval Status',
                      value: '',
                      trailing: _ownerStatusChip(user!),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 8),
            ],

            // ── Payment Details (owners only) ────────────────────────────────
            if (isOwner) ...[
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('Payment Details',
                          style: theme.textTheme.labelLarge?.copyWith(
                              color: AppColors.textMuted, letterSpacing: 0.8)),
                    ),
                    if (!_isEditing && ownerRestaurant != null)
                      TextButton.icon(
                        onPressed: () => setState(() => _isEditing = true),
                        icon: const Icon(Icons.edit_outlined, size: 14),
                        label: const Text('Edit', style: TextStyle(fontSize: 12)),
                        style: TextButton.styleFrom(
                            foregroundColor: AppColors.primary),
                      ),
                  ],
                ),
              ),
              if (loadingRestaurant)
                const Center(child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: CircularProgressIndicator(),
                ))
              else if (ownerRestaurant == null)
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Icon(
                          restaurantError != null
                              ? Icons.error_outline
                              : Icons.payment_outlined,
                          size: 36,
                          color: restaurantError != null
                              ? AppColors.error
                              : AppColors.textMuted,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          restaurantError != null
                              ? 'Could not load restaurant data.\nTap Retry to try again.'
                              : 'No restaurant found for your account yet.\n'
                                'Payment details will appear once your restaurant is created.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: restaurantError != null
                                ? AppColors.error
                                : AppColors.textMuted,
                            fontSize: 13,
                          ),
                        ),
                        if (restaurantError != null) ...[
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: () => ref
                                .read(ownerRestaurantProvider.notifier)
                                .load(),
                            icon: const Icon(Icons.refresh, size: 16),
                            label: const Text('Retry'),
                          ),
                        ],
                      ],
                    ),
                  ),
                )
              else if (_isEditing) ...[
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Info tip
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.info.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.info_outline,
                                  size: 16, color: AppColors.info),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Customers will see these numbers and account name when paying for your packages.',
                                  style: TextStyle(
                                      fontSize: 12, color: AppColors.info),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _payAccountNameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Account Holder Name',
                            hintText: 'e.g. John Doe Restaurant',
                            prefixIcon:
                                Icon(Icons.account_circle_outlined),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _mtnCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'MTN Mobile Money Number',
                            hintText: 'e.g. +250788123456',
                            prefixIcon: Icon(Icons.phone_outlined),
                            prefixIconConstraints:
                                BoxConstraints(minWidth: 48),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _airtelCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Airtel Money Number',
                            hintText: 'e.g. +250730123456',
                            prefixIcon: Icon(Icons.phone_outlined),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: _isSaving
                                    ? null
                                    : () {
                                        _mtnCtrl.text =
                                            ownerRestaurant.mtnMomoNumber ?? '';
                                        _airtelCtrl.text = ownerRestaurant
                                                .airtelMoneyNumber ??
                                            '';
                                        _payAccountNameCtrl.text = ownerRestaurant
                                                .paymentAccountName ??
                                            '';
                                        setState(() => _isEditing = false);
                                      },
                                child: const Text('Cancel'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _isSaving
                                    ? null
                                    : _savePaymentDetails,
                                icon: _isSaving
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white),
                                      )
                                    : const Icon(Icons.save_outlined),
                                label: Text(_isSaving ? 'Saving…' : 'Save'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ] else ...[
                // Read-only view
                Card(
                  margin: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _paymentInfoTile(
                        icon: Icons.account_circle_outlined,
                        label: 'Account Name',
                        value: ownerRestaurant.paymentAccountName,
                        emptyHint: 'Not set — tap Edit to add',
                      ),
                      const Divider(height: 1, indent: 56),
                      _paymentInfoTile(
                        icon: Icons.phone_outlined,
                        label: 'MTN MoMo',
                        value: ownerRestaurant.mtnMomoNumber,
                        emptyHint: 'Not set',
                        copyable: true,
                      ),
                      const Divider(height: 1, indent: 56),
                      _paymentInfoTile(
                        icon: Icons.phone_outlined,
                        label: 'Airtel Money',
                        value: ownerRestaurant.airtelMoneyNumber,
                        emptyHint: 'Not set',
                        copyable: true,
                      ),
                    ],
                  ),
                ),
                if (ownerRestaurant.mtnMomoNumber == null &&
                    ownerRestaurant.airtelMoneyNumber == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: AppColors.warning.withValues(alpha: 0.3)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.warning_amber_rounded,
                              size: 16, color: AppColors.warning),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Customers cannot pay until you add a Mobile Money number.',
                              style: TextStyle(
                                  fontSize: 12, color: AppColors.warning),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 8),
            ],

            // ── Become an Owner (regular users only) ──────────────────────────
            if (user?.role == UserRole.user) ...[
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text('Restaurant Owner',
                    style: theme.textTheme.labelLarge
                        ?.copyWith(color: AppColors.textMuted, letterSpacing: 0.8)),
              ),
              _BecomeOwnerCard(user: user!),
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 8),
            ],

            // ── Appearance ────────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text('Appearance',
                  style: theme.textTheme.labelLarge
                      ?.copyWith(color: AppColors.textMuted, letterSpacing: 0.8)),
            ),
            Card(
              margin: EdgeInsets.zero,
              child: RadioGroup<ThemeMode>(
                groupValue: themeMode,
                onChanged: (v) => themeNotifier.setMode(v!),
                child: Column(
                  children: [
                    _ThemeRadio(
                      label: 'System default',
                      subtitle: 'Follows your device setting',
                      icon: Icons.brightness_auto_outlined,
                      value: ThemeMode.system,
                      selected: themeMode == ThemeMode.system,
                    ),
                    const Divider(height: 1, indent: 56),
                    _ThemeRadio(
                      label: 'Light',
                      subtitle: 'Always use light mode',
                      icon: Icons.light_mode_outlined,
                      value: ThemeMode.light,
                      selected: themeMode == ThemeMode.light,
                    ),
                    const Divider(height: 1, indent: 56),
                    _ThemeRadio(
                      label: 'Dark',
                      subtitle: 'Always use dark mode',
                      icon: Icons.dark_mode_outlined,
                      value: ThemeMode.dark,
                      selected: themeMode == ThemeMode.dark,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 8),

            // ── Account ───────────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text('Account',
                  style: theme.textTheme.labelLarge
                      ?.copyWith(color: AppColors.textMuted, letterSpacing: 0.8)),
            ),
            Card(
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.info.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.lock_reset_outlined,
                          color: AppColors.info, size: 20),
                    ),
                    title: const Text('Reset Password'),
                    subtitle: const Text('Send a reset link to your email',
                        style: TextStyle(fontSize: 12)),
                    trailing: const Icon(Icons.chevron_right,
                        color: AppColors.textMuted, size: 18),
                    onTap: _resetPassword,
                  ),
                  const Divider(height: 1, indent: 56),
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.logout,
                          color: AppColors.error, size: 20),
                    ),
                    title: const Text('Sign Out',
                        style: TextStyle(
                            color: AppColors.error,
                            fontWeight: FontWeight.w600)),
                    trailing: const Icon(Icons.chevron_right,
                        color: AppColors.textMuted, size: 18),
                    onTap: () async {
                      await ref.read(authProvider.notifier).logout();
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _ownerStatusChip(UserModel user) {
    switch (user.ownerStatus) {
      case OwnerStatus.approved:
        return Chip(
          avatar: const Icon(Icons.verified, size: 14, color: Colors.white),
          label: const Text('Verified',
              style: TextStyle(color: Colors.white, fontSize: 11)),
          backgroundColor: AppColors.success,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        );
      case OwnerStatus.rejected:
        return Chip(
          label: const Text('Rejected',
              style: TextStyle(color: Colors.white, fontSize: 11)),
          backgroundColor: AppColors.error,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        );
      case OwnerStatus.pending:
      default:
        return Chip(
          label: const Text('Pending Review',
              style: TextStyle(fontSize: 11)),
          backgroundColor: AppColors.warning.withValues(alpha: 0.15),
          side: BorderSide(color: AppColors.warning.withValues(alpha: 0.4)),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        );
    }
  }

  Widget _infoTile({
    required IconData icon,
    required String label,
    required String value,
    Widget? trailing,
  }) {
    return ListTile(
      leading: Icon(icon, size: 20, color: AppColors.textMuted),
      title: Text(label,
          style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
      subtitle: value.isNotEmpty ? Text(value) : null,
      trailing: trailing,
    );
  }

  Widget _paymentInfoTile({
    required IconData icon,
    required String label,
    required String? value,
    required String emptyHint,
    bool copyable = false,
  }) {
    return ListTile(
      leading: Icon(icon, size: 20, color: AppColors.textMuted),
      title: Text(label,
          style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
      subtitle: value != null
          ? Text(value,
              style: const TextStyle(fontWeight: FontWeight.w600))
          : Text(emptyHint,
              style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                  fontStyle: FontStyle.italic)),
      trailing: (copyable && value != null)
          ? IconButton(
              icon: const Icon(Icons.copy_outlined,
                  size: 16, color: AppColors.textMuted),
              tooltip: 'Copy',
              onPressed: () {
                Clipboard.setData(ClipboardData(text: value));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('$label copied'),
                    duration: const Duration(seconds: 2),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
            )
          : null,
    );
  }
}

// ── Become Owner card ─────────────────────────────────────────────────────────
class _BecomeOwnerCard extends ConsumerWidget {
  final UserModel user;
  const _BecomeOwnerCard({required this.user});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = user.ownerStatus;

    if (status == OwnerStatus.approved) return const SizedBox.shrink();

    if (status == OwnerStatus.pending) {
      return Card(
        margin: EdgeInsets.zero,
        color: AppColors.warning.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AppColors.warning.withValues(alpha: 0.35)),
        ),
        child: const ListTile(
          leading: Icon(Icons.hourglass_top_outlined, color: AppColors.warning),
          title: Text('Application Under Review',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          subtitle: Text(
            'We are reviewing your request. You will be notified when approved.',
            style: TextStyle(fontSize: 12),
          ),
        ),
      );
    }

    if (status == OwnerStatus.rejected) {
      return Card(
        margin: EdgeInsets.zero,
        color: AppColors.error.withValues(alpha: 0.06),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AppColors.error.withValues(alpha: 0.3)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.cancel_outlined, color: AppColors.error, size: 18),
                  SizedBox(width: 8),
                  Text('Application Rejected',
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.error)),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Your previous application was not approved. You may apply again.',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _showApplyDialog(context, ref),
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Apply Again'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                    side: const BorderSide(color: AppColors.error),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // status == null — no application yet
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.storefront_outlined, color: AppColors.primary, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Become a Restaurant Owner',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'List your restaurant and sell reduced-price meal packages to customers.',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _showApplyDialog(context, ref),
                icon: const Icon(Icons.send_outlined, size: 16),
                label: const Text('Apply Now'),
                style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showApplyDialog(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController(text: ref.read(authProvider).user?.businessName ?? '');
    final regCtrl = TextEditingController(
        text: ref.read(authProvider).user?.businessRegistrationNumber ?? '');
    bool submitting = false;

    await showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: const Text('Apply to Become an Owner'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Provide your business details. An admin will review and approve your request.',
                style: TextStyle(fontSize: 13, color: AppColors.textMuted),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Business Name *',
                  prefixIcon: Icon(Icons.storefront_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: regCtrl,
                decoration: const InputDecoration(
                  labelText: 'Business Registration Number',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: submitting
                  ? null
                  : () async {
                      final name = nameCtrl.text.trim();
                      if (name.isEmpty) return;
                      setDialogState(() => submitting = true);
                      try {
                        await ref.read(authProvider.notifier).applyForOwner(
                          businessName: name,
                          businessRegNumber: regCtrl.text.trim().isEmpty
                              ? null
                              : regCtrl.text.trim(),
                        );
                        if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                  'Application submitted! We will review it soon.'),
                              backgroundColor: AppColors.success,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      } catch (e) {
                        setDialogState(() => submitting = false);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(e.toString()),
                              backgroundColor: AppColors.error,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      }
                    },
              child: submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Submit'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    regCtrl.dispose();
  }
}

// ── Theme radio tile ──────────────────────────────────────────────────────────
class _ThemeRadio extends StatelessWidget {
  final String label;
  final String subtitle;
  final IconData icon;
  final ThemeMode value;
  final bool selected;

  const _ThemeRadio({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.value,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) {
    return RadioListTile<ThemeMode>(
      value: value,
      activeColor: AppColors.primary,
      title: Row(
        children: [
          Icon(icon,
              size: 20,
              color: selected ? AppColors.primary : AppColors.textMuted),
          const SizedBox(width: 10),
          Text(label,
              style: TextStyle(
                  fontWeight:
                      selected ? FontWeight.w600 : FontWeight.normal)),
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(left: 30),
        child: Text(subtitle,
            style: const TextStyle(
                fontSize: 12, color: AppColors.textMuted)),
      ),
    );
  }
}
