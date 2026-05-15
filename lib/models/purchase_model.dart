enum PurchaseStatus { pendingPayment, active, redeemed, expired }

class PurchaseModel {
  final String id;
  final String userId;
  final String packageId;
  final String restaurantId;
  final String packageTitle;
  final String restaurantName;
  final double amountPaid;

  /// One code per meal. Empty list until the user taps "Generate My Codes".
  final List<String> redemptionCodes;

  /// Subset of [redemptionCodes] that have already been scanned. A code
  /// moves here on each successful scan; the purchase status flips to
  /// [PurchaseStatus.redeemed] only when `usedCodes.length == quantity`.
  final List<String> usedCodes;

  final PurchaseStatus status;
  final DateTime purchasedAt;
  final DateTime expiresAt;

  /// Timestamp of the most recent individual redemption.
  final DateTime? lastRedeemedAt;

  final int quantity;

  /// For subscription packages: tracks how many meals were redeemed each day.
  /// Key format: 'yyyy-MM-dd', value: count of redemptions on that day.
  final Map<String, int> dailyRedemptions;

  /// For subscription packages: max redemptions allowed per day.
  final int mealsPerDay;

  /// For subscription packages: type stored as string (e.g. 'monthly').
  final String packageType;

  /// Set when an owner explicitly rejects a pending payment.
  /// Distinguishes "rejected by owner" from "naturally expired".
  final DateTime? paymentRejectedAt;

  /// Timestamp of the most recent code generation. Used to enforce a
  /// cool-down between successive generations on multi-meal packages so the
  /// customer can't pre-generate every code at once.
  final DateTime? lastCodeGeneratedAt;

  /// Minimum minutes between code generations on a multi-meal package.
  /// Single-meal purchases are unaffected (only one code ever exists).
  static const int codeCooldownMinutes = 5;

  const PurchaseModel({
    required this.id,
    required this.userId,
    required this.packageId,
    required this.restaurantId,
    required this.packageTitle,
    required this.restaurantName,
    required this.amountPaid,
    this.redemptionCodes = const [],
    this.usedCodes = const [],
    required this.status,
    required this.purchasedAt,
    required this.expiresAt,
    this.lastRedeemedAt,
    this.quantity = 1,
    this.dailyRedemptions = const {},
    this.mealsPerDay = 1,
    this.packageType = 'oneTime',
    this.paymentRejectedAt,
    this.lastCodeGeneratedAt,
  });

  // ── Computed helpers ─────────────────────────────────────────────────────────
  int get redeemedCount => usedCodes.length;
  int get remainingCount => quantity - usedCodes.length;
  bool get isFullyRedeemed => usedCodes.length >= quantity;
  bool get hasGeneratedCodes => redemptionCodes.isNotEmpty;

  bool get isSubscription => packageType != 'oneTime';

  /// True when the customer can generate the next code:
  /// 1. There are still meals left to redeem.
  /// 2. The previous generated code has been used (one active code at a time).
  /// 3. The cooldown window has elapsed since the last generation.
  bool get canGenerateNextCode {
    if (isFullyRedeemed) return false;
    final hasUnusedCode = redemptionCodes.length > usedCodes.length;
    if (hasUnusedCode) return false; // current code still active
    return cooldownSecondsRemaining == 0;
  }

  /// Seconds remaining before the next code can be generated. 0 means ready.
  int get cooldownSecondsRemaining {
    if (lastCodeGeneratedAt == null) return 0;
    final elapsed = DateTime.now().difference(lastCodeGeneratedAt!).inSeconds;
    final cooldown = codeCooldownMinutes * 60;
    final remaining = cooldown - elapsed;
    return remaining > 0 ? remaining : 0;
  }

  /// Reason the next code can't be generated yet, or null if it can.
  String? get codeGenerationBlockedReason {
    if (isFullyRedeemed) return 'All meals already redeemed.';
    final hasUnusedCode = redemptionCodes.length > usedCodes.length;
    if (hasUnusedCode) {
      return 'Use your active code first, then come back for the next one.';
    }
    final secs = cooldownSecondsRemaining;
    if (secs > 0) {
      final mins = (secs / 60).ceil();
      return 'Please wait $mins minute${mins == 1 ? '' : 's'} before generating the next code.';
    }
    return null;
  }

  /// The active code the customer should show at the counter (the most-recent
  /// generated code that is not yet used). Null if no active code.
  String? get activeCode {
    for (var i = redemptionCodes.length - 1; i >= 0; i--) {
      if (!isCodeUsed(redemptionCodes[i])) return redemptionCodes[i];
    }
    return null;
  }

  /// True when the owner explicitly rejected this payment (not a natural expiry).
  bool get wasPaymentRejected => paymentRejectedAt != null;

  String _todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  int get todayRedemptions => dailyRedemptions[_todayKey()] ?? 0;
  bool get canRedeemToday => todayRedemptions < mealsPerDay;

  /// Total redemptions across all days (for subscription).
  int get totalSubscriptionRedemptions =>
      dailyRedemptions.values.fold(0, (sum, v) => sum + v);

  /// Backward-compat getter used by legacy call sites.
  @Deprecated('Use redemptionCodes list instead.')
  String? get redemptionCode =>
      redemptionCodes.isNotEmpty ? redemptionCodes.first : null;

  /// Backward-compat getter — returns the latest redemption timestamp.
  @Deprecated('Use lastRedeemedAt instead.')
  DateTime? get redeemedAt => lastRedeemedAt;

  bool isCodeUsed(String code) =>
      usedCodes.any((c) => c.toUpperCase() == code.toUpperCase());

  bool isCodeValid(String code) {
    final upper = code.toUpperCase();
    return redemptionCodes.any((c) => c == upper) && !isCodeUsed(upper);
  }

  // ── Serialisation ─────────────────────────────────────────────────────────────
  factory PurchaseModel.fromJson(Map<String, dynamic> json) {
    // Legacy migration: if only redemptionCode is present wrap it in a list
    List<String> codes;
    if (json['redemptionCodes'] != null) {
      codes = List<String>.from(json['redemptionCodes'] as List);
    } else if (json['redemptionCode'] != null) {
      codes = [json['redemptionCode'] as String];
    } else {
      codes = [];
    }

    return PurchaseModel(
      id: json['id'] as String,
      userId: json['userId'] as String,
      packageId: json['packageId'] as String,
      restaurantId: json['restaurantId'] as String,
      packageTitle: json['packageTitle'] as String,
      restaurantName: json['restaurantName'] as String,
      amountPaid: (json['amountPaid'] as num).toDouble(),
      redemptionCodes: codes,
      usedCodes: json['usedCodes'] != null
          ? List<String>.from(json['usedCodes'] as List)
          : [],
      status: PurchaseStatus.values.firstWhere(
        (s) => s.name == (json['status'] as String? ?? 'active'),
        orElse: () => PurchaseStatus.active,
      ),
      purchasedAt: DateTime.parse(json['purchasedAt'] as String),
      expiresAt: DateTime.parse(json['expiresAt'] as String),
      lastRedeemedAt: json['lastRedeemedAt'] != null
          ? DateTime.parse(json['lastRedeemedAt'] as String)
          : (json['redeemedAt'] != null
              ? DateTime.parse(json['redeemedAt'] as String)
              : null),
      quantity: json['quantity'] as int? ?? 1,
      dailyRedemptions: (json['dailyRedemptions'] as Map<String, dynamic>?)
              ?.map((k, v) => MapEntry(k, (v as num).toInt())) ??
          {},
      mealsPerDay: json['mealsPerDay'] as int? ?? 1,
      packageType: json['packageType'] as String? ?? 'oneTime',
      paymentRejectedAt: json['paymentRejectedAt'] != null
          ? DateTime.parse(json['paymentRejectedAt'] as String)
          : null,
      lastCodeGeneratedAt: json['lastCodeGeneratedAt'] != null
          ? DateTime.parse(json['lastCodeGeneratedAt'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'packageId': packageId,
        'restaurantId': restaurantId,
        'packageTitle': packageTitle,
        'restaurantName': restaurantName,
        'amountPaid': amountPaid,
        'redemptionCodes': redemptionCodes,
        'usedCodes': usedCodes,
        'status': status.name,
        'purchasedAt': purchasedAt.toIso8601String(),
        'expiresAt': expiresAt.toIso8601String(),
        if (lastRedeemedAt != null)
          'lastRedeemedAt': lastRedeemedAt!.toIso8601String(),
        'quantity': quantity,
        if (dailyRedemptions.isNotEmpty) 'dailyRedemptions': dailyRedemptions,
        'mealsPerDay': mealsPerDay,
        'packageType': packageType,
        if (lastCodeGeneratedAt != null)
          'lastCodeGeneratedAt': lastCodeGeneratedAt!.toIso8601String(),
      };

  PurchaseModel copyWith({
    String? id,
    String? userId,
    String? packageId,
    String? restaurantId,
    String? packageTitle,
    String? restaurantName,
    double? amountPaid,
    List<String>? redemptionCodes,
    List<String>? usedCodes,
    PurchaseStatus? status,
    DateTime? purchasedAt,
    DateTime? expiresAt,
    DateTime? lastRedeemedAt,
    bool clearLastRedeemedAt = false,
    int? quantity,
    Map<String, int>? dailyRedemptions,
    int? mealsPerDay,
    String? packageType,
    DateTime? lastCodeGeneratedAt,
  }) =>
      PurchaseModel(
        id: id ?? this.id,
        userId: userId ?? this.userId,
        packageId: packageId ?? this.packageId,
        restaurantId: restaurantId ?? this.restaurantId,
        packageTitle: packageTitle ?? this.packageTitle,
        restaurantName: restaurantName ?? this.restaurantName,
        amountPaid: amountPaid ?? this.amountPaid,
        redemptionCodes: redemptionCodes ?? this.redemptionCodes,
        usedCodes: usedCodes ?? this.usedCodes,
        status: status ?? this.status,
        purchasedAt: purchasedAt ?? this.purchasedAt,
        expiresAt: expiresAt ?? this.expiresAt,
        lastRedeemedAt: clearLastRedeemedAt
            ? null
            : (lastRedeemedAt ?? this.lastRedeemedAt),
        quantity: quantity ?? this.quantity,
        dailyRedemptions: dailyRedemptions ?? this.dailyRedemptions,
        mealsPerDay: mealsPerDay ?? this.mealsPerDay,
        packageType: packageType ?? this.packageType,
        lastCodeGeneratedAt:
            lastCodeGeneratedAt ?? this.lastCodeGeneratedAt,
      );
}
