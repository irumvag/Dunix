import '../models/restaurant_model.dart';
import '../mock/mock_flag.dart';
import '../mock/mock_data.dart';
import '../core/network/dio_client.dart';
import '../core/constants/api_endpoints.dart';
import 'firebase_restaurant_service.dart';

abstract class RestaurantService {
  Future<List<RestaurantModel>> getAllRestaurants();
  Future<RestaurantModel> getRestaurantById(String id);
  Future<RestaurantModel?> getRestaurantByOwnerId(String ownerId);
  Future<void> updatePaymentDetails(
    String restaurantId, {
    String? mtnMomoNumber,
    String? airtelMoneyNumber,
    String? paymentAccountName,
  });
}

// ── Mock ──────────────────────────────────────────────────────────────────────
class MockRestaurantService implements RestaurantService {
  @override
  Future<List<RestaurantModel>> getAllRestaurants() async {
    await Future.delayed(const Duration(milliseconds: 700));
    return MockData.restaurants.where((r) => r.isActive).toList();
  }

  @override
  Future<RestaurantModel> getRestaurantById(String id) async {
    await Future.delayed(const Duration(milliseconds: 400));
    return MockData.restaurants.firstWhere((r) => r.id == id);
  }

  @override
  Future<RestaurantModel?> getRestaurantByOwnerId(String ownerId) async {
    await Future.delayed(const Duration(milliseconds: 300));
    try {
      return MockData.restaurants.firstWhere((r) => r.ownerId == ownerId);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> updatePaymentDetails(
    String restaurantId, {
    String? mtnMomoNumber,
    String? airtelMoneyNumber,
    String? paymentAccountName,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final idx = MockData.restaurants.indexWhere((r) => r.id == restaurantId);
    if (idx != -1) {
      // Reconstruct directly so null values truly clear the field.
      // copyWith(mtnMomoNumber: null) would keep the old value — not what we want.
      final existing = MockData.restaurants[idx];
      MockData.restaurants[idx] = RestaurantModel(
        id: existing.id,
        ownerId: existing.ownerId,
        name: existing.name,
        description: existing.description,
        imageUrl: existing.imageUrl,
        address: existing.address,
        cuisine: existing.cuisine,
        isActive: existing.isActive,
        packages: existing.packages,
        rating: existing.rating,
        mtnMomoNumber: mtnMomoNumber,
        airtelMoneyNumber: airtelMoneyNumber,
        paymentAccountName: paymentAccountName,
      );
    }
  }
}

// ── Real API ──────────────────────────────────────────────────────────────────
class ApiRestaurantService implements RestaurantService {
  final DioClient _dio;
  ApiRestaurantService(this._dio);

  @override
  Future<List<RestaurantModel>> getAllRestaurants() async {
    final res = await _dio.client.get(ApiEndpoints.restaurants);
    return (res.data['data'] as List)
        .map((j) => RestaurantModel.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<RestaurantModel> getRestaurantById(String id) async {
    final res = await _dio.client.get(ApiEndpoints.restaurantById(id));
    return RestaurantModel.fromJson(res.data['data'] as Map<String, dynamic>);
  }

  @override
  Future<RestaurantModel?> getRestaurantByOwnerId(String ownerId) async {
    final res = await _dio.client.get('/restaurants?ownerId=$ownerId');
    final list = res.data['data'] as List?;
    if (list == null || list.isEmpty) return null;
    return RestaurantModel.fromJson(list.first as Map<String, dynamic>);
  }

  @override
  Future<void> updatePaymentDetails(
    String restaurantId, {
    String? mtnMomoNumber,
    String? airtelMoneyNumber,
    String? paymentAccountName,
  }) async {
    // Send all three fields (null = clear on the server side)
    await _dio.client.patch(
      '/restaurants/$restaurantId/payment',
      data: {
        'mtnMomoNumber': mtnMomoNumber,
        'airtelMoneyNumber': airtelMoneyNumber,
        'paymentAccountName': paymentAccountName,
      },
    );
  }
}

// ── Factory ───────────────────────────────────────────────────────────────────
RestaurantService buildRestaurantService([DioClient? dio]) {
  if (useMock) return MockRestaurantService();
  if (useFirebase) return FirebaseRestaurantService();
  return ApiRestaurantService(dio!);
}
