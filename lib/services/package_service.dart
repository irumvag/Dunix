import '../models/meal_package_model.dart';
import 'firebase_package_service.dart';

abstract class PackageService {
  Future<List<MealPackageModel>> getActivePackages();
  Future<List<MealPackageModel>> getOwnerPackages(String ownerId);
  Future<MealPackageModel> createPackage(MealPackageModel pkg);
  Future<MealPackageModel> updatePackage(MealPackageModel pkg);
  Future<void> deletePackage(String packageId);
  Future<void> toggleActive(String packageId, bool isActive);
}

// ── Factory ───────────────────────────────────────────────────────────────────
PackageService buildPackageService() => FirebasePackageService();
