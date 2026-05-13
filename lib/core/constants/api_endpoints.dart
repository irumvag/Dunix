class ApiEndpoints {
  static const baseUrl = 'http://10.0.2.2:3000/api/v1'; // Android emulator → localhost

  // Auth
  static const login = '/auth/login';
  static const register = '/auth/register';
  static const refresh = '/auth/refresh';
  static const fcmToken = '/auth/fcm-token';

  // User — restaurants & packages
  static const restaurants = '/restaurants';
  static String restaurantById(String id) => '/restaurants/$id';
  static const packages = '/packages';
  static String packageById(String id) => '/packages/$id';

  // User — purchases
  static const purchases = '/purchases';
  static String purchaseById(String id) => '/purchases/$id';

  // Owner
  static const ownerPackages = '/owner/packages';
  static String ownerPackageById(String id) => '/owner/packages/$id';
  static const ownerAnalytics = '/owner/analytics';
  static String redeemCode(String code) => '/owner/redeem/$code';

  // Admin
  static const adminUsers = '/admin/users';
  static String adminUserById(String id) => '/admin/users/$id';
  static const adminAnalytics = '/admin/analytics';
  static String approveOwner(String id) => '/admin/users/$id/approve';
  static String rejectOwner(String id) => '/admin/users/$id/reject';
}
