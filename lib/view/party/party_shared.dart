import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:vyapar_book/config/app_routes.dart';
import 'package:vyapar_book/config/app_sizes.dart';
import 'package:vyapar_book/config/themes.dart';

enum PartyType { customer, vendor }

extension PartyTypeX on PartyType {
  String get singularLabel =>
      this == PartyType.customer ? 'Customer' : 'Vendor';
  String get pluralLabel =>
      this == PartyType.customer ? 'Customers' : 'Vendors';
  String get collectionName =>
      this == PartyType.customer ? 'customers' : 'vendors';
  String get listPath => this == PartyType.customer
      ? AppRoutePaths.customers
      : AppRoutePaths.vendors;
  String get createPath => this == PartyType.customer
      ? AppRoutePaths.customerCreate
      : AppRoutePaths.vendorCreate;

  String viewPath(String partyId) {
    if (this == PartyType.customer) {
      return AppRoutePaths.customerViewPath(partyId);
    }
    return AppRoutePaths.vendorViewPath(partyId);
  }

  String editPath(String partyId) {
    if (this == PartyType.customer) {
      return AppRoutePaths.customerEditPath(partyId);
    }
    return AppRoutePaths.vendorEditPath(partyId);
  }
}

class PartyRecord {
  const PartyRecord({
    required this.id,
    required this.vyaparId,
    required this.organizationName,
    required this.ownerName,
    required this.email,
    required this.phone,
    required this.documentPrefix,
    required this.gstState,
    required this.gstStateCode,
    required this.gstNumber,
    required this.bankName,
    required this.bankAccountNumber,
    required this.bankAccountHolderName,
    required this.bankIfscCode,
    required this.bankBranch,
    required this.companyLogoBase64,
    required this.companyLogoFileName,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String vyaparId;
  final String organizationName;
  final String ownerName;
  final String email;
  final String phone;
  final String documentPrefix;
  final String gstState;
  final String gstStateCode;
  final String gstNumber;
  final String bankName;
  final String bankAccountNumber;
  final String bankAccountHolderName;
  final String bankIfscCode;
  final String bankBranch;
  final String companyLogoBase64;
  final String companyLogoFileName;
  final String createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory PartyRecord.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final map = doc.data() ?? <String, dynamic>{};
    DateTime? parseDate(dynamic value) {
      if (value is Timestamp) {
        return value.toDate();
      }
      return null;
    }

    return PartyRecord(
      id: doc.id,
      vyaparId: (map['vyaparId'] ?? '').toString().trim(),
      organizationName: (map['organizationName'] ?? '').toString().trim(),
      ownerName: (map['ownerName'] ?? '').toString().trim(),
      email: (map['email'] ?? '').toString().trim(),
      phone: (map['phone'] ?? '').toString().trim(),
      documentPrefix: (map['documentPrefix'] ?? '').toString().trim(),
      gstState: (map['gstState'] ?? '').toString().trim(),
      gstStateCode: (map['gstStateCode'] ?? '').toString().trim(),
      gstNumber: (map['gstNumber'] ?? '').toString().trim(),
      bankName: (map['bankName'] ?? '').toString().trim(),
      bankAccountNumber: (map['bankAccountNumber'] ?? '').toString().trim(),
      bankAccountHolderName: (map['bankAccountHolderName'] ?? '')
          .toString()
          .trim(),
      bankIfscCode: (map['bankIfscCode'] ?? '').toString().trim(),
      bankBranch: (map['bankBranch'] ?? '').toString().trim(),
      companyLogoBase64: (map['companyLogoBase64'] ?? '').toString().trim(),
      companyLogoFileName: (map['companyLogoFileName'] ?? '').toString().trim(),
      createdBy: (map['createdBy'] ?? '').toString().trim(),
      createdAt: parseDate(map['createdAt']),
      updatedAt: parseDate(map['updatedAt']),
    );
  }

  Map<String, dynamic> toFirestorePayload({required String createdBy}) {
    return <String, dynamic>{
      'vyaparId': vyaparId,
      'organizationName': organizationName,
      'ownerName': ownerName,
      'email': email,
      'phone': phone,
      'documentPrefix': documentPrefix,
      'gstState': gstState,
      'gstStateCode': gstStateCode,
      'gstNumber': gstNumber,
      'bankName': bankName,
      'bankAccountNumber': bankAccountNumber,
      'bankAccountHolderName': bankAccountHolderName,
      'bankIfscCode': bankIfscCode,
      'bankBranch': bankBranch,
      'companyLogoBase64': companyLogoBase64,
      'companyLogoFileName': companyLogoFileName,
      'createdBy': createdBy,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}

class GstIndianState {
  const GstIndianState({required this.name, required this.code});

  final String name;
  final String code;
}

class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
  }
}

class PartySectionCard extends StatelessWidget {
  const PartySectionCard({
    required this.icon,
    required this.title,
    required this.child,
    this.titleStyle,
    super.key,
  });

  final IconData icon;
  final String title;
  final Widget child;
  final TextStyle? titleStyle;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSizes.lg,
              vertical: AppSizes.md,
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    icon,
                    size: AppSizes.iconMd,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: AppSizes.sm),
                Expanded(
                  child: Text(
                    title,
                    style:
                        titleStyle ??
                        Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(padding: const EdgeInsets.all(AppSizes.lg), child: child),
        ],
      ),
    );
  }
}

const List<GstIndianState> gstStates = [
  GstIndianState(name: 'Jammu and Kashmir', code: '01'),
  GstIndianState(name: 'Himachal Pradesh', code: '02'),
  GstIndianState(name: 'Punjab', code: '03'),
  GstIndianState(name: 'Chandigarh', code: '04'),
  GstIndianState(name: 'Uttarakhand', code: '05'),
  GstIndianState(name: 'Haryana', code: '06'),
  GstIndianState(name: 'Delhi', code: '07'),
  GstIndianState(name: 'Rajasthan', code: '08'),
  GstIndianState(name: 'Uttar Pradesh', code: '09'),
  GstIndianState(name: 'Bihar', code: '10'),
  GstIndianState(name: 'Sikkim', code: '11'),
  GstIndianState(name: 'Arunachal Pradesh', code: '12'),
  GstIndianState(name: 'Nagaland', code: '13'),
  GstIndianState(name: 'Manipur', code: '14'),
  GstIndianState(name: 'Mizoram', code: '15'),
  GstIndianState(name: 'Tripura', code: '16'),
  GstIndianState(name: 'Meghalaya', code: '17'),
  GstIndianState(name: 'Assam', code: '18'),
  GstIndianState(name: 'West Bengal', code: '19'),
  GstIndianState(name: 'Jharkhand', code: '20'),
  GstIndianState(name: 'Odisha', code: '21'),
  GstIndianState(name: 'Chhattisgarh', code: '22'),
  GstIndianState(name: 'Madhya Pradesh', code: '23'),
  GstIndianState(name: 'Gujarat', code: '24'),
  GstIndianState(name: 'Dadra and Nagar Haveli and Daman and Diu', code: '26'),
  GstIndianState(name: 'Maharashtra', code: '27'),
  GstIndianState(name: 'Andhra Pradesh', code: '28'),
  GstIndianState(name: 'Karnataka', code: '29'),
  GstIndianState(name: 'Goa', code: '30'),
  GstIndianState(name: 'Lakshadweep', code: '31'),
  GstIndianState(name: 'Kerala', code: '32'),
  GstIndianState(name: 'Tamil Nadu', code: '33'),
  GstIndianState(name: 'Puducherry', code: '34'),
  GstIndianState(name: 'Andaman and Nicobar Islands', code: '35'),
  GstIndianState(name: 'Telangana', code: '36'),
  GstIndianState(name: 'Andhra Pradesh (New)', code: '37'),
  GstIndianState(name: 'Ladakh', code: '38'),
];
