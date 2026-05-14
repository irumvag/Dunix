import '../models/restaurant_model.dart';
import '../models/user_model.dart';
import 'firebase_restaurant_service.dart';

abstract class RestaurantService {
  Future<List<RestaurantModel>> getAllRestaurants();
  Future<List<RestaurantModel>> adminGetAllRestaurants();
  Future<RestaurantModel> getRestaurantById(String id);
  Future<RestaurantModel?> getRestaurantByOwnerId(String ownerId);
  Future<void> updatePaymentDetails(
    String restaurantId, {
    String? mtnMomoNumber,
    String? airtelMoneyNumber,
    String? paymentAccountName,
  });
  Future<RestaurantModel> createRestaurant(RestaurantModel restaurant);
  Future<void> updateRestaurant(RestaurantModel restaurant);
  Future<void> toggleRestaurantActive(String restaurantId, bool isActive);
  Future<List<UserModel>> getWorkers(String restaurantId);
  Future<UserModel?> getUserByEmail(String email);
  Future<void> assignWorker(String userId, String restaurantId);
  Future<void> removeWorker(String userId);
}

// ── Factory ───────────────────────────────────────────────────────────────────
RestaurantService buildRestaurantService() => FirebaseRestaurantService();
