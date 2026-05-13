import '../models/meal_package_model.dart';
import '../mock/mock_flag.dart';
import '../mock/mock_data.dart';
import '../core/network/dio_client.dart';
import '../core/constants/api_endpoints.dart';
import 'firebase_package_service.dart';

abstract class PackageService {
  Future<List<MealPackageModel>> getActivePackages();
  Future<List<MealPackageModel>> getOwnerPackages(String ownerId);
  Future<MealPackageModel> createPackage(MealPackageModel pkg);
  Future<MealPackageModel> updatePackage(MealPackageModel pkg);
  Future<void> deletePackage(String packageId);
  Future<void> toggleActive(String packageId, bool isActive);
}

// ── Mock ──────────────────────────────────────────────────────────────────────
class MockPackageService implements PackageService {
  @override
  Future<List<MealPackageModel>> getActivePackages() async {
    await Future.delayed(const Duration(milliseconds: 600));
    return MockData.activePackages;
  }

  @override
  Future<List<MealPackageModel>> getOwnerPackages(String ownerId) async {
    await Future.delayed(const Duration(milliseconds: 500));
    final ownerRestaurantIds = MockData.restaurants
        .where((r) => r.ownerId == ownerId)
        .map((r) => r.id)
        .toSet();
    return MockData.packages
        .where((p) => ownerRestaurantIds.contains(p.restaurantId))
        .toList();
  }

  @override
  Future<MealPackageModel> createPackage(MealPackageModel pkg) async {
    await Future.delayed(const Duration(milliseconds: 800));
    final newPkg = pkg.copyWith(id: MockData.generateId());
    MockData.addPackage(newPkg);
    return newPkg;
  }

  @override
  Future<MealPackageModel> updatePackage(MealPackageModel pkg) async {
    await Future.delayed(const Duration(milliseconds: 600));
    MockData.updatePackage(pkg);
    return pkg;
  }

  @override
  Future<void> deletePackage(String packageId) async {
    await Future.delayed(const Duration(milliseconds: 500));
    MockData.deletePackage(packageId);
  }

  @override
  Future<void> toggleActive(String packageId, bool isActive) async {
    await Future.delayed(const Duration(milliseconds: 400));
    final pkg =
        MockData.packages.firstWhere((p) => p.id == packageId);
    MockData.updatePackage(pkg.copyWith(isActive: isActive));
  }
}

// ── Real API ──────────────────────────────────────────────────────────────────
class ApiPackageService implements PackageService {
  final DioClient _dio;
  ApiPackageService(this._dio);

  @override
  Future<List<MealPackageModel>> getActivePackages() async {
    final res = await _dio.client.get(ApiEndpoints.packages);
    return (res.data['data'] as List)
        .map((j) => MealPackageModel.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<MealPackageModel>> getOwnerPackages(String ownerId) async {
    final res = await _dio.client.get(ApiEndpoints.ownerPackages);
    return (res.data['data'] as List)
        .map((j) => MealPackageModel.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<MealPackageModel> createPackage(MealPackageModel pkg) async {
    final res = await _dio.client
        .post(ApiEndpoints.ownerPackages, data: pkg.toJson());
    return MealPackageModel.fromJson(res.data['data'] as Map<String, dynamic>);
  }

  @override
  Future<MealPackageModel> updatePackage(MealPackageModel pkg) async {
    final res = await _dio.client
        .put(ApiEndpoints.ownerPackageById(pkg.id), data: pkg.toJson());
    return MealPackageModel.fromJson(res.data['data'] as Map<String, dynamic>);
  }

  @override
  Future<void> deletePackage(String packageId) async {
    await _dio.client.delete(ApiEndpoints.ownerPackageById(packageId));
  }

  @override
  Future<void> toggleActive(String packageId, bool isActive) async {
    await _dio.client.patch(ApiEndpoints.ownerPackageById(packageId),
        data: {'isActive': isActive});
  }
}

// ── Factory ───────────────────────────────────────────────────────────────────
PackageService buildPackageService([DioClient? dio]) {
  if (useMock) return MockPackageService();
  if (useFirebase) return FirebasePackageService();
  return ApiPackageService(dio!);
}
