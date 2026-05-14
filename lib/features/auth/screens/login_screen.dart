import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/router/app_router.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/app_logo.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscurePass = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    // Clear any previous auth error
    ref.read(authProvider.notifier).clearError();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await ref
        .read(authProvider.notifier)
        .login(_emailCtrl.text.trim(), _passCtrl.text);
    // On success GoRouter navigates away automatically.
    // On failure the error lands in authState.error which drives the banner.
  }

  Future<void> _loginWithGoogle() async {
    ref.read(authProvider.notifier).clearError();
    await ref.read(authProvider.notifier).loginWithGoogle();
  }

  /// Converts raw exception/error strings into human-readable sentences.
  String _friendlyError(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('no account found') ||
        lower.contains('account_not_found') ||
        lower.contains('user-not-found') ||
        lower.contains('user_not_found')) {
      return 'No account found with these details.\n'
          'Please check your email / phone or create a new account.';
    }
    if (lower.contains('incorrect password') ||
        lower.contains('unauthorized') ||
        lower.contains('wrong-password') ||
        lower.contains('wrong_password') ||
        lower.contains('invalid-credential') ||
        lower.contains('invalid_credential') ||
        lower.contains('invalid login credentials') ||
        lower.contains('invalid_login_credentials')) {
      return 'Incorrect email or password.\n';
    }
    if (lower.contains('disabled') || lower.contains('account_disabled')) {
      return 'This account has been disabled. Please contact support.';
    }
    if (lower.contains('invalid-email') || lower.contains('invalid_email')) {
      return 'Please enter a valid email address.';
    }
    if (lower.contains('network') || lower.contains('connection')) {
      return 'No internet connection. Please check your network and try again.';
    }
    if (lower.contains('too-many-requests') ||
        lower.contains('too_many_requests')) {
      return 'Too many failed attempts. Please wait before trying again.';
    }
    if (lower.contains('google sign-in cancelled') ||
        lower.contains('google sign-in canceled')) {
      return 'Google sign-in was cancelled.';
    }
    return raw
        .replaceFirst('Exception: ', '')
        .replaceFirst('AppException: ', '');
  }

  @override
  Widget build(BuildContext context) {
    // Watch auth state — error and loading come from here, not local state
    final authState = ref.watch(authProvider);
    final isLoading = authState.isLoading;
    final errorMsg = authState.error != null
        ? _friendlyError(authState.error!)
        : null;

    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              // ── Header banner ────────────────────────────────────────────
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 48),
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(40),
                    bottomRight: Radius.circular(40),
                  ),
                ),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AppLogo(
                      size: 80,
                      showText: true,
                      showTagline: true,
                      light: true,
                    ),
                  ],
                ),
              ),

              // ── Form ─────────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome back',
                        style: theme.textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Sign in to continue',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 28),

                      // Email / phone field
                      TextFormField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        onChanged: (_) =>
                            ref.read(authProvider.notifier).clearError(),
                        decoration: const InputDecoration(
                          labelText: 'Email or Phone Number',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Email or phone is required';
                          }
                          final s = v.trim();
                          final isEmail = s.contains('@');
                          final isPhone = RegExp(
                            r'^\+?[0-9]{9,15}$',
                          ).hasMatch(s);
                          if (!isEmail && !isPhone) {
                            return 'Enter a valid email or phone number';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // Password field
                      TextFormField(
                        controller: _passCtrl,
                        obscureText: _obscurePass,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _login(),
                        onChanged: (_) =>
                            ref.read(authProvider.notifier).clearError(),
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePass
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                            onPressed: () =>
                                setState(() => _obscurePass = !_obscurePass),
                          ),
                        ),
                        validator: (v) => (v == null || v.isEmpty)
                            ? 'Password is required'
                            : null,
                      ),

                      // Forgot password link
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () =>
                              context.push(AppRoutes.forgotPassword),
                          child: Text(
                            'Forgot Password?',
                            style: TextStyle(
                              color: theme.colorScheme.primary,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),

                      // ── Error banner (driven by provider state) ───────────
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        transitionBuilder: (child, anim) => SizeTransition(
                          sizeFactor: anim,
                          axisAlignment: -1,
                          child: FadeTransition(opacity: anim, child: child),
                        ),
                        child: errorMsg != null
                            ? Padding(
                                key: const ValueKey('error_banner'),
                                padding: const EdgeInsets.only(
                                  bottom: 16,
                                  top: 4,
                                ),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppColors.error.withValues(
                                      alpha: 0.09,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppColors.error.withValues(
                                        alpha: 0.5,
                                      ),
                                      width: 1.2,
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Icon(
                                        Icons.warning_amber_rounded,
                                        color: AppColors.error,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              'Sign in failed',
                                              style: TextStyle(
                                                color: AppColors.error,
                                                fontWeight: FontWeight.w700,
                                                fontSize: 13,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              errorMsg,
                                              style: const TextStyle(
                                                color: AppColors.error,
                                                fontSize: 13,
                                                height: 1.45,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: () => ref
                                            .read(authProvider.notifier)
                                            .clearError(),
                                        child: const Icon(
                                          Icons.close,
                                          size: 16,
                                          color: AppColors.error,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : const SizedBox(
                                key: ValueKey('no_error'),
                                height: 12,
                              ),
                      ),

                      // Sign In button
                      PrimaryButton(
                        label: 'Sign In',
                        onPressed: isLoading ? null : _login,
                        isLoading: isLoading,
                        icon: Icons.login,
                      ),
                      const SizedBox(height: 16),

                      // "or" divider
                      Row(
                        children: [
                          const Expanded(child: Divider()),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              'or',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                          const Expanded(child: Divider()),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Google Sign-In button
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: isLoading ? null : _loginWithGoogle,
                          icon: Image.asset(
                            'assets/images/google_logo.png',
                            height: 20,
                            width: 20,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.g_mobiledata,
                              size: 22,
                              color: AppColors.primary,
                            ),
                          ),
                          label: const Text('Continue with Google'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            side: BorderSide(
                              color: theme.colorScheme.outline.withValues(
                                alpha: 0.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      Center(
                        child: TextButton(
                          onPressed: () => context.push(AppRoutes.register),
                          child: RichText(
                            text: TextSpan(
                              text: "Don't have an account? ",
                              style: theme.textTheme.bodyMedium,
                              children: [
                                TextSpan(
                                  text: 'Register',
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
            ],
          ),
        ),
      ),
    );
  }
}
