import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/restaurant_model.dart';
import '../models/meal_package_model.dart';
import '../models/user_model.dart';
import 'restaurant_service.dart';

class FirebaseRestaurantService implements RestaurantService {
  final _db = FirebaseFirestore.instance;

  @override
  Future<List<RestaurantModel>> getAllRestaurants() async {
    final snap = await _db
        .collection('restaurants')
        .where('isActive', isEqualTo: true)
        .get();
    final restaurants = <RestaurantModel>[];
    for (final doc in snap.docs) {
      final packages = await _getPackagesForRestaurant(doc.id);
      restaurants.add(RestaurantModel.fromJson({
        'id': doc.id,
        ...doc.data(),
        'packages': packages.map((p) => p.toJson()).toList(),
      }));
    }
    return restaurants;
  }

  @override
  Future<RestaurantModel> getRestaurantById(String id) async {
    final doc = await _db.collection('restaurants').doc(id).get();
    if (!doc.exists) throw Exception('Restaurant not found: $id');
    final packages = await _getPackagesForRestaurant(id);
    return RestaurantModel.fromJson({
      'id': doc.id,
      ...doc.data()!,
      'packages': packages.map((p) => p.toJson()).toList(),
    });
  }

  @override
  Future<RestaurantModel?> getRestaurantByOwnerId(String ownerId) async {
    final snap = await _db
        .collection('restaurants')
        .where('ownerId', isEqualTo: ownerId)
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    final doc = snap.docs.first;
    final packages = await _getPackagesForRestaurant(doc.id);
    return RestaurantModel.fromJson({
      'id': doc.id,
      ...doc.data(),
      'packages': packages.map((p) => p.toJson()).toList(),
    });
  }

  @override
  Future<void> updatePaymentDetails(
    String restaurantId, {
    String? mtnMomoNumber,
    String? airtelMoneyNumber,
    String? paymentAccountName,
  }) async {
    // FieldValue.delete() removes the Firestore field when the caller passes null,
    // which is the correct way to "clear" a previously-set payment number.
    await _db.collection('restaurants').doc(restaurantId).update({
      'mtnMomoNumber': mtnMomoNumber ?? FieldValue.delete(),
      'airtelMoneyNumber': airtelMoneyNumber ?? FieldValue.delete(),
      'paymentAccountName': paymentAccountName ?? FieldValue.delete(),
    });
  }

  @override
  Future<RestaurantModel> createRestaurant(RestaurantModel restaurant) async {
    final ref = _db.collection('restaurants').doc();
    final data = {
      'ownerId': restaurant.ownerId,
      'name': restaurant.name,
      'description': restaurant.description,
      'address': restaurant.address,
      'cuisine': restaurant.cuisine,
      'isActive': false, // inactive until admin approves (or owner is already approved)
      'rating': restaurant.rating,
      if (restaurant.imageUrl != null) 'imageUrl': restaurant.imageUrl,
    };
    await ref.set(data);
    return restaurant.copyWith(id: ref.id);
  }

  @override
  Future<void> updateRestaurant(RestaurantModel restaurant) async {
    await _db.collection('restaurants').doc(restaurant.id).update({
      'name': restaurant.name,
      'description': restaurant.description,
      'address': restaurant.address,
      'cuisine': restaurant.cuisine,
      if (restaurant.imageUrl != null) 'imageUrl': restaurant.imageUrl,
    });
  }

  @override
  Future<List<UserModel>> getWorkers(String restaurantId) async {
    final snap = await _db
        .collection('users')
        .where('role', isEqualTo: 'worker')
        .where('restaurantId', isEqualTo: restaurantId)
        .get();
    return snap.docs
        .map((d) => UserModel.fromJson({'id': d.id, ...d.data()}))
        .toList();
  }

  @override
  Future<UserModel?> getUserByEmail(String email) async {
    final snap = await _db
        .collection('users')
        .where('email', isEqualTo: email.trim().toLowerCase())
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    final doc = snap.docs.first;
    return UserModel.fromJson({'id': doc.id, ...doc.data()});
  }

  @override
  Future<void> assignWorker(String userId, String restaurantId) async {
    await _db.collection('users').doc(userId).update({
      'role': 'worker',
      'restaurantId': restaurantId,
    });
  }

  @override
  Future<void> removeWorker(String userId) async {
    await _db.collection('users').doc(userId).update({
      'role': 'user',
      'restaurantId': FieldValue.delete(),
    });
  }

  Future<List<MealPackageModel>> _getPackagesForRestaurant(
      String restaurantId) async {
    // Single-field query only — compound queries require a composite Firestore
    // index that may not exist. Filter isActive client-side instead.
    final snap = await _db
        .collection('packages')
        .where('restaurantId', isEqualTo: restaurantId)
        .get();
    return snap.docs
        .map((d) => MealPackageModel.fromJson({'id': d.id, ...d.data()}))
        .where((p) => p.isActive)
        .toList();
  }
}
