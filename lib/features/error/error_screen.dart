import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/router/app_router.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../models/user_model.dart';

class AppErrorScreen extends ConsumerWidget {
  final String? message;
  final String? title;

  const AppErrorScreen({super.key, this.title, this.message});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final role = ref.watch(authProvider).user?.role;
    final displayTitle = title ?? 'Something went wrong';
    final displayMessage = message ??
        'This page could not be loaded. You may not have permission to view it, '
            'or it may no longer exist.';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Error'),
        leading: context.canPop()
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => context.pop(),
              )
            : null,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.error_outline_rounded,
                  size: 64,
                  color: AppColors.error,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                displayTitle,
                style: theme.textTheme.headlineMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                displayMessage,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: AppColors.textMuted),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 36),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (context.canPop())
                    OutlinedButton.icon(
                      onPressed: () => context.pop(),
                      icon: const Icon(Icons.arrow_back, size: 18),
                      label: const Text('Go Back'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 12),
                      ),
                    ),
                  if (context.canPop()) const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: () {
                      final home = switch (role) {
                        UserRole.admin => AppRoutes.adminPanel,
                        UserRole.owner => AppRoutes.ownerDashboard,
                        UserRole.worker => AppRoutes.workerDashboard,
                        _ => AppRoutes.home,
                      };
                      context.go(home);
                    },
                    icon: const Icon(Icons.home_outlined, size: 18),
                    label: const Text('Home'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                    ),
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
