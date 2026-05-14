import '../models/restaurant_model.dart';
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

// ── Factory ───────────────────────────────────────────────────────────────────
RestaurantService buildRestaurantService() => FirebaseRestaurantService();
