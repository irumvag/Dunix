enum DisputeStatus { pending, resolvedForCustomer, ownerFlagged, declined }

class DisputeModel {
  final String id;
  final String purchaseId;
  final String customerId;
  final String customerName;
  final String customerEmail;
  final String ownerId;
  final String restaurantId;
  final String restaurantName;
  final String packageTitle;
  final double amountPaid;
  /// URL of payment proof screenshot uploaded by customer
  final String? proofImageUrl;
  /// Customer's written explanation
  final String? customerNote;
  final DisputeStatus status;
  /// Admin's resolution note
  final String? adminNote;
  final DateTime createdAt;
  final DateTime? resolvedAt;

  const DisputeModel({
    required this.id,
    required this.purchaseId,
    required this.customerId,
    required this.customerName,
    required this.customerEmail,
    required this.ownerId,
    required this.restaurantId,
    required this.restaurantName,
    required this.packageTitle,
    required this.amountPaid,
    this.proofImageUrl,
    this.customerNote,
    this.status = DisputeStatus.pending,
    this.adminNote,
    required this.createdAt,
    this.resolvedAt,
  });

  bool get isPending => status == DisputeStatus.pending;

  factory DisputeModel.fromJson(Map<String, dynamic> json) => DisputeModel(
        id: json['id'] as String,
        purchaseId: json['purchaseId'] as String,
        customerId: json['customerId'] as String,
        customerName: json['customerName'] as String? ?? 'Unknown',
        customerEmail: json['customerEmail'] as String? ?? '',
        ownerId: json['ownerId'] as String,
        restaurantId: json['restaurantId'] as String,
        restaurantName: json['restaurantName'] as String? ?? '',
        packageTitle: json['packageTitle'] as String? ?? '',
        amountPaid: (json['amountPaid'] as num).toDouble(),
        proofImageUrl: json['proofImageUrl'] as String?,
        customerNote: json['customerNote'] as String?,
        status: DisputeStatus.values.firstWhere(
          (s) => s.name == (json['status'] as String? ?? 'pending'),
          orElse: () => DisputeStatus.pending,
        ),
        adminNote: json['adminNote'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String),
        resolvedAt: json['resolvedAt'] != null
            ? DateTime.parse(json['resolvedAt'] as String)
            : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'purchaseId': purchaseId,
        'customerId': customerId,
        'customerName': customerName,
        'customerEmail': customerEmail,
        'ownerId': ownerId,
        'restaurantId': restaurantId,
        'restaurantName': restaurantName,
        'packageTitle': packageTitle,
        'amountPaid': amountPaid,
        if (proofImageUrl != null) 'proofImageUrl': proofImageUrl,
        if (customerNote != null) 'customerNote': customerNote,
        'status': status.name,
        if (adminNote != null) 'adminNote': adminNote,
        'createdAt': createdAt.toIso8601String(),
        if (resolvedAt != null) 'resolvedAt': resolvedAt!.toIso8601String(),
      };

  DisputeModel copyWith({
    DisputeStatus? status,
    String? adminNote,
    String? proofImageUrl,
    DateTime? resolvedAt,
  }) =>
      DisputeModel(
        id: id,
        purchaseId: purchaseId,
        customerId: customerId,
        customerName: customerName,
        customerEmail: customerEmail,
        ownerId: ownerId,
        restaurantId: restaurantId,
        restaurantName: restaurantName,
        packageTitle: packageTitle,
        amountPaid: amountPaid,
        proofImageUrl: proofImageUrl ?? this.proofImageUrl,
        customerNote: customerNote,
        status: status ?? this.status,
        adminNote: adminNote ?? this.adminNote,
        createdAt: createdAt,
        resolvedAt: resolvedAt ?? this.resolvedAt,
      );
}
