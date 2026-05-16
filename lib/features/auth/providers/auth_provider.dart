import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../models/user_model.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/services/fcm_service.dart';
import '../../../services/auth_service.dart';

// ── Auth State ────────────────────────────────────────────────────────────────
class AuthState {
  final UserModel? user;
  final bool isLoading;
  final String? error;

  const AuthState({this.user, this.isLoading = false, this.error});

  bool get isAuthenticated => user != null;

  AuthState copyWith({
    UserModel? user,
    bool? isLoading,
    String? error,
    bool clearUser = false,
    bool clearError = false,
  }) =>
      AuthState(
        user: clearUser ? null : (user ?? this.user),
        isLoading: isLoading ?? this.isLoading,
        error: clearError ? null : (error ?? this.error),
      );
}

// ── Auth Notifier ─────────────────────────────────────────────────────────────
// Implements Listenable manually so GoRouter can use it as refreshListenable.
class AuthNotifier extends Notifier<AuthState> implements Listenable {
  final List<VoidCallback> _routerListeners = [];

  @override
  void addListener(VoidCallback listener) => _routerListeners.add(listener);

  @override
  void removeListener(VoidCallback listener) => _routerListeners.remove(listener);

  void _notifyGoRouter() {
    for (final cb in [..._routerListeners]) {
      cb();
    }
  }

  @override
  AuthState build() {
    Future(() => _restoreSession());
    return const AuthState(isLoading: true);
  }

  SecureStorageService get _storage => ref.read(secureStorageProvider);
  AuthService get _service => ref.read(authServiceProvider);

  void _emit(AuthState next) {
    state = next;
    _notifyGoRouter();
  }

  Future<void> _restoreSession() async {
    _emit(state.copyWith(isLoading: true));
    final firebaseUser = FirebaseAuth.instance.currentUser;
    if (firebaseUser != null) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(firebaseUser.uid)
            .get();
        if (doc.exists) {
          final user =
              UserModel.fromJson({'id': firebaseUser.uid, ...doc.data()!});
          await _storage.saveUser(user);
          _emit(state.copyWith(user: user, isLoading: false));
          unawaited(FcmService.saveFcmToken(firebaseUser.uid));
          return;
        }
      } catch (e, st) {
        debugPrint('[Auth] _restoreSession failed: $e\n$st');
        _emit(state.copyWith(
          isLoading: false,
          error: 'Could not restore your session. Please log in again.',
        ));
        return;
      }
    }
    _emit(state.copyWith(isLoading: false));
  }

  // ── Login ─────────────────────────────────────────────────────────────────
  Future<void> login(String email, String password) async {
    _emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final result = await _service.login(email, password);
      await _storage.saveTokens(result.token, result.refreshToken);
      await _storage.saveUser(result.user);
      _emit(AuthState(user: result.user));
      unawaited(FcmService.saveFcmToken(result.user.id));
    } catch (e) {
      _emit(state.copyWith(isLoading: false, error: e.toString()));
      rethrow;
    }
  }

  // ── Register ──────────────────────────────────────────────────────────────
  Future<void> register(
    String name,
    String email,
    String password,
    String? phone,
    UserRole role, {
    String? businessName,
    String? businessRegistrationNumber,
    String? businessDocumentUrl,
  }) async {
    _emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final result = await _service.register(
        name,
        email,
        password,
        phone,
        role,
        businessName: businessName,
        businessRegistrationNumber: businessRegistrationNumber,
        businessDocumentUrl: businessDocumentUrl,
      );
      await _storage.saveTokens(result.token, result.refreshToken);
      await _storage.saveUser(result.user);
      _emit(AuthState(user: result.user));
      unawaited(FcmService.saveFcmToken(result.user.id));
    } catch (e) {
      _emit(state.copyWith(isLoading: false, error: e.toString()));
      rethrow;
    }
  }

  // ── Google Sign-In ────────────────────────────────────────────────────────
  Future<void> loginWithGoogle() async {
    _emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final result = await _service.signInWithGoogle();
      await _storage.saveTokens(result.token, result.refreshToken);
      await _storage.saveUser(result.user);
      _emit(AuthState(user: result.user));
      unawaited(FcmService.saveFcmToken(result.user.id));
    } catch (e) {
      _emit(state.copyWith(isLoading: false, error: e.toString()));
      rethrow;
    }
  }

  // ── Reset Password ────────────────────────────────────────────────────────
  Future<void> resetPassword(String email) async {
    await _service.resetPassword(email);
  }

  // ── Update Profile ────────────────────────────────────────────────────────
  Future<void> updateProfile(
    String name,
    String? phone, {
    String? businessName,
    String? businessRegistrationNumber,
  }) async {
    final uid = state.user?.id;
    if (uid == null) return;
    await _service.updateProfile(
      uid,
      name,
      phone,
      businessName: businessName,
      businessRegistrationNumber: businessRegistrationNumber,
    );
    final updated = state.user!.copyWith(
      name: name,
      phone: phone,
      businessName: businessName,
      businessRegistrationNumber: businessRegistrationNumber,
    );
    await _storage.saveUser(updated);
    _emit(state.copyWith(user: updated));
  }

  // ── Apply for restaurant owner status ────────────────────────────────────
  Future<void> applyForOwner({
    required String businessName,
    String? businessRegNumber,
  }) async {
    final uid = state.user?.id;
    if (uid == null) return;
    await FirebaseFirestore.instance.collection('users').doc(uid).update({
      'ownerStatus': 'pending',
      if (businessName.isNotEmpty) 'businessName': businessName,
      if (businessRegNumber?.isNotEmpty == true)
        'businessRegistrationNumber': businessRegNumber,
    });
    final updated = state.user!.copyWith(
      ownerStatus: OwnerStatus.pending,
      businessName: businessName.isNotEmpty ? businessName : state.user!.businessName,
      businessRegistrationNumber:
          businessRegNumber?.isNotEmpty == true ? businessRegNumber : state.user!.businessRegistrationNumber,
    );
    await _storage.saveUser(updated);
    _emit(state.copyWith(user: updated));
  }

  // ── Logout ────────────────────────────────────────────────────────────────
  Future<void> logout() async {
    await FcmService.cancelFcmTokenListener();
    await FirebaseAuth.instance.signOut();
    await _storage.clearAll();
    _emit(const AuthState());
  }

  /// Skip emit if no error — prevents GoRouter refresh on every keystroke.
  void clearError() {
    if (state.error == null) return;
    _emit(state.copyWith(clearError: true));
  }
}

// ── Providers ─────────────────────────────────────────────────────────────────
final secureStorageProvider = Provider<SecureStorageService>(
  (ref) => SecureStorageService(),
);

final authServiceProvider = Provider<AuthService>(
  (ref) => buildAuthService(),
);

final authProvider = NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);
