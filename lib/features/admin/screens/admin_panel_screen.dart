import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import '../providers/admin_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../user/providers/restaurant_provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/router/app_router.dart';
import '../../../core/services/fcm_service.dart';
import '../../../models/user_model.dart';
import '../../../models/restaurant_model.dart';
import '../../../models/dispute_model.dart';

String _adminFriendlyErr(Object e) {
  String msg = e.toString();
  if (msg.startsWith('Exception: ')) msg = msg.substring(11);
  if (msg.contains('permission-denied') || msg.contains('PERMISSION_DENIED')) {
    return 'Admin access required. Please sign in with an admin account.';
  }
  if (msg.contains('network') || msg.contains('unavailable')) {
    return 'Network error. Check your connection and try again.';
  }
  return msg;
}

class AdminPanelScreen extends ConsumerWidget {
  const AdminPanelScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usersAsync = ref.watch(adminUserProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Panel'),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.person_outline, color: Colors.white),
            tooltip: 'My Profile',
            onPressed: () => context.push(AppRoutes.profile),
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            onPressed: () => ref.read(authProvider.notifier).logout(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        child: const Icon(Icons.person_add, color: Colors.white),
        onPressed: () => _showAddUserDialog(context, ref),
      ),
      body: usersAsync.when(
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
                  _adminFriendlyErr(e),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textMuted),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => ref.read(adminUserProvider.notifier).load(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (users) {
          final pending = users
              .where((u) => u.ownerStatus == OwnerStatus.pending)
              .toList();
          final others = users
              .where((u) => u.ownerStatus != OwnerStatus.pending)
              .toList();

          return RefreshIndicator(
            onRefresh: () => ref.read(adminUserProvider.notifier).load(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // ── Preview Modes ──────────────────────────────────────────
                const _SectionHeader(
                  title: 'App Preview',
                  color: AppColors.info,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _PreviewTile(
                        icon: Icons.storefront_outlined,
                        label: 'Customer View',
                        subtitle: 'Browse packages & purchases',
                        color: AppColors.success,
                        onTap: () => context.push(AppRoutes.home),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _PreviewTile(
                        icon: Icons.dashboard_outlined,
                        label: 'Owner Dashboard',
                        subtitle: 'Manage packages & sales',
                        color: AppColors.primary,
                        onTap: () => context.push(AppRoutes.ownerDashboard),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                if (pending.isNotEmpty) ...[
                  _SectionHeader(
                    title: 'Pending Owner Requests',
                    count: pending.length,
                    color: AppColors.warning,
                  ),
                  const SizedBox(height: 8),
                  ...pending.map(
                    (u) => _UserTile(
                      user: u,
                      onEdit: () => _showEditUserDialog(context, ref, u),
                      onApprove: () async {
                        await ref
                            .read(adminUserProvider.notifier)
                            .approve(u.id);
                        await FcmService.notifyOwnerApproved();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('${u.name} approved!'),
                              backgroundColor: AppColors.success,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      },
                      onReject: () async {
                        await ref.read(adminUserProvider.notifier).reject(u.id);
                        await FcmService.notifyOwnerRejected();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('${u.name} rejected'),
                              backgroundColor: AppColors.error,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      },
                      onDelete: () => _confirmDelete(context, ref, u),
                      onChangeRole: () =>
                          _showChangeRoleDialog(context, ref, u),
                      onSuspend: () => _toggleSuspend(context, ref, u),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                _SectionHeader(
                  title: 'All Users',
                  count: users.length,
                  color: AppColors.primary,
                ),
                const SizedBox(height: 8),
                ...others.map(
                  (u) => _UserTile(
                    user: u,
                    onEdit: () => _showEditUserDialog(context, ref, u),
                    onDelete: () => _confirmDelete(context, ref, u),
                    onChangeRole: () => _showChangeRoleDialog(context, ref, u),
                    onSuspend: () => _toggleSuspend(context, ref, u),
                  ),
                ),
                const SizedBox(height: 20),

                // ── Restaurants ─────────────────────────────────────────────
                const _SectionHeader(
                  title: 'Restaurants',
                  color: AppColors.primary,
                ),
                const SizedBox(height: 8),
                const _RestaurantsSection(),
                const SizedBox(height: 20),

                // ── Disputes ────────────────────────────────────────────────
                const _DisputesSectionHeader(),
                const SizedBox(height: 8),
                const _DisputesSection(),
                const SizedBox(height: 20),

                // ── Redemptions ─────────────────────────────────────────────
                const _SectionHeader(
                  title: 'Redemptions',
                  color: AppColors.success,
                ),
                const SizedBox(height: 8),
                const _RedemptionsSection(),
                const SizedBox(height: 80),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    UserModel user,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete User'),
        content: Text('Delete ${user.name}? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await ref.read(adminUserProvider.notifier).deleteUser(user.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${user.name} deleted'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _showChangeRoleDialog(
    BuildContext context,
    WidgetRef ref,
    UserModel user,
  ) async {
    UserRole selected = user.role;
    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('Change Role — ${user.name}'),
          content: RadioGroup<UserRole>(
            groupValue: selected,
            onChanged: (v) => setState(() => selected = v!),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: UserRole.values
                  .map(
                    (r) => RadioListTile<UserRole>(
                      title: Text(r.name.toUpperCase()),
                      value: r,
                      activeColor: AppColors.primary,
                    ),
                  )
                  .toList(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await ref
                    .read(adminUserProvider.notifier)
                    .updateRole(user.id, selected);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('${user.name} is now ${selected.name}'),
                      backgroundColor: AppColors.success,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleSuspend(
    BuildContext context,
    WidgetRef ref,
    UserModel user,
  ) async {
    final suspend = !user.suspended;
    await ref.read(adminUserProvider.notifier).suspendUser(user.id, suspend);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${user.name} ${suspend ? 'suspended' : 'unsuspended'}',
          ),
          backgroundColor: suspend ? AppColors.warning : AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _showEditUserDialog(
    BuildContext context,
    WidgetRef ref,
    UserModel user,
  ) async {
    final nameCtrl = TextEditingController(text: user.name);
    final emailCtrl = TextEditingController(text: user.email);
    final phoneCtrl = TextEditingController(text: user.phone ?? '');
    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.edit_outlined,
                color: AppColors.primary, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Edit — ${user.name}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                textCapitalization: TextCapitalization.words,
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
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Email is required';
                  }
                  if (!v.contains('@')) return 'Enter a valid email';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone (optional)',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.save_outlined, size: 16),
            label: const Text('Save'),
            onPressed: () async {
              if (!(formKey.currentState?.validate() ?? false)) return;
              Navigator.pop(dialogCtx);
              await ref.read(adminUserProvider.notifier).updateUserInfo(
                    user.id,
                    nameCtrl.text.trim(),
                    emailCtrl.text.trim(),
                    phoneCtrl.text.trim().isEmpty
                        ? null
                        : phoneCtrl.text.trim(),
                  );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content:
                        Text('${nameCtrl.text.trim()} updated successfully'),
                    backgroundColor: AppColors.success,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    emailCtrl.dispose();
    phoneCtrl.dispose();
  }

  Future<void> _showAddUserDialog(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    UserRole role = UserRole.user;

    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Add User'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Full Name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: emailCtrl,
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<UserRole>(
                initialValue: role,
                decoration: const InputDecoration(labelText: 'Role'),
                items: UserRole.values
                    .map(
                      (r) => DropdownMenuItem(
                        value: r,
                        child: Text(r.name.toUpperCase()),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => role = v!),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                final email = emailCtrl.text.trim();
                if (name.isEmpty || email.isEmpty) return;
                if (!email.contains('@') || !email.contains('.')) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(
                      content: Text('Please enter a valid email address.'),
                      backgroundColor: AppColors.error,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                  return;
                }
                Navigator.pop(ctx);
                await ref
                    .read(adminUserProvider.notifier)
                    .addUser(name, email, role);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('User added!'),
                      backgroundColor: AppColors.success,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Restaurants management section ───────────────────────────────────────────
class _RestaurantsSection extends ConsumerStatefulWidget {
  const _RestaurantsSection();

  @override
  ConsumerState<_RestaurantsSection> createState() =>
      _RestaurantsSectionState();
}

class _RestaurantsSectionState extends ConsumerState<_RestaurantsSection> {
  final Set<String> _toggling = {};

  @override
  Widget build(BuildContext context) {
    final restaurantsAsync = ref.watch(adminAllRestaurantsProvider);
    final theme = Theme.of(context);

    return restaurantsAsync.when(
      loading: () =>
          const SizedBox(height: 60, child: Center(child: CircularProgressIndicator())),
      error: (e, _) => Text(_adminFriendlyErr(e),
          style: const TextStyle(color: AppColors.error)),
      data: (restaurants) {
        if (restaurants.isEmpty) {
          return const Text('No restaurants found.',
              style: TextStyle(color: AppColors.textMuted));
        }
        return Column(
          children: restaurants.map((r) {
            final isToggling = _toggling.contains(r.id);
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: r.isActive
                      ? AppColors.success.withValues(alpha: 0.3)
                      : AppColors.textMuted.withValues(alpha: 0.3),
                ),
              ),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: r.isActive
                      ? AppColors.success.withValues(alpha: 0.12)
                      : Colors.grey.shade200,
                  child: Icon(Icons.storefront,
                      color: r.isActive
                          ? AppColors.success
                          : AppColors.textMuted,
                      size: 20),
                ),
                title: Text(r.name,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.bold)),
                subtitle: Text(r.address,
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: AppColors.textMuted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                trailing: isToggling
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Switch(
                        value: r.isActive,
                        activeThumbColor: AppColors.success,
                        activeTrackColor:
                            AppColors.success.withValues(alpha: 0.4),
                        onChanged: (_) => _toggleActive(r),
                      ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Future<void> _toggleActive(RestaurantModel r) async {
    setState(() => _toggling.add(r.id));
    try {
      final service = ref.read(restaurantServiceProvider);
      await service.toggleRestaurantActive(r.id, !r.isActive);
      ref.invalidate(adminAllRestaurantsProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _toggling.remove(r.id));
    }
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final int? count;
  final Color color;
  const _SectionHeader({
    required this.title,
    this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.headlineMedium?.copyWith(color: color),
        ),
        if (count != null) ...[
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
        ], // end if count != null
      ],
    );
  }
}

class _PreviewTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  const _PreviewTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(label,
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: color,
                    fontSize: 13)),
            const SizedBox(height: 2),
            Text(subtitle,
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: color.withValues(alpha: 0.7))),
          ],
        ),
      ),
    );
  }
}

class _UserTile extends StatelessWidget {
  final UserModel user;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  final VoidCallback? onDelete;
  final VoidCallback? onEdit;
  final VoidCallback? onChangeRole;
  final VoidCallback? onSuspend;

  const _UserTile({
    required this.user,
    this.onApprove,
    this.onReject,
    this.onDelete,
    this.onEdit,
    this.onChangeRole,
    this.onSuspend,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Color roleColor;
    IconData roleIcon;
    switch (user.role) {
      case UserRole.admin:
        roleColor = AppColors.primary;
        roleIcon = Icons.admin_panel_settings;
      case UserRole.owner:
        roleColor = AppColors.secondary;
        roleIcon = Icons.restaurant;
      case UserRole.worker:
        roleColor = AppColors.success;
        roleIcon = Icons.badge_outlined;
      case UserRole.user:
        roleColor = AppColors.info;
        roleIcon = Icons.person;
    }

    Color? statusColor;
    String? statusLabel;
    if (user.ownerStatus != null) {
      switch (user.ownerStatus!) {
        case OwnerStatus.pending:
          statusColor = AppColors.warning;
          statusLabel = 'Pending';
        case OwnerStatus.approved:
          statusColor = AppColors.success;
          statusLabel = 'Approved';
        case OwnerStatus.rejected:
          statusColor = AppColors.error;
          statusLabel = 'Rejected';
      }
    }

    final isPending = user.ownerStatus == OwnerStatus.pending;

    Widget card = Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: isPending
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: AppColors.warning.withValues(alpha: 0.5), width: 1.5),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Stack(
                  children: [
                    CircleAvatar(
                      backgroundColor: roleColor.withValues(alpha: 0.12),
                      child: Text(
                        user.name.isNotEmpty ? user.name[0].toUpperCase() : '?',
                        style: TextStyle(
                          color: roleColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (user.suspended)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: AppColors.error,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.lock,
                            size: 10,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              user.name,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (user.suspended) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.error.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'SUSPENDED',
                                style: GoogleFonts.lato(
                                  fontSize: 9,
                                  color: AppColors.error,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        user.email,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: roleColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(roleIcon, size: 11, color: roleColor),
                      const SizedBox(width: 4),
                      Text(
                        user.role.name.toUpperCase(),
                        style: TextStyle(
                          fontSize: 10,
                          color: roleColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(
                    Icons.more_vert,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                  onSelected: (v) {
                    switch (v) {
                      case 'edit':
                        onEdit?.call();
                      case 'role':
                        onChangeRole?.call();
                      case 'suspend':
                        onSuspend?.call();
                      case 'delete':
                        onDelete?.call();
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: ListTile(
                        leading: Icon(Icons.edit_outlined,
                            color: AppColors.primary),
                        title: Text('Edit Info'),
                        dense: true,
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'role',
                      child: ListTile(
                        leading: Icon(Icons.manage_accounts),
                        title: Text('Change Role'),
                        dense: true,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'suspend',
                      child: ListTile(
                        leading: Icon(
                          user.suspended ? Icons.lock_open : Icons.lock,
                          color: AppColors.warning,
                        ),
                        title: Text(user.suspended ? 'Unsuspend' : 'Suspend'),
                        dense: true,
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                        leading: Icon(Icons.delete, color: AppColors.error),
                        title: Text(
                          'Delete User',
                          style: TextStyle(color: AppColors.error),
                        ),
                        dense: true,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (statusLabel != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: statusColor!.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(
                        fontSize: 11,
                        color: statusColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (user.businessDocumentUrl != null) ...[
                    const SizedBox(width: 8),
                    TextButton.icon(
                      icon: const Icon(Icons.description_outlined, size: 14),
                      label: const Text('View Doc'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.info,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      onPressed: () => _showDocumentSheet(context, user),
                    ),
                  ],
                ],
              ),
              if (onApprove != null || onReject != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (onReject != null)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: onReject,
                          icon: const Icon(Icons.close, size: 16),
                          label: const Text('Reject'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.error,
                            side: const BorderSide(color: AppColors.error),
                          ),
                        ),
                      ),
                    if (onApprove != null && onReject != null) const SizedBox(width: 8),
                    if (onApprove != null)
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: onApprove,
                          icon: const Icon(Icons.check, size: 16),
                          label: const Text('Approve'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.success,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );

    if (user.suspended) {
      card = Opacity(opacity: 0.6, child: card);
    }

    return card;
  }

  static void _showDocumentSheet(BuildContext context, UserModel user) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _BusinessDocSheet(user: user),
    );
  }
}

// ── Business document preview sheet ──────────────────────────────────────────
class _BusinessDocSheet extends StatelessWidget {
  final UserModel user;
  const _BusinessDocSheet({required this.user});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateFmt = DateFormat('d MMM yyyy, HH:mm');
    final docUrl = user.businessDocumentUrl!;

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, ctrl) => Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: ListView(
          controller: ctrl,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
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
            const SizedBox(height: 16),
            Text(
              'Business Registration',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Submitted by ${user.name}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.textMuted,
              ),
            ),
            const Divider(height: 24),

            // Info rows
            _DocRow(
              icon: Icons.person_outline,
              label: 'Applicant',
              value: '${user.name} (${user.email})',
            ),
            if (user.businessName != null)
              _DocRow(
                icon: Icons.storefront_outlined,
                label: 'Business Name',
                value: user.businessName!,
              ),
            if (user.businessRegistrationNumber != null)
              _DocRow(
                icon: Icons.numbers_outlined,
                label: 'Registration No.',
                value: user.businessRegistrationNumber!,
              ),
            if (user.businessDocumentUploadedAt != null)
              _DocRow(
                icon: Icons.calendar_today_outlined,
                label: 'Uploaded',
                value: dateFmt.format(user.businessDocumentUploadedAt!),
              ),

            const Divider(height: 24),
            Text(
              'Document Preview',
              style: theme.textTheme.labelLarge?.copyWith(
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 12),

            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                docUrl,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => _docError(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _docError() => Container(
    height: 160,
    decoration: BoxDecoration(
      color: AppColors.error.withValues(alpha: 0.05),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.error.withValues(alpha: 0.2)),
    ),
    child: const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.broken_image_outlined, color: AppColors.error, size: 36),
          SizedBox(height: 8),
          Text(
            'Could not load document',
            style: TextStyle(color: AppColors.textMuted),
          ),
        ],
      ),
    ),
  );
}

class _DocRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _DocRow({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.textMuted),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
              Text(value, style: theme.textTheme.bodyMedium),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Disputes section ──────────────────────────────────────────────────────────
class _DisputesSectionHeader extends ConsumerWidget {
  const _DisputesSectionHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(adminDisputesProvider);
    final pending = async.whenData(
        (list) => list.where((d) => d.isPending).length);
    return _SectionHeader(
      title: 'Payment Disputes',
      count: pending.asData?.value,
      color: AppColors.error,
    );
  }
}

class _DisputesSection extends ConsumerWidget {
  const _DisputesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(adminDisputesProvider);
    final theme = Theme.of(context);

    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Text(_adminFriendlyErr(e),
          style: const TextStyle(color: AppColors.error)),
      data: (disputes) {
        if (disputes.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text('No disputes filed',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: AppColors.textMuted)),
            ),
          );
        }
        return Column(
          children: disputes
              .map((d) => _DisputeTile(dispute: d))
              .toList(),
        );
      },
    );
  }
}

class _DisputeTile extends ConsumerWidget {
  final DisputeModel dispute;
  const _DisputeTile({required this.dispute});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final dateFmt = DateFormat('d MMM yyyy, HH:mm');
    final currFmt = NumberFormat('#,##0', 'en_US');

    Color statusColor;
    String statusLabel;
    switch (dispute.status) {
      case DisputeStatus.pending:
        statusColor = AppColors.warning;
        statusLabel = 'Pending';
      case DisputeStatus.resolvedForCustomer:
        statusColor = AppColors.success;
        statusLabel = 'Resolved ✓';
      case DisputeStatus.ownerFlagged:
        statusColor = AppColors.error;
        statusLabel = 'Owner Flagged';
      case DisputeStatus.declined:
        statusColor = AppColors.textMuted;
        statusLabel = 'Declined';
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(dispute.packageTitle,
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      Text(dispute.restaurantName,
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: AppColors.textMuted)),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(statusLabel,
                      style: TextStyle(
                          fontSize: 11,
                          color: statusColor,
                          fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Customer & amount
            Row(
              children: [
                const Icon(Icons.person_outline,
                    size: 13, color: AppColors.textMuted),
                const SizedBox(width: 4),
                Text(dispute.customerName,
                    style: theme.textTheme.bodySmall),
                const Spacer(),
                Text('RWF ${currFmt.format(dispute.amountPaid)}',
                    style: theme.textTheme.labelMedium?.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 4),
            Text(dateFmt.format(dispute.createdAt),
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: AppColors.textMuted)),
            // Customer note
            if (dispute.customerNote != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '"${dispute.customerNote}"',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(fontStyle: FontStyle.italic),
                ),
              ),
            ],
            // Proof image
            if (dispute.proofImageUrl != null) ...[
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => _showProofDialog(context, dispute.proofImageUrl!),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: _buildProofImage(dispute.proofImageUrl!),
                ),
              ),
            ],
            // Action buttons for pending disputes
            if (dispute.isPending) ...[
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.flag, size: 14,
                          color: AppColors.error),
                      label: const Text('Flag Owner',
                          style: TextStyle(color: AppColors.error)),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.error),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                      onPressed: () =>
                          _confirmFlagOwner(context, ref, dispute),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.check, size: 14,
                          color: AppColors.success),
                      label: const Text('Resolve for Customer',
                          style: TextStyle(
                              color: AppColors.success, fontSize: 11)),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.success),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                      onPressed: () =>
                          _resolveForCustomer(context, ref, dispute),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.close, size: 14),
                      label: const Text('Decline', style: TextStyle(fontSize: 11)),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                      onPressed: () =>
                          _declineClaim(context, ref, dispute),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildProofImage(String url) {
    final isLocal = !url.startsWith('http');
    final img = isLocal
        ? Image.file(File(url),
            height: 100, width: double.infinity, fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _proofError())
        : Image.network(url,
            height: 100, width: double.infinity, fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _proofError());
    return img;
  }

  Widget _proofError() => Container(
        height: 60,
        color: AppColors.error.withValues(alpha: 0.05),
        child: const Center(
          child: Text('Could not load image',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
        ),
      );

  void _showProofDialog(BuildContext context, String url) {
    final isLocal = !url.startsWith('http');
    showDialog(
      context: context,
      builder: (_) => Dialog(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: isLocal
              ? Image.file(File(url), fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('Could not load image'),
                      ))
              : Image.network(url, fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('Could not load image'),
                      )),
        ),
      ),
    );
  }

  Future<void> _confirmFlagOwner(
      BuildContext context, WidgetRef ref, DisputeModel dispute) async {
    final noteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.flag, color: AppColors.error),
            SizedBox(width: 8),
            Text('Flag Owner'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This will mark "${dispute.restaurantName}" owner as suspicious. '
              'They will remain active but flagged for further review.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Admin note (optional)',
                hintText: 'e.g. "Pattern of rejections detected"',
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Flag Owner'),
          ),
        ],
      ),
    );
    noteCtrl.dispose();
    if (ok == true && context.mounted) {
      await ref
          .read(adminDisputesProvider.notifier)
          .flagOwner(dispute.id, dispute.ownerId.isNotEmpty
              ? dispute.ownerId
              : dispute.restaurantId);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Owner flagged'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  Future<void> _resolveForCustomer(
      BuildContext context, WidgetRef ref, DisputeModel dispute) async {
    final noteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: AppColors.success),
            SizedBox(width: 8),
            Text('Resolve for Customer'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                'Mark this dispute as resolved in the customer\'s favour.'),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Resolution note (optional)',
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await ref.read(adminDisputesProvider.notifier).resolveDispute(
            dispute.id,
            DisputeStatus.resolvedForCustomer,
            noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
          );
      noteCtrl.dispose();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Dispute resolved for customer'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } else {
      noteCtrl.dispose();
    }
  }

  Future<void> _declineClaim(
      BuildContext context, WidgetRef ref, DisputeModel dispute) async {
    final noteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Decline Claim'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                'Decline this customer\'s dispute. The payment remains rejected.'),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Reason (optional)',
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Decline'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await ref.read(adminDisputesProvider.notifier).resolveDispute(
            dispute.id,
            DisputeStatus.declined,
            noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
          );
      noteCtrl.dispose();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Claim declined'),
          behavior: SnackBarBehavior.floating,
        ));
      }
    } else {
      noteCtrl.dispose();
    }
  }
}

// ── Redemptions table ──────────────────────────────────────────────────────────
class _RedemptionsSection extends ConsumerWidget {
  const _RedemptionsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(adminRedemptionsProvider);
    final theme = Theme.of(context);

    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Padding(
        padding: const EdgeInsets.all(12),
        child: Text(_adminFriendlyErr(e),
            style: const TextStyle(color: AppColors.error)),
      ),
      data: (rows) {
        if (rows.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Column(
                children: [
                  Icon(Icons.receipt_long_outlined,
                      size: 40,
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: 0.3)),
                  const SizedBox(height: 8),
                  Text('No redemptions yet',
                      style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppColors.textMuted)),
                ],
              ),
            ),
          );
        }

        return Container(
          decoration: BoxDecoration(
            border: Border.all(color: theme.dividerColor),
            borderRadius: BorderRadius.circular(12),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Column(
              children: [
                // Header row
                Container(
                  color: AppColors.success.withValues(alpha: 0.08),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                          flex: 3,
                          child: Text('Customer',
                              style: theme.textTheme.labelSmall
                                  ?.copyWith(fontWeight: FontWeight.bold))),
                      Expanded(
                          flex: 3,
                          child: Text('Package',
                              style: theme.textTheme.labelSmall
                                  ?.copyWith(fontWeight: FontWeight.bold))),
                      Expanded(
                          flex: 2,
                          child: Text('Amount',
                              style: theme.textTheme.labelSmall
                                  ?.copyWith(fontWeight: FontWeight.bold))),
                      Expanded(
                          flex: 2,
                          child: Text('Date',
                              style: theme.textTheme.labelSmall
                                  ?.copyWith(fontWeight: FontWeight.bold))),
                    ],
                  ),
                ),
                const Divider(height: 1),
                // Data rows
                ...rows.take(50).map((row) {
                  final date = row['redeemedAt'] as String? ?? '';
                  final shortDate =
                      date.length >= 10 ? date.substring(0, 10) : date;
                  final amount =
                      (row['amountPaid'] as num?)?.toStringAsFixed(0) ?? '0';
                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Text(
                                row['customerName'] as String? ?? '-',
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                row['packageName'] as String? ?? '-',
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(
                                'RWF $amount',
                                style: theme.textTheme.bodySmall?.copyWith(
                                    color: AppColors.success,
                                    fontWeight: FontWeight.w600),
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Text(
                                shortDate,
                                style: theme.textTheme.bodySmall
                                    ?.copyWith(color: AppColors.textMuted),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                    ],
                  );
                }),
                if (rows.length > 50)
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text('Showing 50 of ${rows.length} redemptions',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: AppColors.textMuted)),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
