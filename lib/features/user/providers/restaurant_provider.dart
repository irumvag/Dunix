import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../models/restaurant_model.dart';
import '../../../models/meal_package_model.dart';
import '../../../models/user_model.dart';
import '../../../services/restaurant_service.dart';
import '../../../services/package_service.dart';
import '../../auth/providers/auth_provider.dart';

// ── Providers ──────────────────────────────────────────────────────────────────
final restaurantServiceProvider = Provider<RestaurantService>(
  (ref) => buildRestaurantService(),
);

final packageServiceProvider = Provider<PackageService>(
  (ref) => buildPackageService(),
);

// ── Restaurant list ────────────────────────────────────────────────────────────
class RestaurantNotifier
    extends Notifier<AsyncValue<List<RestaurantModel>>> {
  @override
  AsyncValue<List<RestaurantModel>> build() {
    Future(() => load());
    return const AsyncLoading();
  }

  RestaurantService get _service => ref.read(restaurantServiceProvider);

  Future<void> load() async {
    state = const AsyncLoading();
    try {
      final data = await _service.getAllRestaurants();
      state = AsyncData(data);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }
}

final restaurantProvider =
    NotifierProvider<RestaurantNotifier, AsyncValue<List<RestaurantModel>>>(
  RestaurantNotifier.new,
);

// ── Active packages list ────────────────────────────────────────────────────────
class PackageNotifier
    extends Notifier<AsyncValue<List<MealPackageModel>>> {
  @override
  AsyncValue<List<MealPackageModel>> build() {
    Future(() => load());
    return const AsyncLoading();
  }

  PackageService get _service => ref.read(packageServiceProvider);

  Future<void> load() async {
    state = const AsyncLoading();
    try {
      final data = await _service.getActivePackages();
      state = AsyncData(data);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }
}

final activePackagesProvider =
    NotifierProvider<PackageNotifier, AsyncValue<List<MealPackageModel>>>(
  PackageNotifier.new,
);

// ── Owner's own restaurant (shared between profile screen and dashboard) ────────
/// A single source of truth for the logged-in owner's restaurant.
/// Both ProfileScreen and OwnerDashboardScreen watch this provider so that
/// saving payment details in the profile immediately updates the dashboard.
class OwnerRestaurantNotifier
    extends Notifier<AsyncValue<RestaurantModel?>> {
  @override
  AsyncValue<RestaurantModel?> build() {
    ref.watch(authProvider); // rebuild when auth changes
    Future(() => load());
    return const AsyncLoading();
  }

  RestaurantService get _service => ref.read(restaurantServiceProvider);

  Future<void> load() async {
    final ownerId = ref.read(authProvider).user?.id ?? '';
    if (ownerId.isEmpty) {
      state = const AsyncData(null);
      return;
    }
    state = const AsyncLoading();
    try {
      final data = await _service.getRestaurantByOwnerId(ownerId);
      state = AsyncData(data);
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  /// Optimistically update the in-memory state after a local save so the UI
  /// reflects the change immediately without waiting for a network round-trip.
  void updateLocal(RestaurantModel updated) {
    state = AsyncData(updated);
  }

  Future<void> create(RestaurantModel r) async {
    state = const AsyncLoading();
    try {
      final created = await _service.createRestaurant(r);
      state = AsyncData(created);
    } catch (e, s) {
      state = AsyncError(e, s);
    }
  }

  Future<void> updateInfo(RestaurantModel r) async {
    try {
      await _service.updateRestaurant(r);
      state = AsyncData(r);
    } catch (e, s) {
      state = AsyncError(e, s);
      rethrow; // Let the caller (form) see the real error and react.
    }
  }
}

final ownerRestaurantProvider =
    NotifierProvider<OwnerRestaurantNotifier, AsyncValue<RestaurantModel?>>(
  OwnerRestaurantNotifier.new,
);

// ── Worker management providers ────────────────────────────────────────────────
final workerListProvider = FutureProvider.autoDispose<List<UserModel>>((ref) async {
  final restaurant = ref.watch(ownerRestaurantProvider).value;
  if (restaurant == null) return [];
  final service = ref.read(restaurantServiceProvider);
  return service.getWorkers(restaurant.id);
});

// ── Admin: all restaurants regardless of active status ──────────────────────────
final adminAllRestaurantsProvider = FutureProvider.autoDispose<List<RestaurantModel>>((ref) async {
  final service = ref.read(restaurantServiceProvider);
  return service.adminGetAllRestaurants();
});

// ── Payment info for a specific restaurant (used in pending-payment tiles) ──────
final restaurantPaymentInfoProvider =
    FutureProvider.autoDispose.family<RestaurantModel?, String>((ref, restaurantId) async {
  final service = ref.read(restaurantServiceProvider);
  try {
    return await service.getRestaurantById(restaurantId);
  } catch (_) {
    return null;
  }
});

// ── Worker's restaurant (for workers, load by restaurantId from user doc) ──────
final workerRestaurantProvider = FutureProvider.autoDispose<RestaurantModel?>((ref) async {
  final user = ref.watch(authProvider).user;
  if (user?.role != UserRole.worker || user?.restaurantId == null) return null;
  final service = ref.read(restaurantServiceProvider);
  try {
    return await service.getRestaurantById(user!.restaurantId!);
  } catch (_) {
    return null;
  }
});
