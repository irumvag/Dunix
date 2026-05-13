import 'dart:math';
import '../models/user_model.dart';
import '../models/restaurant_model.dart';
import '../models/meal_package_model.dart';
import '../models/purchase_model.dart';
import '../models/analytics_model.dart';

class MockData {
  // ──────────────────────────────────────────────
  //  USERS  (login by email, any password)
  // ──────────────────────────────────────────────
  static final List<UserModel> users = [
    const UserModel(
      id: 'u1',
      name: 'Alice Uwimana',
      email: 'user@test.com',
      phone: '+250 788 001 001',
      role: UserRole.user,
      suspended: false,
    ),
    UserModel(
      id: 'u2',
      name: 'Bob Nkurunziza',
      email: 'owner@test.com',
      phone: '+250 788 002 002',
      role: UserRole.owner,
      ownerStatus: OwnerStatus.approved,
      createdAt: DateTime(2024, 6, 1),
      suspended: false,
    ),
    const UserModel(
      id: 'u3',
      name: 'Carol Mukagatare',
      email: 'admin@test.com',
      phone: '+250 788 003 003',
      role: UserRole.admin,
      suspended: false,
    ),
    UserModel(
      id: 'u4',
      name: 'Dave Habimana',
      email: 'pending@test.com',
      phone: '+250 788 004 004',
      role: UserRole.owner,
      ownerStatus: OwnerStatus.pending,
      createdAt: DateTime(2025, 1, 10),
      suspended: false,
    ),
    UserModel(
      id: 'u5',
      name: 'Eva Ingabire',
      email: 'eva@test.com',
      phone: '+250 788 005 005',
      role: UserRole.user,
      createdAt: DateTime(2025, 3, 15),
      suspended: false,
    ),
  ];

  static UserModel? findByEmail(String email) {
    try {
      return users.firstWhere(
          (u) => u.email.toLowerCase() == email.toLowerCase());
    } catch (_) {
      return null;
    }
  }

  // ──────────────────────────────────────────────
  //  RESTAURANTS
  // ──────────────────────────────────────────────
  static final List<RestaurantModel> restaurants = [
    RestaurantModel(
      id: 'r1',
      ownerId: 'u2',
      name: 'The Crimson Kitchen',
      description:
          'Authentic Rwandan cuisine with a modern twist. Family-friendly dining in the heart of Kigali.',
      imageUrl:
          'https://images.unsplash.com/photo-1517248135467-4c7edcad34c4?w=800',
      address: 'KG 7 Ave, Kiyovu, Kigali',
      cuisine: 'Rwandan',
      isActive: true,
      rating: 4.7,
      packages: _packages
          .where((p) => p.restaurantId == 'r1')
          .toList(),
    ),
    RestaurantModel(
      id: 'r2',
      ownerId: 'u2',
      name: 'Golden Spice Bistro',
      description:
          'Fusion of East African and Mediterranean flavours. Perfect for business lunches.',
      imageUrl:
          'https://images.unsplash.com/photo-1555396273-367ea4eb4db5?w=800',
      address: 'KN 3 Rd, Nyarutarama, Kigali',
      cuisine: 'Fusion',
      isActive: true,
      rating: 4.2,
      packages: _packages
          .where((p) => p.restaurantId == 'r2')
          .toList(),
    ),
    RestaurantModel(
      id: 'r3',
      ownerId: 'u4',
      name: 'Savannah Grill',
      description:
          'Wood-fired grills and fresh local produce. Best nyama choma in town.',
      imageUrl:
          'https://images.unsplash.com/photo-1414235077428-338989a2e8c0?w=800',
      address: 'KK 15 St, Remera, Kigali',
      cuisine: 'Grill',
      isActive: true,
      rating: 4.5,
      packages: _packages
          .where((p) => p.restaurantId == 'r3')
          .toList(),
    ),
  ];

  // ──────────────────────────────────────────────
  //  MEAL PACKAGES
  // ──────────────────────────────────────────────
  static final List<MealPackageModel> _packages = [
    MealPackageModel(
      id: 'pkg1',
      restaurantId: 'r1',
      restaurantName: 'The Crimson Kitchen',
      title: 'Family Feast Box',
      description:
          'Serves 4. Includes isombe, mizuzu, brochettes, and 4 drinks. Perfect for a family dinner.',
      price: 18500,
      totalSlots: 20,
      remainingSlots: 14,
      expiresAt: DateTime.now().add(const Duration(days: 7)),
      includedItems: ['Isombe (2 plates)', 'Mizuzu', 'Brochettes x8', '4 Sodas'],
      imageUrl:
          'https://images.unsplash.com/photo-1504674900247-0877df9cc836?w=800',
      isActive: true,
    ),
    MealPackageModel(
      id: 'pkg2',
      restaurantId: 'r1',
      restaurantName: 'The Crimson Kitchen',
      title: 'Lunch Express',
      description:
          'Quick weekday lunch. Rice, beans, salad, and a drink. Ready in 10 minutes.',
      price: 4500,
      totalSlots: 50,
      remainingSlots: 31,
      expiresAt: DateTime.now().add(const Duration(days: 3)),
      includedItems: ['Rice', 'Beans', 'Salad', '1 Drink'],
      imageUrl:
          'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?w=800',
      isActive: true,
      discountPercent: 10,
    ),
    MealPackageModel(
      id: 'pkg3',
      restaurantId: 'r2',
      restaurantName: 'Golden Spice Bistro',
      title: 'Business Lunch',
      description:
          'Three-course set menu for professionals. Soup, main, dessert and coffee.',
      price: 9800,
      totalSlots: 30,
      remainingSlots: 8,
      expiresAt: DateTime.now().add(const Duration(days: 5)),
      includedItems: ['Soup of the Day', 'Grilled Chicken Main', 'Dessert', 'Coffee'],
      imageUrl:
          'https://images.unsplash.com/photo-1544025162-d76694265947?w=800',
      isActive: true,
      discountPercent: 15,
    ),
    MealPackageModel(
      id: 'pkg4',
      restaurantId: 'r2',
      restaurantName: 'Golden Spice Bistro',
      title: 'Weekend Brunch',
      description:
          'Lazy weekend brunch for two. Eggs, pastries, fresh juice, and barista coffee.',
      price: 12000,
      totalSlots: 15,
      remainingSlots: 2,
      expiresAt: DateTime.now().add(const Duration(days: 2)),
      includedItems: ['Eggs Benedict x2', 'Croissants', '2 Fresh Juices', '2 Coffees'],
      imageUrl:
          'https://images.unsplash.com/photo-1533089860892-a7c6f0a88666?w=800',
      isActive: true,
    ),
    MealPackageModel(
      id: 'pkg5',
      restaurantId: 'r3',
      restaurantName: 'Savannah Grill',
      title: 'BBQ Party Pack',
      description:
          'The ultimate grill pack for groups of 6. Assorted meats, sides, and cold drinks.',
      price: 35000,
      totalSlots: 10,
      remainingSlots: 6,
      expiresAt: DateTime.now().add(const Duration(days: 10)),
      includedItems: ['Nyama Choma 2kg', 'Chicken x4', 'Chips Large', 'Coleslaw', '6 Drinks'],
      imageUrl:
          'https://images.unsplash.com/photo-1529193591184-b1d58069ecdd?w=800',
      isActive: true,
      discountPercent: 20,
    ),
    MealPackageModel(
      id: 'pkg6',
      restaurantId: 'r3',
      restaurantName: 'Savannah Grill',
      title: 'Solo Grill Plate',
      description:
          'Individual grilled meat plate with chips and a salad. Great value.',
      price: 7500,
      totalSlots: 40,
      remainingSlots: 0,
      expiresAt: DateTime.now().add(const Duration(days: 1)),
      includedItems: ['Grilled Beef 300g', 'Chips', 'Garden Salad'],
      imageUrl:
          'https://images.unsplash.com/photo-1558618666-fcd25c85cd64?w=800',
      isActive: false,
    ),
  ];

  static List<MealPackageModel> get packages => List.unmodifiable(_packages);

  static List<MealPackageModel> get activePackages =>
      _packages.where((p) => p.isAvailable).toList();

  // ──────────────────────────────────────────────
  //  PURCHASES  (mutable — updated by app logic)
  // ──────────────────────────────────────────────
  static final List<PurchaseModel> _purchases = [
    // pur1: qty 1, no codes yet — shows "Generate My Codes" button
    PurchaseModel(
      id: 'pur1',
      userId: 'u1',
      packageId: 'pkg2',
      restaurantId: 'r1',
      packageTitle: 'Lunch Express',
      restaurantName: 'The Crimson Kitchen',
      amountPaid: 4500,
      quantity: 1,
      status: PurchaseStatus.active,
      purchasedAt: DateTime.now().subtract(const Duration(days: 1)),
      expiresAt: DateTime.now().add(const Duration(days: 2)),
    ),
    // pur4: qty 3 with codes pre-generated; 1 already used → still active
    // Owner can scan DEMO02 or DEMO03 to redeem a meal
    PurchaseModel(
      id: 'pur4',
      userId: 'u1',
      packageId: 'pkg3',
      restaurantId: 'r2',
      packageTitle: 'Business Lunch',
      restaurantName: 'Golden Spice Bistro',
      amountPaid: 9800 * 3,
      quantity: 3,
      redemptionCodes: ['DEMO01', 'DEMO02', 'DEMO03'],
      usedCodes: ['DEMO01'],
      status: PurchaseStatus.active,
      purchasedAt: DateTime.now().subtract(const Duration(hours: 3)),
      expiresAt: DateTime.now().add(const Duration(days: 4)),
      lastRedeemedAt: DateTime.now().subtract(const Duration(hours: 2)),
    ),
    // pur2: qty 2, both codes used → fully redeemed
    PurchaseModel(
      id: 'pur2',
      userId: 'u1',
      packageId: 'pkg1',
      restaurantId: 'r1',
      packageTitle: 'Family Feast Box',
      restaurantName: 'The Crimson Kitchen',
      amountPaid: 18500 * 2,
      quantity: 2,
      redemptionCodes: ['FF3TR8', 'FF3TR9'],
      usedCodes: ['FF3TR8', 'FF3TR9'],
      status: PurchaseStatus.redeemed,
      purchasedAt: DateTime.now().subtract(const Duration(days: 5)),
      expiresAt: DateTime.now().add(const Duration(days: 2)),
      lastRedeemedAt: DateTime.now().subtract(const Duration(days: 3)),
    ),
    // pur3: qty 1, expired
    PurchaseModel(
      id: 'pur3',
      userId: 'u1',
      packageId: 'pkg6',
      restaurantId: 'r3',
      packageTitle: 'Solo Grill Plate',
      restaurantName: 'Savannah Grill',
      amountPaid: 7500,
      quantity: 1,
      redemptionCodes: ['SG7YZ1'],
      status: PurchaseStatus.expired,
      purchasedAt: DateTime.now().subtract(const Duration(days: 10)),
      expiresAt: DateTime.now().subtract(const Duration(days: 2)),
    ),
  ];

  static List<PurchaseModel> get purchases => List.unmodifiable(_purchases);

  static List<PurchaseModel> purchasesForUser(String userId) =>
      _purchases.where((p) => p.userId == userId).toList();

  static List<PurchaseModel> purchasesForOwner(String restaurantId) =>
      _purchases.where((p) => p.restaurantId == restaurantId).toList();

  // ──────────────────────────────────────────────
  //  MUTATION HELPERS
  // ──────────────────────────────────────────────
  static void addPurchase(PurchaseModel p) => _purchases.add(p);

  /// Generates one unique code per meal (quantity) and stores them.
  /// Returns the list of new codes.
  static List<String> setRedemptionCodes(String purchaseId) {
    final idx = _purchases.indexWhere((p) => p.id == purchaseId);
    if (idx == -1) throw Exception('Purchase not found: $purchaseId');
    final p = _purchases[idx];
    final codes = List.generate(p.quantity, (_) => generateCode());
    _purchases[idx] = p.copyWith(redemptionCodes: codes);
    return codes;
  }

  /// Legacy alias — generates a single code; used by old call sites.
  @Deprecated('Use setRedemptionCodes instead.')
  static String setRedemptionCode(String purchaseId) =>
      setRedemptionCodes(purchaseId).first;

  /// Marks one individual [code] as used. Flips status to redeemed when all
  /// codes are consumed.
  static DateTime addUsedCode(String purchaseId, String code) {
    final idx = _purchases.indexWhere((p) => p.id == purchaseId);
    if (idx == -1) throw Exception('Purchase not found: $purchaseId');
    final p = _purchases[idx];
    final now = DateTime.now();
    final newUsed = [...p.usedCodes, code.toUpperCase()];
    final fullyRedeemed = newUsed.length >= p.quantity;
    _purchases[idx] = p.copyWith(
      usedCodes: newUsed,
      lastRedeemedAt: now,
      status: fullyRedeemed ? PurchaseStatus.redeemed : p.status,
    );
    return now;
  }

  /// Legacy helper — kept for backward compat; marks all codes used.
  @Deprecated('Use addUsedCode instead.')
  static void markRedeemed(String purchaseId) {
    final idx = _purchases.indexWhere((p) => p.id == purchaseId);
    if (idx != -1) {
      final p = _purchases[idx];
      _purchases[idx] = p.copyWith(
        usedCodes: List.from(p.redemptionCodes),
        lastRedeemedAt: DateTime.now(),
        status: PurchaseStatus.redeemed,
      );
    }
  }

  static void decrementSlots(String packageId) {
    final idx = _packages.indexWhere((p) => p.id == packageId);
    if (idx != -1 && _packages[idx].remainingSlots > 0) {
      _packages[idx] = _packages[idx].copyWith(
        remainingSlots: _packages[idx].remainingSlots - 1,
      );
    }
  }

  static void addPackage(MealPackageModel pkg) => _packages.add(pkg);

  static void updatePackage(MealPackageModel updated) {
    final idx = _packages.indexWhere((p) => p.id == updated.id);
    if (idx != -1) _packages[idx] = updated;
  }

  static void deletePackage(String packageId) =>
      _packages.removeWhere((p) => p.id == packageId);

  static void approveUser(String userId) {
    final idx = users.indexWhere((u) => u.id == userId);
    if (idx != -1) {
      users[idx] = users[idx].copyWith(ownerStatus: OwnerStatus.approved);
    }
  }

  static void rejectUser(String userId) {
    final idx = users.indexWhere((u) => u.id == userId);
    if (idx != -1) {
      users[idx] = users[idx].copyWith(ownerStatus: OwnerStatus.rejected);
    }
  }

  static void deleteUser(String userId) =>
      users.removeWhere((u) => u.id == userId);

  static void updateUserRole(String userId, UserRole role) {
    final idx = users.indexWhere((u) => u.id == userId);
    if (idx != -1) {
      users[idx] = users[idx].copyWith(role: role);
    }
  }

  static void suspendUser(String userId) {
    final idx = users.indexWhere((u) => u.id == userId);
    if (idx != -1) {
      users[idx] = users[idx].copyWith(suspended: true);
    }
  }

  static void unsuspendUser(String userId) {
    final idx = users.indexWhere((u) => u.id == userId);
    if (idx != -1) {
      users[idx] = users[idx].copyWith(suspended: false);
    }
  }

  static void addUser(UserModel user) => users.add(user);

  // ──────────────────────────────────────────────
  //  CODE GENERATION
  // ──────────────────────────────────────────────
  static String generateCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rng = Random.secure();
    return List.generate(6, (_) => chars[rng.nextInt(chars.length)]).join();
  }

  static String generateId() =>
      DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase();

  // ──────────────────────────────────────────────
  //  ANALYTICS
  // ──────────────────────────────────────────────
  static OwnerAnalytics ownerAnalytics(String ownerId) {
    final restaurantIds = restaurants
        .where((r) => r.ownerId == ownerId)
        .map((r) => r.id)
        .toSet();
    final ownerPurchases =
        _purchases.where((p) => restaurantIds.contains(p.restaurantId)).toList();
    final revenue =
        ownerPurchases.fold<double>(0, (sum, p) => sum + p.amountPaid);
    final redeemed =
        ownerPurchases.where((p) => p.status == PurchaseStatus.redeemed).length;
    final activePkgs =
        _packages.where((p) => restaurantIds.contains(p.restaurantId) && p.isAvailable).length;

    return OwnerAnalytics(
      totalRevenue: revenue,
      totalRedemptions: redeemed,
      activePackages: activePkgs,
      totalPackages:
          _packages.where((p) => restaurantIds.contains(p.restaurantId)).length,
      revenueByDay: _last7DaysRevenue(ownerPurchases),
    );
  }

  static AdminAnalytics adminAnalytics() {
    final revenue = _purchases.fold<double>(0, (s, p) => s + p.amountPaid);
    final redeemed =
        _purchases.where((p) => p.status == PurchaseStatus.redeemed).length;
    final rate =
        _purchases.isEmpty ? 0.0 : redeemed / _purchases.length * 100;
    final pending =
        users.where((u) => u.ownerStatus == OwnerStatus.pending).length;

    return AdminAnalytics(
      totalUsers: users.length,
      totalRestaurants: restaurants.length,
      totalPackagesSold: _purchases.length,
      totalRevenue: revenue,
      redemptionRate: rate,
      pendingOwnerRequests: pending,
      revenueByDay: _last7DaysRevenue(_purchases),
    );
  }

  static List<RevenueDataPoint> _last7DaysRevenue(List<PurchaseModel> src) {
    final now = DateTime.now();
    return List.generate(7, (i) {
      final day = DateTime(now.year, now.month, now.day - (6 - i));
      final dayPurchases = src.where((p) =>
          p.purchasedAt.year == day.year &&
          p.purchasedAt.month == day.month &&
          p.purchasedAt.day == day.day);
      return RevenueDataPoint(
        date: day,
        revenue: dayPurchases.fold(0, (s, p) => s + p.amountPaid),
        redemptions: dayPurchases
            .where((p) => p.status == PurchaseStatus.redeemed)
            .length,
      );
    });
  }
}
