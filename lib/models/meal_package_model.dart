enum PackageType { oneTime, weekly, biWeekly, monthly }

extension PackageTypeX on PackageType {
  String get label {
    switch (this) {
      case PackageType.oneTime:
        return 'One-time';
      case PackageType.weekly:
        return 'Weekly';
      case PackageType.biWeekly:
        return 'Bi-weekly';
      case PackageType.monthly:
        return 'Monthly';
    }
  }

  int? get subscriptionDays {
    switch (this) {
      case PackageType.oneTime:
        return null;
      case PackageType.weekly:
        return 7;
      case PackageType.biWeekly:
        return 14;
      case PackageType.monthly:
        return 30;
    }
  }

  bool get isSubscription => this != PackageType.oneTime;
}

class MealPackageModel {
  final String id;
  final String restaurantId;
  final String restaurantName;
  final String title;
  final String description;
  final double price;
  final int totalSlots;
  final int remainingSlots;
  final DateTime expiresAt;
  final List<String> includedItems;
  final String? imageUrl;
  final bool isActive;
  final int discountPercent;
  final PackageType packageType;

  /// For subscription packages: number of meals allowed per day.
  final int mealsPerDay;

  const MealPackageModel({
    required this.id,
    required this.restaurantId,
    required this.restaurantName,
    required this.title,
    required this.description,
    required this.price,
    required this.totalSlots,
    required this.remainingSlots,
    required this.expiresAt,
    this.includedItems = const [],
    this.imageUrl,
    required this.isActive,
    this.discountPercent = 0,
    this.packageType = PackageType.oneTime,
    this.mealsPerDay = 1,
  });

  bool get isAvailable =>
      isActive && remainingSlots > 0 && expiresAt.isAfter(DateTime.now());

  double totalPrice(int qty) {
    if (qty <= 1 || discountPercent == 0) return price * qty;
    return price * qty * (1 - discountPercent / 100);
  }

  double get unitDiscountedPrice =>
      discountPercent > 0 ? price * (1 - discountPercent / 100) : price;

  factory MealPackageModel.fromJson(Map<String, dynamic> json) =>
      MealPackageModel(
        id: json['id'] as String,
        restaurantId: json['restaurantId'] as String,
        restaurantName: json['restaurantName'] as String,
        title: json['title'] as String,
        description: json['description'] as String,
        price: (json['price'] as num).toDouble(),
        totalSlots: json['totalSlots'] as int,
        remainingSlots: json['remainingSlots'] as int,
        expiresAt: DateTime.parse(json['expiresAt'] as String),
        includedItems:
            (json['includedItems'] as List<dynamic>?)?.cast<String>() ?? [],
        imageUrl: json['imageUrl'] as String?,
        isActive: json['isActive'] as bool,
        discountPercent: json['discountPercent'] as int? ?? 0,
        packageType: PackageType.values.firstWhere(
          (t) => t.name == (json['packageType'] as String? ?? 'oneTime'),
          orElse: () => PackageType.oneTime,
        ),
        mealsPerDay: json['mealsPerDay'] as int? ?? 1,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'restaurantId': restaurantId,
        'restaurantName': restaurantName,
        'title': title,
        'description': description,
        'price': price,
        'totalSlots': totalSlots,
        'remainingSlots': remainingSlots,
        'expiresAt': expiresAt.toIso8601String(),
        'includedItems': includedItems,
        if (imageUrl != null) 'imageUrl': imageUrl,
        'isActive': isActive,
        'discountPercent': discountPercent,
        'packageType': packageType.name,
        'mealsPerDay': mealsPerDay,
      };

  MealPackageModel copyWith({
    String? id,
    String? restaurantId,
    String? restaurantName,
    String? title,
    String? description,
    double? price,
    int? totalSlots,
    int? remainingSlots,
    DateTime? expiresAt,
    List<String>? includedItems,
    String? imageUrl,
    bool? isActive,
    int? discountPercent,
    PackageType? packageType,
    int? mealsPerDay,
  }) =>
      MealPackageModel(
        id: id ?? this.id,
        restaurantId: restaurantId ?? this.restaurantId,
        restaurantName: restaurantName ?? this.restaurantName,
        title: title ?? this.title,
        description: description ?? this.description,
        price: price ?? this.price,
        totalSlots: totalSlots ?? this.totalSlots,
        remainingSlots: remainingSlots ?? this.remainingSlots,
        expiresAt: expiresAt ?? this.expiresAt,
        includedItems: includedItems ?? this.includedItems,
        imageUrl: imageUrl ?? this.imageUrl,
        isActive: isActive ?? this.isActive,
        discountPercent: discountPercent ?? this.discountPercent,
        packageType: packageType ?? this.packageType,
        mealsPerDay: mealsPerDay ?? this.mealsPerDay,
      );
}
