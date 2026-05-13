import '../models/user_model.dart';
import '../models/analytics_model.dart';
import '../core/network/dio_client.dart';
import '../core/constants/api_endpoints.dart';
import 'firebase_admin_service.dart';

abstract class AdminService {
  Future<List<UserModel>> getAllUsers();
  Future<void> approveOwner(String userId);
  Future<void> rejectOwner(String userId);
  Future<AdminAnalytics> getAnalytics();
  Future<void> deleteUser(String userId);
  Future<void> updateUserRole(String userId, UserRole role);
  Future<void> suspendUser(String userId, bool suspend);
  Future<void> addUser(UserModel user);
  Future<void> updateUserInfo(String userId, String name, String email, String? phone);
  Future<List<Map<String, dynamic>>> getAllRedemptions();
}

// ── Real API ──────────────────────────────────────────────────────────────────
class ApiAdminService implements AdminService {
  final DioClient _dio;
  ApiAdminService(this._dio);

  @override
  Future<List<UserModel>> getAllUsers() async {
    final res = await _dio.client.get(ApiEndpoints.adminUsers);
    return (res.data['data'] as List)
        .map((j) => UserModel.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> approveOwner(String userId) async {
    await _dio.client.post(ApiEndpoints.approveOwner(userId));
  }

  @override
  Future<void> rejectOwner(String userId) async {
    await _dio.client.post(ApiEndpoints.rejectOwner(userId));
  }

  @override
  Future<AdminAnalytics> getAnalytics() async {
    await _dio.client.get(ApiEndpoints.adminAnalytics);
    return const AdminAnalytics(
      totalUsers: 0,
      totalRestaurants: 0,
      totalPackagesSold: 0,
      totalRevenue: 0,
      redemptionRate: 0,
      pendingOwnerRequests: 0,
      revenueByDay: [],
    );
  }

  @override
  Future<void> deleteUser(String userId) async {
    await _dio.client.delete('/admin/users/$userId');
  }

  @override
  Future<void> updateUserRole(String userId, UserRole role) async {
    await _dio.client.patch('/admin/users/$userId/role',
        data: {'role': role.name});
  }

  @override
  Future<void> suspendUser(String userId, bool suspend) async {
    await _dio.client.patch('/admin/users/$userId/suspend',
        data: {'suspended': suspend});
  }

  @override
  Future<void> addUser(UserModel user) async {
    await _dio.client.post('/admin/users', data: user.toJson());
  }

  @override
  Future<void> updateUserInfo(String userId, String name, String email, String? phone) async {
    await _dio.client.patch('/admin/users/$userId',
        data: {'name': name, 'email': email, 'phone': phone});
  }

  @override
  Future<List<Map<String, dynamic>>> getAllRedemptions() async {
    final res = await _dio.client.get('/admin/redemptions');
    return List<Map<String, dynamic>>.from(res.data['data'] ?? []);
  }
}

// ── Factory ───────────────────────────────────────────────────────────────────
AdminService buildAdminService([DioClient? dio]) => FirebaseAdminService();
