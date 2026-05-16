import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../models/user_model.dart';
import '../../../models/analytics_model.dart';
import '../../../models/dispute_model.dart';
import '../../../services/admin_service.dart';
import '../../../services/dispute_service.dart';

final adminServiceProvider = Provider<AdminService>(
  (ref) => buildAdminService(),
);

// ── User management ────────────────────────────────────────────────────────────
class AdminUserNotifier extends Notifier<AsyncValue<List<UserModel>>> {
  @override
  AsyncValue<List<UserModel>> build() {
    Future(() => load());
    return const AsyncLoading();
  }

  AdminService get _service => ref.read(adminServiceProvider);

  Future<void> load() async {
    state = const AsyncLoading();
    try {
      final users = await _service.getAllUsers();
      state = AsyncData(users);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  Future<void> approve(String userId) async {
    await _service.approveOwner(userId);
    state.whenData((users) {
      state = AsyncData(users
          .map((u) => u.id == userId
              ? u.copyWith(ownerStatus: OwnerStatus.approved)
              : u)
          .toList());
    });
  }

  Future<void> reject(String userId) async {
    await _service.rejectOwner(userId);
    state.whenData((users) {
      state = AsyncData(users
          .map((u) => u.id == userId
              ? u.copyWith(ownerStatus: OwnerStatus.rejected)
              : u)
          .toList());
    });
  }

  Future<void> deleteUser(String userId) async {
    final prev = state.asData?.value ?? [];
    state = AsyncData(prev.where((u) => u.id != userId).toList());
    try {
      await _service.deleteUser(userId);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  Future<void> updateRole(String userId, UserRole role) async {
    await _service.updateUserRole(userId, role);
    state.whenData((users) => state = AsyncData(
        users.map((u) => u.id == userId ? u.copyWith(role: role) : u).toList()));
  }

  Future<void> suspendUser(String userId, bool suspend) async {
    await _service.suspendUser(userId, suspend);
    state.whenData((users) => state = AsyncData(users
        .map((u) => u.id == userId ? u.copyWith(suspended: suspend) : u)
        .toList()));
  }

  Future<void> addUser(String name, String email, UserRole role) async {
    final user = UserModel(
      id: FirebaseFirestore.instance.collection('users').doc().id,
      name: name,
      email: email,
      role: role,
      suspended: false,
    );
    await _service.addUser(user);
    state.whenData(
        (users) => state = AsyncData([...users, user]));
  }

  Future<void> updateUserInfo(
      String userId, String name, String email, String? phone) async {
    await _service.updateUserInfo(userId, name, email, phone);
    state.whenData((users) => state = AsyncData(users
        .map((u) => u.id == userId
            ? u.copyWith(name: name, phone: phone)
            : u)
        .toList()));
  }
}

final adminUserProvider =
    NotifierProvider<AdminUserNotifier, AsyncValue<List<UserModel>>>(
  AdminUserNotifier.new,
);

// ── Analytics ──────────────────────────────────────────────────────────────────
class AdminAnalyticsNotifier extends Notifier<AsyncValue<AdminAnalytics>> {
  @override
  AsyncValue<AdminAnalytics> build() {
    Future(() => load());
    return const AsyncLoading();
  }

  AdminService get _service => ref.read(adminServiceProvider);

  Future<void> load() async {
    state = const AsyncLoading();
    try {
      final data = await _service.getAnalytics();
      state = AsyncData(data);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }
}

final adminAnalyticsProvider =
    NotifierProvider<AdminAnalyticsNotifier, AsyncValue<AdminAnalytics>>(
  AdminAnalyticsNotifier.new,
);

// ── Redemptions ───────────────────────────────────────────────────────────────
final adminRedemptionsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final service = ref.read(adminServiceProvider);
  return service.getAllRedemptions();
});

// ── Disputes ──────────────────────────────────────────────────────────────────
final _disputeAdminServiceProvider = Provider<DisputeService>(
  (_) => buildDisputeService(),
);

class AdminDisputesNotifier
    extends Notifier<AsyncValue<List<DisputeModel>>> {
  @override
  AsyncValue<List<DisputeModel>> build() {
    Future(() => load());
    return const AsyncLoading();
  }

  DisputeService get _service => ref.read(_disputeAdminServiceProvider);

  Future<void> load() async {
    state = const AsyncLoading();
    try {
      final disputes = await _service.getAllDisputes();
      state = AsyncData(disputes);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  Future<void> resolveDispute(
    String disputeId,
    DisputeStatus status,
    String? adminNote,
  ) async {
    await _service.resolveDispute(disputeId, status, adminNote);
    state.whenData((disputes) {
      state = AsyncData(disputes.map((d) {
        if (d.id != disputeId) return d;
        return d.copyWith(
          status: status,
          adminNote: adminNote,
          resolvedAt: DateTime.now(),
        );
      }).toList());
    });
  }

  Future<void> flagOwner(String disputeId, String ownerId) async {
    await _service.flagOwner(ownerId);
    await resolveDispute(disputeId, DisputeStatus.ownerFlagged, null);
  }
}

final adminDisputesProvider =
    NotifierProvider<AdminDisputesNotifier, AsyncValue<List<DisputeModel>>>(
  AdminDisputesNotifier.new,
);
