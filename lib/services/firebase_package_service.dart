import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/meal_package_model.dart';
import 'package_service.dart';

class FirebasePackageService implements PackageService {
  final _db = FirebaseFirestore.instance;

  @override
  Future<List<MealPackageModel>> getActivePackages() async {
    // Filter only on isActive — compound query with expiresAt requires a
    // composite Firestore index that may not be deployed. Apply the remaining
    // filters (expiry, remaining slots) client-side after fetching.
    final snap = await _db
        .collection('packages')
        .where('isActive', isEqualTo: true)
        .get();
    final now = DateTime.now();
    return snap.docs
        .map((d) => MealPackageModel.fromJson({'id': d.id, ...d.data()}))
        .where((p) => p.remainingSlots > 0 && p.expiresAt.isAfter(now))
        .toList();
  }

  @override
  Future<List<MealPackageModel>> getOwnerPackages(String ownerId) async {
    // Get all restaurants owned by this owner
    final rSnap = await _db
        .collection('restaurants')
        .where('ownerId', isEqualTo: ownerId)
        .get();
    if (rSnap.docs.isEmpty) return [];
    final restaurantIds = rSnap.docs.map((d) => d.id).toList();

    // Firestore `whereIn` supports max 30 items per query — batch into chunks.
    final results = <MealPackageModel>[];
    for (var i = 0; i < restaurantIds.length; i += 30) {
      final chunk = restaurantIds.sublist(
          i, i + 30 > restaurantIds.length ? restaurantIds.length : i + 30);
      final pSnap = await _db
          .collection('packages')
          .where('restaurantId', whereIn: chunk)
          .get();
      results.addAll(pSnap.docs
          .map((d) => MealPackageModel.fromJson({'id': d.id, ...d.data()})));
    }
    return results;
  }

  @override
  Future<MealPackageModel> createPackage(MealPackageModel pkg) async {
    // Respect a caller-supplied ID so that subsequent storage uploads (which
    // need the package doc to already exist for the rule check) target the
    // same packageId.
    final ref = pkg.id.isEmpty
        ? _db.collection('packages').doc()
        : _db.collection('packages').doc(pkg.id);
    final data = pkg.toJson()..remove('id');
    data['remainingSlots'] = pkg.totalSlots; // ensure slots match total on create
    await ref.set(data);
    return pkg.copyWith(id: ref.id);
  }

  @override
  Future<MealPackageModel> updatePackage(MealPackageModel pkg) async {
    final data = pkg.toJson()..remove('id');
    await _db.collection('packages').doc(pkg.id).update(data);
    return pkg;
  }

  @override
  Future<void> deletePackage(String packageId) async {
    await _db.collection('packages').doc(packageId).delete();
  }

  @override
  Future<void> toggleActive(String packageId, bool isActive) async {
    await _db
        .collection('packages')
        .doc(packageId)
        .update({'isActive': isActive});
  }
}
