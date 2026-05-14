import '../models/purchase_model.dart';
import '../models/meal_package_model.dart';
import '../core/errors/app_exception.dart';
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

// ── Factory ───────────────────────────────────────────────────────────────────
PurchaseService buildPurchaseService() => FirebasePurchaseService();
