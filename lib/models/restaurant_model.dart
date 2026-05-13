import 'meal_package_model.dart';

class RestaurantModel {
  final String id;
  final String ownerId;
  final String name;
  final String description;
  final String? imageUrl;
  final String address;
  final String cuisine;
  final bool isActive;
  final List<MealPackageModel> packages;
  /// Average customer rating 0.0–5.0; 0.0 means not yet rated.
  final double rating;

  // ── Payment details ──────────────────────────────────────────────────────────
  /// MTN Mobile Money number (e.g. +250788123456)
  final String? mtnMomoNumber;
  /// Airtel Money number (e.g. +250730123456)
  final String? airtelMoneyNumber;
  /// Account holder name shown to customers
  final String? paymentAccountName;

  const RestaurantModel({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.description,
    this.imageUrl,
    required this.address,
    required this.cuisine,
    required this.isActive,
    this.packages = const [],
    this.rating = 0.0,
    this.mtnMomoNumber,
    this.airtelMoneyNumber,
    this.paymentAccountName,
  });

  factory RestaurantModel.fromJson(Map<String, dynamic> json) =>
      RestaurantModel(
        id: json['id'] as String,
        ownerId: json['ownerId'] as String,
        name: json['name'] as String,
        description: json['description'] as String,
        imageUrl: json['imageUrl'] as String?,
        address: json['address'] as String,
        cuisine: json['cuisine'] as String? ?? 'Various',
        isActive: json['isActive'] as bool,
        packages: (json['packages'] as List<dynamic>?)
                ?.map((p) =>
                    MealPackageModel.fromJson(p as Map<String, dynamic>))
                .toList() ??
            [],
        rating: (json['rating'] as num?)?.toDouble() ?? 0.0,
        mtnMomoNumber: json['mtnMomoNumber'] as String?,
        airtelMoneyNumber: json['airtelMoneyNumber'] as String?,
        paymentAccountName: json['paymentAccountName'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'ownerId': ownerId,
        'name': name,
        'description': description,
        if (imageUrl != null) 'imageUrl': imageUrl,
        'address': address,
        'cuisine': cuisine,
        'isActive': isActive,
        'packages': packages.map((p) => p.toJson()).toList(),
        'rating': rating,
        if (mtnMomoNumber != null) 'mtnMomoNumber': mtnMomoNumber,
        if (airtelMoneyNumber != null) 'airtelMoneyNumber': airtelMoneyNumber,
        if (paymentAccountName != null) 'paymentAccountName': paymentAccountName,
      };

  RestaurantModel copyWith({
    String? id,
    String? ownerId,
    String? name,
    String? description,
    String? imageUrl,
    String? address,
    String? cuisine,
    bool? isActive,
    List<MealPackageModel>? packages,
    double? rating,
    // Payment fields — pass the new value OR set the matching clearX flag to
    // explicitly set the field to null (standard copyWith can't clear nullable
    // fields because null means "keep existing value").
    String? mtnMomoNumber,
    bool clearMtnMomoNumber = false,
    String? airtelMoneyNumber,
    bool clearAirtelMoneyNumber = false,
    String? paymentAccountName,
    bool clearPaymentAccountName = false,
  }) =>
      RestaurantModel(
        id: id ?? this.id,
        ownerId: ownerId ?? this.ownerId,
        name: name ?? this.name,
        description: description ?? this.description,
        imageUrl: imageUrl ?? this.imageUrl,
        address: address ?? this.address,
        cuisine: cuisine ?? this.cuisine,
        isActive: isActive ?? this.isActive,
        packages: packages ?? this.packages,
        rating: rating ?? this.rating,
        mtnMomoNumber:
            clearMtnMomoNumber ? null : (mtnMomoNumber ?? this.mtnMomoNumber),
        airtelMoneyNumber: clearAirtelMoneyNumber
            ? null
            : (airtelMoneyNumber ?? this.airtelMoneyNumber),
        paymentAccountName: clearPaymentAccountName
            ? null
            : (paymentAccountName ?? this.paymentAccountName),
      );
}
