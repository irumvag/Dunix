import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/purchase_model.dart';

/// Thin wrapper around Cloud Firestore.
///
/// All methods are guarded — only instantiated when [useFirebase] = true in
/// mock_flag.dart.  Without a google-services.json + Firebase.initializeApp()
/// call, [FirebaseFirestore.instance] will throw at runtime.
class FirestoreService {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static const _purchases = 'purchases';
  static const _packages = 'packages';

  // ── Create a new purchase (no code yet) ───────────────────────────────────
  static Future<void> createPurchase(PurchaseModel purchase) async {
    await _db.collection(_purchases).doc(purchase.id).set(purchase.toJson());
    // Atomically decrement remaining slots
    await _db.collection(_packages).doc(purchase.packageId).update({
      'remainingSlots': FieldValue.increment(-1),
    });
  }

  // ── Generate & persist one redemption code per meal ──────────────────────
  static Future<List<String>> generateCodes(String purchaseId) async {
    final doc = await _db.collection(_purchases).doc(purchaseId).get();
    final quantity = (doc.data()?['quantity'] as int?) ?? 1;
    final codes = List.generate(quantity, (_) => _randomCode());
    await _db.collection(_purchases).doc(purchaseId).update({
      'redemptionCodes': codes,
    });
    return codes;
  }

  static String _randomCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rng = Random.secure();
    return List.generate(6, (_) => chars[rng.nextInt(chars.length)]).join();
  }

  /// Legacy single-code generator — kept for backward compat.
  @Deprecated('Use generateCodes instead.')
  static Future<String> generateCode(String purchaseId) async =>
      (await generateCodes(purchaseId)).first;

  // ── Fetch all purchases for a user ────────────────────────────────────────
  static Future<List<PurchaseModel>> getUserPurchases(String userId) async {
    final snap = await _db
        .collection(_purchases)
        .where('userId', isEqualTo: userId)
        .get();
    final list = snap.docs
        .map((d) => PurchaseModel.fromJson({'id': d.id, ...d.data()}))
        .toList();
    list.sort((a, b) => b.purchasedAt.compareTo(a.purchasedAt));
    return list;
  }

  // ── Redeem a single code (owner validates) ───────────────────────────────
  /// Returns (purchase, redeemedAt) on success.
  /// Throws [AppException] on validation failure.
  static Future<({PurchaseModel purchase, DateTime redeemedAt})> redeemCode(
    String code,
    String ownerRestaurantId,
  ) async {
    final codeUpper = code.toUpperCase();
    final snap = await _db
        .collection(_purchases)
        .where('redemptionCodes', arrayContains: codeUpper)
        .limit(1)
        .get();

    if (snap.docs.isEmpty) throw _notFound();

    final doc = snap.docs.first;
    final purchase = PurchaseModel.fromJson({'id': doc.id, ...doc.data()});

    if (purchase.restaurantId != ownerRestaurantId) throw _wrongRestaurant();
    if (purchase.status == PurchaseStatus.expired ||
        purchase.expiresAt.isBefore(DateTime.now())) {
      throw _expired();
    }

    final now = DateTime.now();

    // ── Subscription redemption path ─────────────────────────────────────
    if (purchase.isSubscription) {
      if (!purchase.canRedeemToday) {
        throw Exception(
            'Daily meal limit reached (${purchase.mealsPerDay} per day). Come back tomorrow!');
      }
      final todayKey =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      await doc.reference.update({
        'lastRedeemedAt': now.toIso8601String(),
        'dailyRedemptions.$todayKey': FieldValue.increment(1),
      });
      final newDaily = Map<String, int>.from(purchase.dailyRedemptions);
      newDaily[todayKey] = (newDaily[todayKey] ?? 0) + 1;
      final updated = purchase.copyWith(
        lastRedeemedAt: now,
        dailyRedemptions: newDaily,
      );
      return (purchase: updated, redeemedAt: now);
    }

    // ── One-time redemption path ─────────────────────────────────────────
    if (purchase.isCodeUsed(codeUpper)) {
      throw _alreadyRedeemed(purchase.lastRedeemedAt ?? purchase.purchasedAt);
    }

    final newUsed = [...purchase.usedCodes, codeUpper];
    final fullyRedeemed = newUsed.length >= purchase.quantity;

    await doc.reference.update({
      'usedCodes': FieldValue.arrayUnion([codeUpper]),
      'lastRedeemedAt': now.toIso8601String(),
      if (fullyRedeemed) 'status': PurchaseStatus.redeemed.name,
    });

    final updated = purchase.copyWith(
      usedCodes: newUsed,
      lastRedeemedAt: now,
      status: fullyRedeemed ? PurchaseStatus.redeemed : purchase.status,
    );
    return (purchase: updated, redeemedAt: now);
  }

  // ── Payment confirmation (owner confirms they received payment) ──────────
  static Future<void> confirmPayment(String purchaseId) async {
    await _db.collection(_purchases).doc(purchaseId).update({
      'status': PurchaseStatus.active.name,
    });
  }

  static Future<void> rejectPayment(String purchaseId) async {
    await _db.collection(_purchases).doc(purchaseId).update({
      'status': PurchaseStatus.expired.name,
      'paymentRejectedAt': DateTime.now().toIso8601String(),
    });
  }

  // ── Fetch all purchases for a restaurant (owner view) ────────────────────
  static Future<List<PurchaseModel>> getRestaurantPurchases(
      String restaurantId) async {
    final snap = await _db
        .collection(_purchases)
        .where('restaurantId', isEqualTo: restaurantId)
        .get();
    final list = snap.docs
        .map((d) => PurchaseModel.fromJson({'id': d.id, ...d.data()}))
        .toList();
    list.sort((a, b) => b.purchasedAt.compareTo(a.purchasedAt));
    return list;
  }

  // ── Private exception helpers ─────────────────────────────────────────────
  static Exception _notFound() =>
      Exception('No purchase found for that code.');

  static Exception _wrongRestaurant() =>
      Exception('This code belongs to a different restaurant.');

  static Exception _alreadyRedeemed(DateTime at) =>
      Exception('This code was already redeemed on ${at.toLocal()}.');

  static Exception _expired() =>
      Exception('This code has expired.');
}
