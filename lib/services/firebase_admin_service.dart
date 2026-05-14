import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';
import '../models/analytics_model.dart';
import 'admin_service.dart';

class FirebaseAdminService implements AdminService {
  final _db = FirebaseFirestore.instance;

  @override
  Future<List<UserModel>> getAllUsers() async {
    final snap = await _db.collection('users').get();
    return snap.docs
        .map((d) => UserModel.fromJson({'id': d.id, ...d.data()}))
        .toList();
  }

  @override
  Future<void> approveOwner(String userId) async {
    await _db.collection('users').doc(userId).update({'ownerStatus': 'approved'});
    // Activate all restaurants owned by this user so their packages appear to customers
    final snap = await _db
        .collection('restaurants')
        .where('ownerId', isEqualTo: userId)
        .get();
    for (final doc in snap.docs) {
      await doc.reference.update({'isActive': true});
    }
  }

  @override
  Future<void> rejectOwner(String userId) async {
    await _db.collection('users').doc(userId).update({'ownerStatus': 'rejected'});
    // Deactivate all restaurants owned by this user so their packages are hidden
    final snap = await _db
        .collection('restaurants')
        .where('ownerId', isEqualTo: userId)
        .get();
    for (final doc in snap.docs) {
      await doc.reference.update({'isActive': false});
    }
  }

  @override
  Future<AdminAnalytics> getAnalytics() async {
    final results = await Future.wait([
      _db.collection('users').get(),
      _db.collection('restaurants').get(),
      _db.collection('purchases').get(),
      _db
          .collection('users')
          .where('role', isEqualTo: 'owner')
          .where('ownerStatus', isEqualTo: 'pending')
          .get(),
    ]);

    final users = results[0];
    final restaurants = results[1];
    final purchases = results[2];
    final pendingOwners = results[3];

    double totalRevenue = 0;
    int totalRedeemed = 0;
    final Map<String, double> revenueMap = {};

    for (final doc in purchases.docs) {
      final data = doc.data();
      final amount = (data['amountPaid'] as num?)?.toDouble() ?? 0;
      totalRevenue += amount;
      final status = data['status'] as String? ?? '';
      if (status == 'redeemed') totalRedeemed++;
      final purchasedAt = data['purchasedAt'] as String?;
      if (purchasedAt != null) {
        final day = purchasedAt.substring(0, 10);
        revenueMap[day] = (revenueMap[day] ?? 0) + amount;
      }
    }

    final total = purchases.docs.length;
    final redemptionRate = total > 0 ? totalRedeemed / total : 0.0;

    final revenueByDay = revenueMap.entries.map((e) {
      return RevenueDataPoint(
        date: DateTime.parse(e.key),
        revenue: e.value,
        redemptions: 0,
      );
    }).toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    return AdminAnalytics(
      totalUsers: users.docs.length,
      totalRestaurants: restaurants.docs.length,
      totalPackagesSold: total,
      totalRevenue: totalRevenue,
      redemptionRate: redemptionRate,
      pendingOwnerRequests: pendingOwners.docs.length,
      revenueByDay: revenueByDay,
    );
  }

  @override
  Future<void> deleteUser(String userId) async {
    // Mark as deleted rather than hard-delete (client can't delete Firebase Auth accounts)
    await _db.collection('users').doc(userId).update({'suspended': true, 'deleted': true});
  }

  @override
  Future<void> updateUserRole(String userId, UserRole role) async {
    await _db.collection('users').doc(userId).update({'role': role.name});
  }

  @override
  Future<void> suspendUser(String userId, bool suspend) async {
    await _db.collection('users').doc(userId).update({'suspended': suspend});
  }

  @override
  Future<void> addUser(UserModel user) async {
    final data = user.toJson()..remove('id');
    await _db.collection('users').doc(user.id).set(data);
  }

  @override
  Future<void> updateUserInfo(
      String userId, String name, String email, String? phone) async {
    final data = <String, dynamic>{'name': name, 'email': email};
    if (phone != null && phone.isNotEmpty) data['phone'] = phone;
    await _db.collection('users').doc(userId).update(data);
  }

  @override
  Future<List<Map<String, dynamic>>> getAllRedemptions() async {
    final snap = await _db
        .collection('purchases')
        .where('status', isEqualTo: 'redeemed')
        .get();

    // Collect unique user IDs to batch-fetch names
    final userIds = snap.docs.map((d) => d.data()['userId'] as String? ?? '').toSet();
    final Map<String, String> nameMap = {};
    for (final uid in userIds) {
      if (uid.isEmpty) continue;
      final u = await _db.collection('users').doc(uid).get();
      if (u.exists) nameMap[uid] = u.data()?['name'] as String? ?? uid;
    }

    return snap.docs.map((d) {
      final data = d.data();
      final uid = data['userId'] as String? ?? '';
      return {
        'id': d.id,
        'customerName': nameMap[uid] ?? 'Unknown',
        'packageName': data['packageTitle'] as String? ?? '',
        'restaurantId': data['restaurantId'] as String? ?? '',
        'amountPaid': (data['amountPaid'] as num?)?.toDouble() ?? 0.0,
        'redeemedAt': data['lastRedeemedAt'] ?? data['purchasedAt'] ?? '',
      };
    }).toList()
      ..sort((a, b) =>
          (b['redeemedAt'] as String).compareTo(a['redeemedAt'] as String));
  }
}
