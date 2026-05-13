import '../models/user_model.dart';
import '../models/analytics_model.dart';
import '../mock/mock_flag.dart';
import '../mock/mock_data.dart';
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

// ── Mock ──────────────────────────────────────────────────────────────────────
class MockAdminService implements AdminService {
  @override
  Future<List<UserModel>> getAllUsers() async {
    await Future.delayed(const Duration(milliseconds: 600));
    return List.from(MockData.users);
  }

  @override
  Future<void> approveOwner(String userId) async {
    await Future.delayed(const Duration(milliseconds: 500));
    MockData.approveUser(userId);
  }

  @override
  Future<void> rejectOwner(String userId) async {
    await Future.delayed(const Duration(milliseconds: 500));
    MockData.rejectUser(userId);
  }

  @override
  Future<AdminAnalytics> getAnalytics() async {
    await Future.delayed(const Duration(milliseconds: 700));
    return MockData.adminAnalytics();
  }

  @override
  Future<void> deleteUser(String userId) async {
    await Future.delayed(const Duration(milliseconds: 300));
    MockData.deleteUser(userId);
  }

  @override
  Future<void> updateUserRole(String userId, UserRole role) async {
    await Future.delayed(const Duration(milliseconds: 300));
    MockData.updateUserRole(userId, role);
  }

  @override
  Future<void> suspendUser(String userId, bool suspend) async {
    await Future.delayed(const Duration(milliseconds: 300));
    if (suspend) {
      MockData.suspendUser(userId);
    } else {
      MockData.unsuspendUser(userId);
    }
  }

  @override
  Future<void> addUser(UserModel user) async {
    await Future.delayed(const Duration(milliseconds: 300));
    MockData.addUser(user);
  }

  @override
  Future<void> updateUserInfo(String userId, String name, String email, String? phone) async {
    await Future.delayed(const Duration(milliseconds: 300));
    // Mock update — find and replace in MockData.users
    final idx = MockData.users.indexWhere((u) => u.id == userId);
    if (idx != -1) {
      MockData.users[idx] = MockData.users[idx].copyWith(name: name, phone: phone);
    }
  }

  @override
  Future<List<Map<String, dynamic>>> getAllRedemptions() async {
    await Future.delayed(const Duration(milliseconds: 400));
    return MockData.purchases
        .where((p) => p.status.name == 'redeemed')
        .map((p) => {
              'id': p.id,
              'customerName': MockData.users
                  .firstWhere((u) => u.id == p.userId,
                      orElse: () => MockData.users.first)
                  .name,
              'packageName': p.packageTitle,
              'restaurantId': p.restaurantId,
              'amountPaid': p.amountPaid,
              'redeemedAt': (p.lastRedeemedAt ?? p.purchasedAt).toIso8601String(),
            })
        .toList();
  }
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
    // Parse from API — simplified for now
    return MockData.adminAnalytics();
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
AdminService buildAdminService([DioClient? dio]) {
  if (useMock) return MockAdminService();
  if (useFirebase) return FirebaseAdminService();
  return ApiAdminService(dio!);
}
