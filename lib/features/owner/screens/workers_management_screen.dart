import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/router/app_router.dart';
import '../../../models/user_model.dart';
import '../../user/providers/restaurant_provider.dart';

/// Owner-facing screen to add/remove workers attached to their restaurant.
class WorkersManagementScreen extends ConsumerStatefulWidget {
  const WorkersManagementScreen({super.key});

  @override
  ConsumerState<WorkersManagementScreen> createState() =>
      _WorkersManagementScreenState();
}

class _WorkersManagementScreenState
    extends ConsumerState<WorkersManagementScreen> {
  bool _busy = false;

  String _workerFriendlyErr(Object e) {
    String msg = e.toString();
    if (msg.startsWith('Exception: ')) msg = msg.substring(11);
    if (msg.contains('permission-denied') || msg.contains('PERMISSION_DENIED')) {
      return 'You don\'t have permission to manage workers.';
    }
    if (msg.contains('network') || msg.contains('unavailable')) {
      return 'Network error. Check your connection and try again.';
    }
    return msg;
  }

  Future<void> _showAddWorkerSheet() async {
    final restaurant = ref.read(ownerRestaurantProvider).value;
    if (restaurant == null) {
      _snack('Set up your restaurant first.', isError: true);
      return;
    }

    final emailCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 24,
          bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
        ),
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Invite Worker',
                style: Theme.of(sheetCtx)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              const Text(
                'Enter the email of an existing user. They must already have a '
                'DineIX account.',
                style: TextStyle(color: AppColors.textMuted),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Worker email',
                  prefixIcon: Icon(Icons.alternate_email),
                ),
                validator: (v) {
                  final s = v?.trim() ?? '';
                  if (s.isEmpty) return 'Enter an email';
                  if (!s.contains('@') || !s.contains('.')) {
                    return 'Enter a valid email';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Add Worker'),
                  onPressed: () async {
                    if (!(formKey.currentState?.validate() ?? false)) return;
                    Navigator.pop(sheetCtx);
                    await _assignWorker(emailCtrl.text.trim(), restaurant.id);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _assignWorker(String email, String restaurantId) async {
    setState(() => _busy = true);
    try {
      final service = ref.read(restaurantServiceProvider);
      final user = await service.getUserByEmail(email);
      if (user == null) {
        _snack('No DineIX user with that email.', isError: true);
        return;
      }
      if (user.role == UserRole.admin || user.role == UserRole.owner) {
        _snack('Cannot assign an admin or owner as a worker.', isError: true);
        return;
      }
      if (user.role == UserRole.worker && user.restaurantId == restaurantId) {
        _snack('${user.name} is already your worker.');
        return;
      }
      await service.assignWorker(user.id, restaurantId);
      ref.invalidate(workerListProvider);
      _snack('${user.name} added as worker.');
    } catch (e) {
      _snack(_workerFriendlyErr(e), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmRemove(UserModel worker) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove worker?'),
        content: Text(
          '${worker.name} will lose access to the redemption scanner '
          'for this restaurant.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    try {
      await ref.read(restaurantServiceProvider).removeWorker(worker.id);
      ref.invalidate(workerListProvider);
      _snack('${worker.name} removed.');
    } catch (e) {
      _snack(_workerFriendlyErr(e), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? AppColors.error : AppColors.success,
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final restaurantAsync = ref.watch(ownerRestaurantProvider);
    final workersAsync = ref.watch(workerListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Workers'),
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
      ),
      floatingActionButton: restaurantAsync.value != null
          ? FloatingActionButton.extended(
              onPressed: _busy ? null : _showAddWorkerSheet,
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Add Worker'),
            )
          : null,
      body: restaurantAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(_workerFriendlyErr(e), style: const TextStyle(color: AppColors.textMuted))),
        data: (restaurant) {
          if (restaurant == null) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.storefront_outlined,
                      size: 64,
                      color: AppColors.textMuted.withValues(alpha: 0.6)),
                  const SizedBox(height: 16),
                  Text('No restaurant yet',
                      style: theme.textTheme.titleLarge),
                  const SizedBox(height: 8),
                  const Text(
                    'Create your restaurant before inviting workers.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(workerListProvider),
            child: workersAsync.when(
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (e, _) => ListView(
                children: [
                  const SizedBox(height: 80),
                  Center(child: Text(_workerFriendlyErr(e), style: const TextStyle(color: AppColors.textMuted))),
                ],
              ),
              data: (workers) {
                if (workers.isEmpty) {
                  return ListView(
                    children: [
                      const SizedBox(height: 80),
                      Center(
                        child: Column(
                          children: [
                            Icon(Icons.people_outline,
                                size: 64,
                                color:
                                    AppColors.textMuted.withValues(alpha: 0.6)),
                            const SizedBox(height: 16),
                            Text('No workers yet',
                                style: theme.textTheme.titleLarge),
                            const SizedBox(height: 8),
                            const Text(
                              'Invite trusted staff to help redeem customer codes.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppColors.textMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  itemCount: workers.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final w = workers[i];
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              AppColors.primary.withValues(alpha: 0.15),
                          child: Text(
                            w.name.isNotEmpty
                                ? w.name[0].toUpperCase()
                                : '?',
                            style: const TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                        title: Text(w.name),
                        subtitle: Text(w.email),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline,
                              color: AppColors.error),
                          tooltip: 'Remove',
                          onPressed: _busy ? null : () => _confirmRemove(w),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }
}
