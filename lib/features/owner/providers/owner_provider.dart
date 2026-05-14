import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../models/meal_package_model.dart';
import '../../../models/analytics_model.dart';
import '../../../models/purchase_model.dart';
import '../../../services/package_service.dart';
import '../../auth/providers/auth_provider.dart';
import '../../user/providers/restaurant_provider.dart';

// ── Owner packages ─────────────────────────────────────────────────────────────
class OwnerPackageNotifier
    extends Notifier<AsyncValue<List<MealPackageModel>>> {
  @override
  AsyncValue<List<MealPackageModel>> build() {
    ref.watch(authProvider); // rebuild when auth changes
    Future(() => load());
    return const AsyncLoading();
  }

  PackageService get _service => ref.read(packageServiceProvider);

  Future<void> load() async {
    final ownerId = ref.read(authProvider).user?.id ?? '';
    if (ownerId.isEmpty) {
      state = const AsyncData([]);
      return;
    }
    state = const AsyncLoading();
    try {
      final data = await _service.getOwnerPackages(ownerId);
      state = AsyncData(data);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  void _invalidateCustomerProviders() {
    ref.invalidate(activePackagesProvider);
    ref.invalidate(restaurantProvider);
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

final ownerPackageProvider = NotifierProvider<OwnerPackageNotifier,
    AsyncValue<List<MealPackageModel>>>(OwnerPackageNotifier.new);

// ── Owner analytics ────────────────────────────────────────────────────────────
final ownerAnalyticsProvider =
    FutureProvider.autoDispose<OwnerAnalytics>((ref) async {
  final ownerId = ref.watch(authProvider).user?.id ?? '';
  if (ownerId.isEmpty) {
    return const OwnerAnalytics(
      totalRevenue: 0,
      totalRedemptions: 0,
      activePackages: 0,
      totalPackages: 0,
      revenueByDay: [],
    );
  }

  final db = FirebaseFirestore.instance;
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

  final pSnap = await db
      .collection('purchases')
      .where('restaurantId', whereIn: restaurantIds.take(30).toList())
      .get();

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
  final ownerId = ref.watch(authProvider).user?.id ?? '';
  if (ownerId.isEmpty) return [];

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
final ownerPurchaseStreamProvider =
    StreamProvider.autoDispose<List<PurchaseModel>>((ref) async* {
  final ownerId = ref.watch(authProvider).user?.id ?? '';
  if (ownerId.isEmpty) {
    yield [];
    return;
  }

  final db = FirebaseFirestore.instance;
  final rSnap = await db
      .collection('restaurants')
      .where('ownerId', isEqualTo: ownerId)
      .get();
  final restaurantIds = rSnap.docs.map((d) => d.id).toList();
  if (restaurantIds.isEmpty) {
    yield [];
    return;
  }

  yield* db
      .collection('purchases')
      .where('restaurantId', whereIn: restaurantIds.take(30).toList())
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
