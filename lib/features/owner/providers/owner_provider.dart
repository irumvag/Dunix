import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../models/meal_package_model.dart';
import '../../../models/analytics_model.dart';
import '../../../models/purchase_model.dart';
import '../../../mock/mock_data.dart';
import '../../../mock/mock_flag.dart';
import '../../../services/package_service.dart';
import '../../auth/providers/auth_provider.dart';
import '../../user/providers/restaurant_provider.dart';

// ── Owner packages ─────────────────────────────────────────────────────────────
class OwnerPackageNotifier
    extends StateNotifier<AsyncValue<List<MealPackageModel>>> {
  OwnerPackageNotifier(this._service, this._ownerId, this._ref)
      : super(const AsyncLoading()) {
    load();
  }

  final PackageService _service;
  final String _ownerId;
  final Ref _ref;

  Future<void> load() async {
    state = const AsyncLoading();
    try {
      final data = await _service.getOwnerPackages(_ownerId);
      state = AsyncData(data);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  /// Invalidate customer-facing providers so their next access re-fetches fresh
  /// data after any mutation (create / update / delete / toggle).
  void _invalidateCustomerProviders() {
    _ref.invalidate(activePackagesProvider);
    _ref.invalidate(restaurantProvider);
  }

  Future<void> create(MealPackageModel pkg) async {
    final created = await _service.createPackage(pkg);
    state.whenData((list) => state = AsyncData([...list, created]));
    _invalidateCustomerProviders();
  }

  Future<void> update(MealPackageModel pkg) async {
    await _service.updatePackage(pkg);
    state.whenData((list) {
      final updated = list.map((p) => p.id == pkg.id ? pkg : p).toList();
      state = AsyncData(updated);
    });
    _invalidateCustomerProviders();
  }

  Future<void> delete(String packageId) async {
    await _service.deletePackage(packageId);
    state.whenData(
        (list) => state = AsyncData(list.where((p) => p.id != packageId).toList()));
    _invalidateCustomerProviders();
  }

  Future<void> toggle(String packageId, bool isActive) async {
    await _service.toggleActive(packageId, isActive);
    state.whenData((list) {
      final updated = list
          .map((p) => p.id == packageId ? p.copyWith(isActive: isActive) : p)
          .toList();
      state = AsyncData(updated);
    });
    _invalidateCustomerProviders();
  }
}

final ownerPackageProvider = StateNotifierProvider<OwnerPackageNotifier,
    AsyncValue<List<MealPackageModel>>>((ref) {
  final ownerId = ref.watch(authProvider).state.user?.id ?? '';
  return OwnerPackageNotifier(ref.read(packageServiceProvider), ownerId, ref);
});

// ── Owner analytics ────────────────────────────────────────────────────────────
final ownerAnalyticsProvider =
    FutureProvider.autoDispose<OwnerAnalytics>((ref) async {
  final ownerId = ref.watch(authProvider).state.user?.id ?? '';
  if (useMock) return MockData.ownerAnalytics(ownerId);

  final db = FirebaseFirestore.instance;
  // Get owner's restaurant IDs
  final rSnap = await db
      .collection('restaurants')
      .where('ownerId', isEqualTo: ownerId)
      .get();
  final restaurantIds = rSnap.docs.map((d) => d.id).toList();

  if (restaurantIds.isEmpty) {
    return const OwnerAnalytics(
      totalRevenue: 0,
      totalRedemptions: 0,
      activePackages: 0,
      totalPackages: 0,
      revenueByDay: [],
    );
  }

  // Get all purchases for those restaurants (batch in 30s if needed)
  final pSnap = await db
      .collection('purchases')
      .where('restaurantId', whereIn: restaurantIds.take(30).toList())
      .get();

  // Get package counts
  final pkgSnap = await db
      .collection('packages')
      .where('restaurantId', whereIn: restaurantIds.take(30).toList())
      .get();

  double totalRevenue = 0;
  int totalRedemptions = 0;
  final Map<String, double> revenueMap = {};

  for (final doc in pSnap.docs) {
    final data = doc.data();
    final amount = (data['amountPaid'] as num?)?.toDouble() ?? 0;
    totalRevenue += amount;
    if ((data['status'] as String?) == 'redeemed') totalRedemptions++;
    final purchasedAt = data['purchasedAt'] as String?;
    if (purchasedAt != null) {
      final day = purchasedAt.substring(0, 10);
      revenueMap[day] = (revenueMap[day] ?? 0) + amount;
    }
  }

  final activePackages =
      pkgSnap.docs.where((d) => d.data()['isActive'] == true).length;

  final revenueByDay = revenueMap.entries.map((e) {
    return RevenueDataPoint(
      date: DateTime.parse(e.key),
      revenue: e.value,
      redemptions: 0,
    );
  }).toList()
    ..sort((a, b) => a.date.compareTo(b.date));

  return OwnerAnalytics(
    totalRevenue: totalRevenue,
    totalRedemptions: totalRedemptions,
    activePackages: activePackages,
    totalPackages: pkgSnap.docs.length,
    revenueByDay: revenueByDay,
  );
});

// ── All transactions (payments) for owner's restaurants ───────────────────────
final recentTransactionsProvider =
    FutureProvider.autoDispose<List<PurchaseModel>>((ref) async {
  final ownerId = ref.watch(authProvider).state.user?.id ?? '';
  if (useMock) {
    final restaurantIds = MockData.restaurants
        .where((r) => r.ownerId == ownerId)
        .map((r) => r.id)
        .toSet();
    return MockData.purchases
        .where((p) => restaurantIds.contains(p.restaurantId))
        .toList()
      ..sort((a, b) => b.purchasedAt.compareTo(a.purchasedAt));
  }

  final db = FirebaseFirestore.instance;
  final rSnap = await db
      .collection('restaurants')
      .where('ownerId', isEqualTo: ownerId)
      .get();
  final restaurantIds = rSnap.docs.map((d) => d.id).toList();
  if (restaurantIds.isEmpty) return [];

  final pSnap = await db
      .collection('purchases')
      .where('restaurantId', whereIn: restaurantIds.take(30).toList())
      .get();

  final list = pSnap.docs
      .map((d) => PurchaseModel.fromJson({'id': d.id, ...d.data()}))
      .toList()
    ..sort((a, b) => b.purchasedAt.compareTo(a.purchasedAt));
  return list;
});

// ── Real-time stream of NEW purchases for owner (for push notifications) ────────
/// Returns a stream that emits the list of purchases for all the owner's
/// restaurants in real-time. The dashboard uses `ref.listen` on this to fire
/// a local notification whenever a new purchase arrives.
final ownerPurchaseStreamProvider =
    StreamProvider.autoDispose<List<PurchaseModel>>((ref) async* {
  if (useMock) {
    yield [];
    return;
  }

  final ownerId = ref.watch(authProvider).state.user?.id ?? '';
  if (ownerId.isEmpty) {
    yield [];
    return;
  }

  final db = FirebaseFirestore.instance;
  // First, fetch the owner's restaurant IDs
  final rSnap = await db
      .collection('restaurants')
      .where('ownerId', isEqualTo: ownerId)
      .get();
  final restaurantIds = rSnap.docs.map((d) => d.id).toList();
  if (restaurantIds.isEmpty) {
    yield [];
    return;
  }

  // Stream purchases for those restaurants
  yield* db
      .collection('purchases')
      .where('restaurantId', whereIn: restaurantIds.take(10).toList())
      .snapshots()
      .map((snap) => snap.docs
          .map((d) => PurchaseModel.fromJson({'id': d.id, ...d.data()}))
          .toList());
});

// ── Redeemed transactions for owner's restaurants ──────────────────────────────
final ownerRedeemedTransactionsProvider =
    FutureProvider.autoDispose<List<PurchaseModel>>((ref) async {
  final all = await ref.watch(recentTransactionsProvider.future);
  return all
      .where((p) => p.status == PurchaseStatus.redeemed)
      .toList()
    ..sort((a, b) => (b.lastRedeemedAt ?? b.purchasedAt)
        .compareTo(a.lastRedeemedAt ?? a.purchasedAt));
});
