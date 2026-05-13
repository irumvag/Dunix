import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../models/user_model.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/services/fcm_service.dart';
import '../../../services/auth_service.dart';
import '../../../mock/mock_flag.dart';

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

// ── Auth Notifier (ChangeNotifier so GoRouter can use refreshListenable) ──────
class AuthNotifier extends ChangeNotifier {
  final SecureStorageService _storage;
  final AuthService _service;

  AuthState _state = const AuthState();
  AuthState get state => _state;

  AuthNotifier(this._storage, this._service) {
    _restoreSession();
  }

  // Restore user from secure storage on cold start (or Firebase Auth if enabled)
  Future<void> _restoreSession() async {
    _emit(_state.copyWith(isLoading: true));
    if (useFirebase) {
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
            _emit(_state.copyWith(user: user, isLoading: false));
            // Save FCM token so other devices can push to this user
            FcmService.saveFcmToken(firebaseUser.uid);
            return;
          }
        } catch (_) {}
      }
      _emit(_state.copyWith(isLoading: false));
    } else {
      final user = await _storage.getUser();
      _emit(_state.copyWith(user: user, isLoading: false));
    }
  }

  void _emit(AuthState next) {
    _state = next;
    notifyListeners();
  }

  // ── Login ─────────────────────────────────────────────────────────────────
  Future<void> login(String email, String password) async {
    _emit(_state.copyWith(isLoading: true, clearError: true));
    try {
      final result = await _service.login(email, password);
      await _storage.saveTokens(result.token, result.refreshToken);
      await _storage.saveUser(result.user);
      _emit(AuthState(user: result.user));
      // Save FCM token for push targeting
      if (useFirebase) FcmService.saveFcmToken(result.user.id);
    } catch (e) {
      _emit(_state.copyWith(isLoading: false, error: e.toString()));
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
    _emit(_state.copyWith(isLoading: true, clearError: true));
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
      if (useFirebase) FcmService.saveFcmToken(result.user.id);
    } catch (e) {
      _emit(_state.copyWith(isLoading: false, error: e.toString()));
      rethrow;
    }
  }

  // ── Google Sign-In ────────────────────────────────────────────────────────
  Future<void> loginWithGoogle() async {
    _emit(_state.copyWith(isLoading: true, clearError: true));
    try {
      final result = await _service.signInWithGoogle();
      await _storage.saveTokens(result.token, result.refreshToken);
      await _storage.saveUser(result.user);
      _emit(AuthState(user: result.user));
      if (useFirebase) FcmService.saveFcmToken(result.user.id);
    } catch (e) {
      _emit(_state.copyWith(isLoading: false, error: e.toString()));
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
    final uid = _state.user?.id;
    if (uid == null) return;
    await _service.updateProfile(
      uid,
      name,
      phone,
      businessName: businessName,
      businessRegistrationNumber: businessRegistrationNumber,
    );
    // Refresh local state with updated info
    final updated = _state.user!.copyWith(
      name: name,
      phone: phone,
      businessName: businessName,
      businessRegistrationNumber: businessRegistrationNumber,
    );
    await _storage.saveUser(updated);
    _emit(_state.copyWith(user: updated));
  }

  // ── Logout ────────────────────────────────────────────────────────────────
  Future<void> logout() async {
    if (useFirebase) await FirebaseAuth.instance.signOut();
    await _storage.clearAll();
    _emit(const AuthState());
  }

  /// Clear the current error, if any.
  /// Guard: if there is no error, skip the emit entirely so GoRouter's
  /// refreshListenable does NOT fire on every keystroke — preventing the
  /// keyboard show/hide loop caused by unnecessary notifyListeners() calls.
  void clearError() {
    if (_state.error == null) return;
    _emit(_state.copyWith(clearError: true));
  }
}

// ── Providers ─────────────────────────────────────────────────────────────────
final secureStorageProvider = Provider<SecureStorageService>(
  (ref) => SecureStorageService(),
);

final authServiceProvider = Provider<AuthService>(
  (ref) => buildAuthService(),
);

final authProvider = ChangeNotifierProvider<AuthNotifier>(
  (ref) => AuthNotifier(
    ref.read(secureStorageProvider),
    ref.read(authServiceProvider),
  ),
);
