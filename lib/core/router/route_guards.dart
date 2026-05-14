import 'package:go_router/go_router.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../models/user_model.dart';
import 'app_router.dart';

class RouteGuards {
  static String? redirect(AuthState authState, GoRouterState state) {
    final isLoading = authState.isLoading;
    final isLoggedIn = authState.isAuthenticated;
    final location = state.matchedLocation;

    // Splash screen handles its own logic — never redirect away from it
    if (location == AppRoutes.splash) return null;

    final isOnAuth = location == AppRoutes.login ||
        location == AppRoutes.register ||
        location == AppRoutes.forgotPassword;
    final isOnOwner = location.startsWith('/owner');
    final isOnAdmin = location.startsWith('/admin');
    final isOnWorker = location.startsWith('/worker');

    // Still restoring session — stay put while loading
    if (isLoading) return null;

    // Not logged in → force to login (but allow auth screens)
    if (!isLoggedIn || authState.user == null) {
      return isOnAuth ? null : AppRoutes.login;
    }

    // ── User IS logged in ──────────────────────────────────────────────────
    final role = authState.user!.role;

    // On an auth screen while already logged in → go to role home
    if (isOnAuth) return _roleHome(role);

    // Admin can preview any area freely
    if (role == UserRole.admin) return null;

    // Worker can only be on their dashboard (and shared screens like profile)
    if (role == UserRole.worker) {
      const workerAllowed = ['/worker', '/profile'];
      final allowed = workerAllowed.any((p) => location.startsWith(p));
      if (!allowed) return _roleHome(role);
      return null;
    }

    // Wrong role area → redirect to own role home
    if (isOnOwner && role != UserRole.owner) return _roleHome(role);
    if (isOnAdmin && role != UserRole.admin) return _roleHome(role);
    if (isOnWorker && role != UserRole.worker) return _roleHome(role);

    // Owners cannot access customer-only routes
    if (role == UserRole.owner) {
      const ownerBlockedPaths = [AppRoutes.myPurchases];
      if (ownerBlockedPaths.contains(location)) return _roleHome(role);
    }

    return null; // allow
  }

  static String _roleHome(UserRole role) => switch (role) {
        UserRole.admin => AppRoutes.adminPanel,
        UserRole.owner => AppRoutes.ownerDashboard,
        UserRole.worker => AppRoutes.workerDashboard,
        UserRole.user => AppRoutes.home,
      };
}
