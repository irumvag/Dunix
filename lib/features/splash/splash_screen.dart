import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../auth/providers/auth_provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/router/app_router.dart';
import '../../core/widgets/app_logo.dart';
import '../../models/user_model.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fadeIn;
  late final Animation<double> _slideUp;

  bool _navigated = false;

  // ── Matches RouteGuards._roleHome — navigate each role to its own home ───────
  static String _roleHome(UserRole role) => switch (role) {
        UserRole.admin => AppRoutes.adminPanel,
        UserRole.owner => AppRoutes.ownerDashboard,
        UserRole.worker => AppRoutes.workerDashboard,
        UserRole.user => AppRoutes.home,
      };

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fadeIn = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _slideUp = Tween<double>(begin: 30, end: 0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOut),
    );
    _ctrl.forward();
    _checkAndNavigate();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _checkAndNavigate() async {
    // Minimum splash display time
    await Future.delayed(const Duration(milliseconds: 2200));
    if (!mounted || _navigated) return;

    final authState = ref.read(authProvider);

    // Wait a bit more if auth is still loading
    if (authState.isLoading) {
      await Future.delayed(const Duration(milliseconds: 800));
      if (!mounted || _navigated) return;
    }

    _navigated = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('has_launched', true);

    if (!mounted) return;

    final currentAuth = ref.read(authProvider);
    if (currentAuth.isAuthenticated && currentAuth.user != null) {
      // Navigate to the role-specific home, not always /home
      context.go(_roleHome(currentAuth.user!.role));
    } else {
      context.go(AppRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final size = MediaQuery.sizeOf(context);

    // As soon as auth resolves (not loading), navigate
    if (!authState.isLoading && !_navigated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _navigated) return;
        _navigated = true;
        if (authState.isAuthenticated && authState.user != null) {
          context.go(_roleHome(authState.user!.role));
        } else {
          context.go(AppRoutes.login);
        }
      });
    }

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        // ── Brand-matching crimson gradient (matches AppBar & login header) ──
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.primary,        // Deep crimson
              Color(0xFF8B0000),        // Dark crimson
              Color(0xFF5C0000),        // Very dark crimson
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(flex: 2),

              // ── Logo ──────────────────────────────────────────────────────
              AnimatedBuilder(
                animation: _ctrl,
                builder: (_, child) => Opacity(
                  opacity: _fadeIn.value,
                  child: Transform.translate(
                    offset: Offset(0, _slideUp.value),
                    child: child,
                  ),
                ),
                child: const AppLogo(
                  size: 100,
                  showText: true,
                  showTagline: true,
                  light: true,
                ),
              ),

              const Spacer(flex: 2),

              // ── Returning user greeting ───────────────────────────────────
              AnimatedBuilder(
                animation: _fadeIn,
                builder: (context, child) => Opacity(
                  opacity: _fadeIn.value,
                  child: _WelcomeBack(authState: authState),
                ),
              ),

              SizedBox(height: size.height * 0.06),

              // ── Loading dots in brand golden yellow ───────────────────────
              const _LoadingDots(),

              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}

class _WelcomeBack extends StatelessWidget {
  final AuthState authState;
  const _WelcomeBack({required this.authState});

  @override
  Widget build(BuildContext context) {
    if (!authState.isAuthenticated) return const SizedBox.shrink();
    final name = authState.user?.name.split(' ').first ?? 'back';
    return Column(
      children: [
        Text(
          'Welcome back,',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Colors.white70,
                letterSpacing: 0.5,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          name,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
        ),
      ],
    );
  }
}

class _LoadingDots extends StatefulWidget {
  const _LoadingDots();

  @override
  State<_LoadingDots> createState() => _LoadingDotsState();
}

class _LoadingDotsState extends State<_LoadingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final delay = i / 3;
            final t = (_ctrl.value - delay).clamp(0.0, 1.0);
            final scale = 0.5 + 0.5 * (1 - (2 * t - 1).abs());
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Transform.scale(
                scale: scale,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    // Golden yellow dots on crimson — on-brand
                    color: AppColors.secondary
                        .withValues(alpha: 0.5 + 0.5 * scale),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
