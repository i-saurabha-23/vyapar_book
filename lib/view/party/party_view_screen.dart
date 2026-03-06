import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:vyapar_book/config/app_sizes.dart';
import 'package:vyapar_book/config/themes.dart';
import 'package:vyapar_book/view/party/party_shared.dart';
import 'package:vyapar_book/view_model/auth_view_model.dart';
import 'package:vyapar_book/widgets/widgets.dart';

class PartyViewScreen extends StatelessWidget {
  const PartyViewScreen({required this.type, required this.partyId, super.key});

  final PartyType type;
  final String partyId;

  void _goBack(BuildContext context) {
    if (context.canPop()) {
      context.pop();
      return;
    }
    context.go(type.listPath);
  }

  Widget _readOnlyField({required String label, required String value}) {
    return TextFormField(
      initialValue: value,
      readOnly: true,
      decoration: InputDecoration(labelText: label),
    );
  }

  Widget _buildFieldWrap(List<Widget> children) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 1260
            ? 5
            : width >= 1000
            ? 4
            : width >= 760
            ? 3
            : width >= 520
            ? 2
            : 1;
        final gap = AppSizes.md;
        final itemWidth = (width - (columns - 1) * gap) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: children
              .map((child) => SizedBox(width: itemWidth, child: child))
              .toList(growable: false),
        );
      },
    );
  }

  Widget _logoPreview(String base64Logo) {
    if (base64Logo.trim().isEmpty) {
      return Container(
        width: 106,
        height: 106,
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(AppSizes.radiusMd),
          border: Border.all(color: AppColors.border),
        ),
        child: const Icon(
          Icons.business_outlined,
          size: AppSizes.iconXl,
          color: AppColors.textSecondary,
        ),
      );
    }
    try {
      final bytes = base64Decode(base64Logo);
      return ClipRRect(
        borderRadius: BorderRadius.circular(AppSizes.radiusMd),
        child: Image.memory(bytes, width: 106, height: 106, fit: BoxFit.cover),
      );
    } catch (_) {
      return Container(
        width: 106,
        height: 106,
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(AppSizes.radiusMd),
          border: Border.all(color: AppColors.border),
        ),
        child: const Icon(
          Icons.broken_image_outlined,
          size: AppSizes.iconXl,
          color: AppColors.textSecondary,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authUser = context.watch<AuthViewModel>().currentUser;
    if (authUser == null) {
      return ListView(
        padding: AppInsets.screen,
        children: const [
          AppCard(
            child: Text('Unable to load user context. Please login again.'),
          ),
        ],
      );
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection(type.collectionName)
          .doc(partyId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ListView(
            padding: AppInsets.screen,
            children: [
              AppCard(
                child: Text(
                  'Unable to load ${type.singularLabel.toLowerCase()} details.',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: AppColors.error),
                ),
              ),
            ],
          );
        }

        if (!snapshot.hasData ||
            snapshot.connectionState == ConnectionState.waiting) {
          return ListView(
            padding: AppInsets.screen,
            children: const [Center(child: CircularProgressIndicator())],
          );
        }

        final doc = snapshot.data!;
        if (!doc.exists || doc.data() == null) {
          return ListView(
            padding: AppInsets.screen,
            children: [
              AppCard(child: Text('${type.singularLabel} not found.')),
            ],
          );
        }

        final record = PartyRecord.fromDoc(doc);
        if (record.createdBy != authUser.uid) {
          return ListView(
            padding: AppInsets.screen,
            children: const [
              AppCard(child: Text('You do not have access to this record.')),
            ],
          );
        }

        return ListView(
          padding: AppInsets.screen,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => _goBack(context),
                icon: const Icon(Icons.arrow_back_outlined),
                label: const Text('Back'),
              ),
            ),
            AppGaps.vMd,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${type.singularLabel} Details',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                      ),
                      AppGaps.vXs,
                      Text(
                        'View complete ${type.singularLabel.toLowerCase()} profile information',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => context.go(type.editPath(record.id)),
                  icon: const Icon(Icons.edit_outlined),
                  label: Text('Edit ${type.singularLabel}'),
                ),
              ],
            ),
            AppGaps.vLg,
            PartySectionCard(
              icon: Icons.image_outlined,
              title: 'Company Logo',
              child: Row(
                children: [
                  _logoPreview(record.companyLogoBase64),
                  AppGaps.hLg,
                  Expanded(
                    child: Text(
                      record.companyLogoFileName.isEmpty
                          ? 'No logo uploaded'
                          : record.companyLogoFileName,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            AppGaps.vMd,
            PartySectionCard(
              icon: Icons.apartment_outlined,
              title: 'Legal Entity Details',
              child: _buildFieldWrap([
                _readOnlyField(label: 'Vyapar ID', value: record.vyaparId),
                _readOnlyField(
                  label: 'Company Name',
                  value: record.organizationName,
                ),
                _readOnlyField(label: 'Owner Name', value: record.ownerName),
                _readOnlyField(label: 'Email', value: record.email),
                _readOnlyField(label: 'Phone', value: record.phone),
                _readOnlyField(
                  label: 'Document Prefix',
                  value: record.documentPrefix,
                ),
              ]),
            ),
            AppGaps.vMd,
            PartySectionCard(
              icon: Icons.receipt_long_outlined,
              title: 'GST and Tax Identity',
              child: _buildFieldWrap([
                _readOnlyField(label: 'GST State', value: record.gstState),
                _readOnlyField(
                  label: 'GST State Code',
                  value: record.gstStateCode,
                ),
                _readOnlyField(label: 'GST Number', value: record.gstNumber),
              ]),
            ),
            AppGaps.vMd,
            PartySectionCard(
              icon: Icons.account_balance_outlined,
              title: 'Bank Account Details',
              child: _buildFieldWrap([
                _readOnlyField(label: 'Bank Name', value: record.bankName),
                _readOnlyField(
                  label: 'Account Number',
                  value: record.bankAccountNumber,
                ),
                _readOnlyField(
                  label: 'Account Holder Name',
                  value: record.bankAccountHolderName,
                ),
                _readOnlyField(label: 'IFSC Code', value: record.bankIfscCode),
                _readOnlyField(label: 'Branch', value: record.bankBranch),
              ]),
            ),
          ],
        );
      },
    );
  }
}
