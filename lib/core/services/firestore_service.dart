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

  // ── Generate & persist ONE redemption code (call once per meal) ──────────
  /// Enforces:
  ///   1. The previous generated code is fully redeemed (one active code).
  ///   2. The cooldown window has elapsed since the last generation.
  /// Throws on violation so the caller can show a clear message.
  static Future<String> generateNextCode(String purchaseId) async {
    return _db.runTransaction<String>((tx) async {
      final ref = _db.collection(_purchases).doc(purchaseId);
      final snap = await tx.get(ref);
      if (!snap.exists) throw Exception('Purchase not found.');
      final purchase =
          PurchaseModel.fromJson({'id': snap.id, ...snap.data()!});

      final blocked = purchase.codeGenerationBlockedReason;
      if (blocked != null) throw Exception(blocked);

      final code = _randomCode();
      final now = DateTime.now();
      tx.update(ref, {
        'redemptionCodes': FieldValue.arrayUnion([code]),
        'lastCodeGeneratedAt': now.toIso8601String(),
      });
      return code;
    });
  }

  /// Legacy — generates all codes at once. Kept for backward compat.
  static Future<List<String>> generateCodes(String purchaseId) async {
    final doc = await _db.collection(_purchases).doc(purchaseId).get();
    final quantity = (doc.data()?['quantity'] as int?) ?? 1;
    final existing = List<String>.from(
        (doc.data()?['redemptionCodes'] as List<dynamic>?) ?? []);
    final needed = quantity - existing.length;
    if (needed <= 0) return existing;
    final newCodes = List.generate(needed, (_) => _randomCode());
    await _db.collection(_purchases).doc(purchaseId).update({
      'redemptionCodes': [...existing, ...newCodes],
    });
    return [...existing, ...newCodes];
  }

  static String _randomCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rng = Random.secure();
    return List.generate(6, (_) => chars[rng.nextInt(chars.length)]).join();
  }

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
  /// Throws on validation failure.
  ///
  /// The check + write is wrapped in a Firestore transaction so two scanners
  /// hitting the same code simultaneously cannot both succeed.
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

    final docRef = snap.docs.first.reference;

    return _db.runTransaction((tx) async {
      final fresh = await tx.get(docRef);
      if (!fresh.exists) throw _notFound();
      final purchase =
          PurchaseModel.fromJson({'id': fresh.id, ...fresh.data()!});

      if (purchase.restaurantId != ownerRestaurantId) throw _wrongRestaurant();
      if (purchase.status == PurchaseStatus.expired ||
          purchase.expiresAt.isBefore(DateTime.now())) {
        throw _expired();
      }

      final now = DateTime.now();

      // ── Subscription redemption path ────────────────────────────────────
      if (purchase.isSubscription) {
        if (!purchase.canRedeemToday) {
          throw Exception(
              'Daily meal limit reached (${purchase.mealsPerDay} per day). Come back tomorrow!');
        }
        final todayKey =
            '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
        tx.update(docRef, {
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

      // ── One-time redemption path ────────────────────────────────────────
      if (purchase.isCodeUsed(codeUpper)) {
        throw _alreadyRedeemed(
            purchase.lastRedeemedAt ?? purchase.purchasedAt);
      }

      final newUsed = [...purchase.usedCodes, codeUpper];
      final fullyRedeemed = newUsed.length >= purchase.quantity;

      tx.update(docRef, {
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
    });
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

  // ── Cancel a pending purchase (customer cancels before payment confirmed) ──
  static Future<void> cancelPurchase(String purchaseId) async {
    final doc = await _db.collection(_purchases).doc(purchaseId).get();
    if (!doc.exists) return;
    final packageId = doc.data()?['packageId'] as String?;
    await _db.collection(_purchases).doc(purchaseId).update({
      'status': PurchaseStatus.expired.name,
      'cancelledAt': DateTime.now().toIso8601String(),
    });
    if (packageId != null) {
      await _db.collection(_packages).doc(packageId).update({
        'remainingSlots': FieldValue.increment(1),
      });
    }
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
