import '../models/user_model.dart';
import '../models/analytics_model.dart';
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

// ── Factory ───────────────────────────────────────────────────────────────────
AdminService buildAdminService() => FirebaseAdminService();
