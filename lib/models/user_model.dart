enum UserRole { user, owner, admin }

enum OwnerStatus { pending, approved, rejected }

class UserModel {
  final String id;
  final String name;
  final String email;
  final String? phone;
  final UserRole role;
  final OwnerStatus? ownerStatus;
  final DateTime? createdAt;
  final bool suspended;
  /// Set by admin when the owner has been flagged for disputed payments.
  final bool flagged;

  // ── Owner KYC fields ───────────────────────────────────────────────────────
  final String? businessName;
  final String? businessRegistrationNumber;
  /// Local file path in mock mode; Firebase Storage URL in production.
  final String? businessDocumentUrl;
  final DateTime? businessDocumentUploadedAt;

  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    this.phone,
    required this.role,
    this.ownerStatus,
    this.createdAt,
    this.suspended = false,
    this.flagged = false,
    this.businessName,
    this.businessRegistrationNumber,
    this.businessDocumentUrl,
    this.businessDocumentUploadedAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) => UserModel(
        id: json['id'] as String,
        name: json['name'] as String,
        email: json['email'] as String,
        phone: json['phone'] as String?,
        role: UserRole.values.firstWhere((r) => r.name == json['role']),
        ownerStatus: json['ownerStatus'] != null
            ? OwnerStatus.values.firstWhere((s) => s.name == json['ownerStatus'])
            : null,
        createdAt: json['createdAt'] != null
            ? DateTime.parse(json['createdAt'] as String)
            : null,
        suspended: json['suspended'] as bool? ?? false,
        flagged: json['flagged'] as bool? ?? false,
        businessName: json['businessName'] as String?,
        businessRegistrationNumber:
            json['businessRegistrationNumber'] as String?,
        businessDocumentUrl: json['businessDocumentUrl'] as String?,
        businessDocumentUploadedAt: json['businessDocumentUploadedAt'] != null
            ? DateTime.parse(json['businessDocumentUploadedAt'] as String)
            : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        if (phone != null) 'phone': phone,
        'role': role.name,
        if (ownerStatus != null) 'ownerStatus': ownerStatus!.name,
        if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
        'suspended': suspended,
        'flagged': flagged,
        if (businessName != null) 'businessName': businessName,
        if (businessRegistrationNumber != null)
          'businessRegistrationNumber': businessRegistrationNumber,
        if (businessDocumentUrl != null)
          'businessDocumentUrl': businessDocumentUrl,
        if (businessDocumentUploadedAt != null)
          'businessDocumentUploadedAt':
              businessDocumentUploadedAt!.toIso8601String(),
      };

  UserModel copyWith({
    String? id,
    String? name,
    String? email,
    String? phone,
    UserRole? role,
    OwnerStatus? ownerStatus,
    DateTime? createdAt,
    bool? suspended,
    bool? flagged,
    String? businessName,
    String? businessRegistrationNumber,
    String? businessDocumentUrl,
    DateTime? businessDocumentUploadedAt,
  }) =>
      UserModel(
        id: id ?? this.id,
        name: name ?? this.name,
        email: email ?? this.email,
        phone: phone ?? this.phone,
        role: role ?? this.role,
        ownerStatus: ownerStatus ?? this.ownerStatus,
        createdAt: createdAt ?? this.createdAt,
        suspended: suspended ?? this.suspended,
        flagged: flagged ?? this.flagged,
        businessName: businessName ?? this.businessName,
        businessRegistrationNumber:
            businessRegistrationNumber ?? this.businessRegistrationNumber,
        businessDocumentUrl: businessDocumentUrl ?? this.businessDocumentUrl,
        businessDocumentUploadedAt:
            businessDocumentUploadedAt ?? this.businessDocumentUploadedAt,
      );

  @override
  String toString() => 'UserModel($name, ${role.name})';
}
