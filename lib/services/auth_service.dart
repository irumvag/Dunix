import '../models/user_model.dart';
import 'firebase_auth_service.dart';

abstract class AuthService {
  Future<({UserModel user, String token, String refreshToken})> login(
    String emailOrPhone,
    String password,
  );
  Future<({UserModel user, String token, String refreshToken})> register(
    String name,
    String email,
    String password,
    String? phone,
    UserRole role, {
    String? businessName,
    String? businessRegistrationNumber,
    String? businessDocumentUrl,
  });
  Future<({UserModel user, String token, String refreshToken})>
  signInWithGoogle();
  Future<void> resetPassword(String email);
  Future<void> updateProfile(
    String uid,
    String name,
    String? phone, {
    String? businessName,
    String? businessRegistrationNumber,
  });
  Future<void> saveFcmToken(String fcmToken);
}

// ── Factory ───────────────────────────────────────────────────────────────────
AuthService buildAuthService() => FirebaseAuthService();
