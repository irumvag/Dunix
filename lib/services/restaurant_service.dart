import '../models/restaurant_model.dart';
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
RestaurantService buildRestaurantService([DioClient? dio]) => FirebaseRestaurantService();
