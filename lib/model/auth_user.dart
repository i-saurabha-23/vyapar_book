class AuthUser {
  const AuthUser({
    required this.uid,
    required this.vyaparId,
    required this.organizationName,
    required this.ownerName,
    required this.email,
    required this.phone,
    this.documentPrefix,
    this.gstState,
    this.gstStateCode,
    this.gstNumber,
    this.bankName,
    this.bankAccountNumber,
    this.bankAccountHolderName,
    this.bankIfscCode,
    this.bankBranch,
    this.companyLogoBase64,
    this.companyLogoFileName,
  });

  final String uid;
  final String vyaparId;
  final String organizationName;
  final String ownerName;
  final String email;
  final String phone;
  final String? documentPrefix;
  final String? gstState;
  final String? gstStateCode;
  final String? gstNumber;
  final String? bankName;
  final String? bankAccountNumber;
  final String? bankAccountHolderName;
  final String? bankIfscCode;
  final String? bankBranch;
  final String? companyLogoBase64;
  final String? companyLogoFileName;

  factory AuthUser.fromMap({
    required String uid,
    required Map<String, dynamic> map,
  }) {
    return AuthUser(
      uid: uid,
      vyaparId: (map['vyaparId'] ?? '') as String,
      organizationName: (map['organizationName'] ?? '') as String,
      ownerName: (map['ownerName'] ?? '') as String,
      email: (map['email'] ?? '') as String,
      phone: (map['phone'] ?? '') as String,
      documentPrefix: (map['documentPrefix'] as String?)?.trim(),
      gstState: (map['gstState'] as String?)?.trim(),
      gstStateCode: (map['gstStateCode'] as String?)?.trim(),
      gstNumber: (map['gstNumber'] as String?)?.trim(),
      bankName: (map['bankName'] as String?)?.trim(),
      bankAccountNumber: (map['bankAccountNumber'] as String?)?.trim(),
      bankAccountHolderName: (map['bankAccountHolderName'] as String?)?.trim(),
      bankIfscCode: (map['bankIfscCode'] as String?)?.trim(),
      bankBranch: (map['bankBranch'] as String?)?.trim(),
      companyLogoBase64: (map['companyLogoBase64'] as String?)?.trim(),
      companyLogoFileName: (map['companyLogoFileName'] as String?)?.trim(),
    );
  }

  AuthUser copyWith({
    String? uid,
    String? vyaparId,
    String? organizationName,
    String? ownerName,
    String? email,
    String? phone,
    String? documentPrefix,
    String? gstState,
    String? gstStateCode,
    String? gstNumber,
    String? bankName,
    String? bankAccountNumber,
    String? bankAccountHolderName,
    String? bankIfscCode,
    String? bankBranch,
    String? companyLogoBase64,
    String? companyLogoFileName,
  }) {
    return AuthUser(
      uid: uid ?? this.uid,
      vyaparId: vyaparId ?? this.vyaparId,
      organizationName: organizationName ?? this.organizationName,
      ownerName: ownerName ?? this.ownerName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      documentPrefix: documentPrefix ?? this.documentPrefix,
      gstState: gstState ?? this.gstState,
      gstStateCode: gstStateCode ?? this.gstStateCode,
      gstNumber: gstNumber ?? this.gstNumber,
      bankName: bankName ?? this.bankName,
      bankAccountNumber: bankAccountNumber ?? this.bankAccountNumber,
      bankAccountHolderName:
          bankAccountHolderName ?? this.bankAccountHolderName,
      bankIfscCode: bankIfscCode ?? this.bankIfscCode,
      bankBranch: bankBranch ?? this.bankBranch,
      companyLogoBase64: companyLogoBase64 ?? this.companyLogoBase64,
      companyLogoFileName: companyLogoFileName ?? this.companyLogoFileName,
    );
  }
}
