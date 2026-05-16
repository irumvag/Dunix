import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/providers/auth_provider.dart';
import '../../models/user_model.dart';
import '../constants/app_colors.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/register_screen.dart';
import '../../features/auth/screens/forgot_password_screen.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/user/screens/home_screen.dart';
import '../../features/user/screens/package_detail_screen.dart';
import '../../features/user/screens/checkout_screen.dart';
import '../../features/user/screens/my_purchases_screen.dart';
import '../../features/user/screens/restaurant_detail_screen.dart';
import '../../features/owner/screens/owner_dashboard_screen.dart';
import '../../features/owner/screens/package_management_screen.dart';
import '../../features/owner/screens/package_form_screen.dart';
import '../../features/owner/screens/redemption_screen.dart';
import '../../features/admin/screens/admin_panel_screen.dart';
import '../../features/admin/screens/admin_analytics_screen.dart';
import '../../features/user/screens/profile_screen.dart';
import '../../features/user/screens/dispute_screen.dart';
import '../../features/owner/screens/restaurant_form_screen.dart';
import '../../features/owner/screens/workers_management_screen.dart';
import '../../features/owner/screens/transactions_screen.dart';
import '../../features/worker/screens/worker_dashboard_screen.dart';
import '../../features/error/error_screen.dart';
import '../../models/meal_package_model.dart';
import '../../models/purchase_model.dart' show PurchaseModel;
import '../../models/restaurant_model.dart';
import 'route_guards.dart';

// ── Route name constants ───────────────────────────────────────────────────────
class AppRoutes {
  static const splash = '/';
  static const login = '/login';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';
  static const home = '/home';
  static const packageDetail = '/package/:packageId';
  static const checkout = '/checkout/:packageId';
  static const myPurchases = '/my-purchases';
  static const ownerDashboard = '/owner/dashboard';
  static const ownerPackages = '/owner/packages';
  static const ownerPackageForm = '/owner/packages/form';
  static const ownerRedeem = '/owner/redeem';
  static const adminPanel = '/admin/panel';
  static const adminAnalytics = '/admin/analytics';
  static const restaurantDetail = '/restaurant/:restaurantId';
  static const profile = '/profile';
  static const dispute = '/dispute/:purchaseId';
  static const restaurantSetup = '/owner/restaurant-setup';
  static const restaurantEdit = '/owner/restaurant-edit';
  static const ownerWorkers = '/owner/workers';
  static const ownerTransactions = '/owner/transactions';
  static const workerDashboard = '/worker/dashboard';
  static const error = '/error';

  // Helper builders
  static String packageDetailPath(String id) => '/package/$id';
  static String checkoutPath(String id) => '/checkout/$id';
  static String restaurantDetailPath(String id) => '/restaurant/$id';
  static String disputePath(String purchaseId) => '/dispute/$purchaseId';
}

// ── Shell scaffolds ───────────────────────────────────────────────────────────
class _OwnerShell extends ConsumerWidget {
  final Widget child;
  final GoRouterState state;
  const _OwnerShell({required this.child, required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = state.matchedLocation;
    final isAdmin = ref.watch(authProvider).user?.role == UserRole.admin;
    int index = 0;
    if (location.contains('/packages')) index = 1;
    if (location.contains('/redeem')) index = 2;

    return Scaffold(
      body: Column(
        children: [
          if (isAdmin)
            Material(
              color: AppColors.info,
              child: InkWell(
                onTap: () => context.go(AppRoutes.adminPanel),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    child: Row(
                      children: const [
                        Icon(Icons.arrow_back, size: 16, color: Colors.white),
                        SizedBox(width: 8),
                        Text(
                          'Back to Admin Panel',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Expanded(child: child),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: index,
        onTap: (i) {
          switch (i) {
            case 0:
              context.go(AppRoutes.ownerDashboard);
            case 1:
              context.go(AppRoutes.ownerPackages);
            case 2:
              context.go(AppRoutes.ownerRedeem);
          }
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.restaurant_menu),
            label: 'Packages',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.qr_code_scanner),
            label: 'Redeem',
          ),
        ],
      ),
    );
  }
}

class _AdminShell extends StatelessWidget {
  final Widget child;
  final GoRouterState state;
  const _AdminShell({required this.child, required this.state});

  @override
  Widget build(BuildContext context) {
    final location = state.matchedLocation;
    final index = location.contains('/analytics') ? 1 : 0;

    return Scaffold(
      body: child,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: index,
        onTap: (i) {
          if (i == 0) {
            context.go(AppRoutes.adminPanel);
          } else {
            context.go(AppRoutes.adminAnalytics);
          }
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.manage_accounts),
            label: 'Users',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.analytics),
            label: 'Analytics',
          ),
        ],
      ),
    );
  }
}

class _WorkerShell extends StatelessWidget {
  final Widget child;
  const _WorkerShell({required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(body: child);
  }
}

// ── Router provider ───────────────────────────────────────────────────────────
final _rootNavigatorKey = GlobalKey<NavigatorState>();

final appRouterProvider = Provider<GoRouter>((ref) {
  // Use ref.read — NOT ref.watch — so the GoRouter is only ever created once.
  // The notifier implements Listenable so GoRouter re-runs redirects on auth changes.
  final authNotifier = ref.read(authProvider.notifier);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: AppRoutes.splash,
    refreshListenable: authNotifier,
    redirect: (context, state) => RouteGuards.redirect(ref.read(authProvider), state),
    errorBuilder: (context, state) => AppErrorScreen(
      title: 'Page Not Found',
      message: state.error?.message ??
          'The page you are looking for does not exist.',
    ),
    routes: [
      // ── Splash
      GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),

      // ── Auth routes
      GoRoute(path: AppRoutes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: AppRoutes.register,
        builder: (_, _) => const RegisterScreen(),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (_, _) => const ForgotPasswordScreen(),
      ),

      // ── User routes
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: AppRoutes.home,
        builder: (_, _) => const HomeScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: AppRoutes.packageDetail,
        builder: (_, s) {
          final pkg = s.extra as MealPackageModel?;
          return PackageDetailScreen(
            packageId: s.pathParameters['packageId']!,
            package: pkg,
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: AppRoutes.restaurantDetail,
        builder: (_, s) {
          final r = s.extra as RestaurantModel?;
          return RestaurantDetailScreen(
            restaurantId: s.pathParameters['restaurantId']!,
            restaurant: r,
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: AppRoutes.checkout,
        builder: (_, s) {
          final extra = s.extra;
          MealPackageModel pkg;
          int qty = 1;
          if (extra is Map) {
            pkg = extra['package'] as MealPackageModel;
            qty = extra['quantity'] as int? ?? 1;
          } else {
            pkg = extra as MealPackageModel;
          }
          return CheckoutScreen(package: pkg, quantity: qty);
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: AppRoutes.myPurchases,
        builder: (_, _) => const MyPurchasesScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: AppRoutes.profile,
        builder: (_, _) => const ProfileScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: AppRoutes.dispute,
        builder: (_, s) {
          final purchase = s.extra as PurchaseModel;
          return DisputeScreen(purchase: purchase);
        },
      ),

      // ── Owner routes (shell with bottom nav)
      ShellRoute(
        builder: (_, state, child) => _OwnerShell(state: state, child: child),
        routes: [
          GoRoute(
            path: AppRoutes.ownerDashboard,
            builder: (_, _) => const OwnerDashboardScreen(),
          ),
          GoRoute(
            path: AppRoutes.ownerPackages,
            builder: (_, _) => const PackageManagementScreen(),
          ),
          GoRoute(
            path: AppRoutes.ownerPackageForm,
            builder: (_, s) {
              final pkg = s.extra as MealPackageModel?;
              return PackageFormScreen(existingPackage: pkg);
            },
          ),
          GoRoute(
            path: AppRoutes.ownerRedeem,
            builder: (_, _) => const RedemptionScreen(),
          ),
        ],
      ),

      // ── Owner restaurant setup (outside shell — full page, back-nav works)
      GoRoute(
        path: AppRoutes.restaurantSetup,
        builder: (_, _) => const RestaurantFormScreen(),
      ),

      // ── Owner restaurant edit (passes existing restaurant via extra)
      GoRoute(
        path: AppRoutes.restaurantEdit,
        builder: (_, state) =>
            RestaurantFormScreen(existing: state.extra as RestaurantModel?),
      ),

      // ── Owner workers management
      GoRoute(
        path: AppRoutes.ownerWorkers,
        builder: (_, _) => const WorkersManagementScreen(),
      ),

      // ── Owner transactions history
      GoRoute(
        path: AppRoutes.ownerTransactions,
        builder: (_, _) => const TransactionsScreen(),
      ),

      // ── Worker routes
      ShellRoute(
        builder: (_, _, child) => _WorkerShell(child: child),
        routes: [
          GoRoute(
            path: AppRoutes.workerDashboard,
            builder: (_, _) => const WorkerDashboardScreen(),
          ),
        ],
      ),

      // ── Admin routes (shell with bottom nav)
      ShellRoute(
        builder: (_, state, child) => _AdminShell(state: state, child: child),
        routes: [
          GoRoute(
            path: AppRoutes.adminPanel,
            builder: (_, _) => const AdminPanelScreen(),
          ),
          GoRoute(
            path: AppRoutes.adminAnalytics,
            builder: (_, _) => const AdminAnalyticsScreen(),
          ),
        ],
      ),

      // ── Error / permission-denied page
      GoRoute(
        path: AppRoutes.error,
        builder: (_, state) {
          final extra = state.extra;
          String? title;
          String? message;
          if (extra is Map) {
            title = extra['title'] as String?;
            message = extra['message'] as String?;
          }
          return AppErrorScreen(title: title, message: message);
        },
      ),
    ],
  );
});
