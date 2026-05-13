import '../models/purchase_model.dart';
import '../models/meal_package_model.dart';
import '../mock/mock_flag.dart';
import '../mock/mock_data.dart';
import '../core/errors/app_exception.dart';
import '../core/network/dio_client.dart';
import '../core/constants/api_endpoints.dart';
import '../core/services/firestore_service.dart';

abstract class PurchaseService {
  Future<List<PurchaseModel>> getUserPurchases(String userId);

  /// Create a purchase record. Does NOT generate redemption codes —
  /// codes are created on demand via [generateRedemptionCodes].
  Future<PurchaseModel> createPurchase(
      MealPackageModel package, String userId,
      {int quantity = 1});

  /// Generates one unique 6-char code per meal (quantity).
  /// Persists the list and returns it.
  Future<List<String>> generateRedemptionCodes(String purchaseId);

  /// Validates and redeems exactly one code within a purchase.
  /// Returns a [RedemptionResult] describing which meal was redeemed and
  /// how many remain.
  Future<RedemptionResult> redeemCode(
      String code, String ownerRestaurantId);
}

class RedemptionResult {
  final PurchaseModel purchase;
  final DateTime redeemedAt;
  final int mealNumber;   // 1-based index of the meal just redeemed
  final int totalMeals;

  const RedemptionResult({
    required this.purchase,
    required this.redeemedAt,
    required this.mealNumber,
    required this.totalMeals,
  });
}

// ── Mock ──────────────────────────────────────────────────────────────────────
class MockPurchaseService implements PurchaseService {
  @override
  Future<List<PurchaseModel>> getUserPurchases(String userId) async {
    await Future.delayed(const Duration(milliseconds: 600));
    return MockData.purchasesForUser(userId);
  }

  @override
  Future<PurchaseModel> createPurchase(
      MealPackageModel package, String userId,
      {int quantity = 1}) async {
    await Future.delayed(const Duration(milliseconds: 800));

    if (!package.isAvailable) {
      throw const AppException('This package is no longer available.');
    }

    final purchase = PurchaseModel(
      id: MockData.generateId(),
      userId: userId,
      packageId: package.id,
      restaurantId: package.restaurantId,
      packageTitle: package.title,
      restaurantName: package.restaurantName,
      amountPaid: package.totalPrice(quantity),
      status: PurchaseStatus.active,
      purchasedAt: DateTime.now(),
      expiresAt: package.expiresAt,
      quantity: quantity,
    );

    MockData.addPurchase(purchase);
    MockData.decrementSlots(package.id);
    return purchase;
  }

  @override
  Future<List<String>> generateRedemptionCodes(String purchaseId) async {
    await Future.delayed(const Duration(milliseconds: 500));
    return MockData.setRedemptionCodes(purchaseId);
  }

  @override
  Future<RedemptionResult> redeemCode(
      String code, String ownerRestaurantId) async {
    await Future.delayed(const Duration(milliseconds: 1200));

    final codeUpper = code.toUpperCase();

    // Find the purchase that owns this code
    PurchaseModel purchase;
    try {
      purchase = MockData.purchases.firstWhere(
          (p) => p.redemptionCodes.contains(codeUpper));
    } catch (_) {
      throw AppException.codeNotFound();
    }

    if (purchase.restaurantId != ownerRestaurantId) {
      throw AppException.wrongRestaurant();
    }
    if (purchase.isCodeUsed(codeUpper)) {
      throw AppException.alreadyRedeemed(
          purchase.lastRedeemedAt ?? purchase.purchasedAt);
    }
    if (purchase.status == PurchaseStatus.expired ||
        purchase.expiresAt.isBefore(DateTime.now())) {
      throw AppException.codeExpired();
    }

    final redeemedAt = MockData.addUsedCode(purchase.id, codeUpper);
    // Fetch the updated purchase
    final updated =
        MockData.purchases.firstWhere((p) => p.id == purchase.id);
    final mealNumber = updated.redeemedCount; // already incremented

    return RedemptionResult(
      purchase: updated,
      redeemedAt: redeemedAt,
      mealNumber: mealNumber,
      totalMeals: updated.quantity,
    );
  }
}

// ── Firebase (Firestore) ──────────────────────────────────────────────────────
class FirebasePurchaseService implements PurchaseService {
  @override
  Future<List<PurchaseModel>> getUserPurchases(String userId) =>
      FirestoreService.getUserPurchases(userId);

  @override
  Future<PurchaseModel> createPurchase(
      MealPackageModel package, String userId,
      {int quantity = 1}) async {
    if (!package.isAvailable) {
      throw const AppException('This package is no longer available.');
    }

    final purchase = PurchaseModel(
      id: _newId(),
      userId: userId,
      packageId: package.id,
      restaurantId: package.restaurantId,
      packageTitle: package.title,
      restaurantName: package.restaurantName,
      amountPaid: package.totalPrice(quantity),
      status: PurchaseStatus.pendingPayment,
      purchasedAt: DateTime.now(),
      expiresAt: package.expiresAt,
      quantity: quantity,
      packageType: package.packageType.name,
      mealsPerDay: package.mealsPerDay,
    );

    await FirestoreService.createPurchase(purchase);
    return purchase;
  }

  @override
  Future<List<String>> generateRedemptionCodes(String purchaseId) =>
      FirestoreService.generateCodes(purchaseId);

  @override
  Future<RedemptionResult> redeemCode(
      String code, String ownerRestaurantId) async {
    final result =
        await FirestoreService.redeemCode(code, ownerRestaurantId);
    return RedemptionResult(
      purchase: result.purchase,
      redeemedAt: result.redeemedAt,
      mealNumber: result.purchase.redeemedCount,
      totalMeals: result.purchase.quantity,
    );
  }

  String _newId() =>
      DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase();
}

// ── Real REST API (legacy) ────────────────────────────────────────────────────
class ApiPurchaseService implements PurchaseService {
  final DioClient _dio;
  ApiPurchaseService(this._dio);

  @override
  Future<List<PurchaseModel>> getUserPurchases(String userId) async {
    final res = await _dio.client.get(ApiEndpoints.purchases);
    return (res.data['data'] as List)
        .map((j) => PurchaseModel.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<PurchaseModel> createPurchase(
      MealPackageModel package, String userId,
      {int quantity = 1}) async {
    final res = await _dio.client.post(ApiEndpoints.purchases,
        data: {'packageId': package.id, 'quantity': quantity});
    return PurchaseModel.fromJson(res.data['data'] as Map<String, dynamic>);
  }

  @override
  Future<List<String>> generateRedemptionCodes(String purchaseId) async {
    final res = await _dio.client
        .post('${ApiEndpoints.purchases}/$purchaseId/generate-codes');
    return List<String>.from(res.data['codes'] as List);
  }

  @override
  Future<RedemptionResult> redeemCode(
      String code, String ownerRestaurantId) async {
    final res = await _dio.client.post(ApiEndpoints.redeemCode(code));
    final purchase =
        PurchaseModel.fromJson(res.data['purchase'] as Map<String, dynamic>);
    return RedemptionResult(
      purchase: purchase,
      redeemedAt: DateTime.now(),
      mealNumber: purchase.redeemedCount,
      totalMeals: purchase.quantity,
    );
  }
}

// ── Factory ───────────────────────────────────────────────────────────────────
PurchaseService buildPurchaseService([DioClient? dio]) {
  if (useMock) return MockPurchaseService();
  if (useFirebase) return FirebasePurchaseService();
  return ApiPurchaseService(dio!);
}
