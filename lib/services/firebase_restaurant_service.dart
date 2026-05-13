import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/restaurant_model.dart';
import '../models/meal_package_model.dart';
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
