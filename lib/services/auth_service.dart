import '../models/user_model.dart';
import '../core/errors/app_exception.dart';
import '../core/network/dio_client.dart';
import '../core/constants/api_endpoints.dart';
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

// ── Real API ──────────────────────────────────────────────────────────────────
class ApiAuthService implements AuthService {
  final DioClient _dio;
  ApiAuthService(this._dio);

  @override
  Future<({UserModel user, String token, String refreshToken})> login(
    String email,
    String password,
  ) async {
    final res = await _dio.client.post(
      ApiEndpoints.login,
      data: {'email': email, 'password': password},
    );
    return (
      user: UserModel.fromJson(res.data['user'] as Map<String, dynamic>),
      token: res.data['accessToken'] as String,
      refreshToken: res.data['refreshToken'] as String,
    );
  }

  @override
  Future<({UserModel user, String token, String refreshToken})> register(
    String name,
    String email,
    String password,
    String? phone,
    UserRole role, {
    String? businessName,
    String? businessRegistrationNumber,
    String? businessDocumentUrl,
  }) async {
    final res = await _dio.client.post(
      ApiEndpoints.register,
      data: {
        'name': name,
        'email': email,
        'password': password,
        'phone': ?phone,
        'role': role.name,
        'businessName': ?businessName,
        'businessRegistrationNumber': ?businessRegistrationNumber,
        'businessDocumentUrl': ?businessDocumentUrl,
      },
    );
    return (
      user: UserModel.fromJson(res.data['user'] as Map<String, dynamic>),
      token: res.data['accessToken'] as String,
      refreshToken: res.data['refreshToken'] as String,
    );
  }

  @override
  Future<({UserModel user, String token, String refreshToken})>
  signInWithGoogle() async {
    throw AppException('Google Sign-In not supported via REST API.');
  }

  @override
  Future<void> resetPassword(String email) async {
    await _dio.client.post('/auth/reset-password', data: {'email': email});
  }

  @override
  Future<void> updateProfile(
    String uid,
    String name,
    String? phone, {
    String? businessName,
    String? businessRegistrationNumber,
  }) async {
    await _dio.client.put(
      '/users/$uid',
      data: {
        'name': name,
        'phone': ?phone,
        'businessName': ?businessName,
        'businessRegistrationNumber': ?businessRegistrationNumber,
      },
    );
  }

  @override
  Future<void> saveFcmToken(String fcmToken) async {
    await _dio.client.post(ApiEndpoints.fcmToken, data: {'token': fcmToken});
  }
}

// ── Provider factory ──────────────────────────────────────────────────────────
AuthService buildAuthService([DioClient? dio]) => FirebaseAuthService();
