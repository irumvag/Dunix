class RevenueDataPoint {
  final DateTime date;
  final double revenue;
  final int redemptions;

  const RevenueDataPoint({
    required this.date,
    required this.revenue,
    required this.redemptions,
  });
}

class OwnerAnalytics {
  final double totalRevenue;
  final int totalRedemptions;
  final int activePackages;
  final int totalPackages;
  final List<RevenueDataPoint> revenueByDay;
  /// Individual meals redeemed (sum of usedCodes.length across all purchases)
  final int mealsRedeemed;
  /// Individual meals purchased but not yet redeemed
  final int mealsPending;

  const OwnerAnalytics({
    required this.totalRevenue,
    required this.totalRedemptions,
    required this.activePackages,
    required this.totalPackages,
    required this.revenueByDay,
    this.mealsRedeemed = 0,
    this.mealsPending = 0,
  });
}

class AdminAnalytics {
  final int totalUsers;
  final int totalRestaurants;
  final int totalPackagesSold;
  final double totalRevenue;
  final double redemptionRate;
  final int pendingOwnerRequests;
  final List<RevenueDataPoint> revenueByDay;

  const AdminAnalytics({
    required this.totalUsers,
    required this.totalRestaurants,
    required this.totalPackagesSold,
    required this.totalRevenue,
    required this.redemptionRate,
    required this.pendingOwnerRequests,
    required this.revenueByDay,
  });
}
