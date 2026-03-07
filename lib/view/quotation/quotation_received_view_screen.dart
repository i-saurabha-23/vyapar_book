import 'dart:convert';
import 'dart:typed_data';

import 'package:cherry_toast/cherry_toast.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:vyapar_book/config/app_routes.dart';
import 'package:vyapar_book/config/app_sizes.dart';
import 'package:vyapar_book/config/themes.dart';
import 'package:vyapar_book/model/auth_user.dart';
import 'package:vyapar_book/view/quotation/quotation_shared.dart';
import 'package:vyapar_book/view_model/auth_view_model.dart';
import 'package:vyapar_book/widgets/widgets.dart';

class QuotationReceivedViewScreen extends StatefulWidget {
  const QuotationReceivedViewScreen({required this.quotationId, super.key});

  final String quotationId;

  @override
  State<QuotationReceivedViewScreen> createState() =>
      _QuotationReceivedViewScreenState();
}

class _QuotationReceivedViewScreenState
    extends State<QuotationReceivedViewScreen> {
  static const String _quotationPdfEndpoint = String.fromEnvironment(
    'QUOTATION_PDF_ENDPOINT',
    defaultValue: 'https://fsh60pfq-3000.inc1.devtunnels.ms/quotation/pdf',
  );

  bool _isSubmitting = false;
  bool _isDownloading = false;

  Uri _quotationPdfUri({
    required String quotationId,
    required String requesterUid,
  }) {
    final hasPlaceholder = _quotationPdfEndpoint.contains('{quotationId}');
    final endpoint = _quotationPdfEndpoint
        .replaceAll('{quotationId}', Uri.encodeComponent(quotationId))
        .trim();
    final uri = Uri.parse(endpoint);
    final queryParameters = <String, String>{...uri.queryParameters};

    if (!hasPlaceholder && !queryParameters.containsKey('quotationId')) {
      queryParameters['quotationId'] = quotationId;
    }
    queryParameters.putIfAbsent('uid', () => requesterUid);

    return uri.replace(queryParameters: queryParameters);
  }

  String _downloadErrorMessage(http.Response response) {
    if (response.bodyBytes.isEmpty) {
      return 'Backend returned status ${response.statusCode}.';
    }

    try {
      final decoded = utf8.decode(response.bodyBytes);
      final body = jsonDecode(decoded);
      if (body is Map<String, dynamic>) {
        final error = body['error'];
        if (error is String && error.trim().isNotEmpty) {
          return error.trim();
        }
      }
    } catch (_) {
      // Keep generic message when the response body is not JSON.
    }

    return 'Backend returned status ${response.statusCode}.';
  }

  String _pdfFileName(QuotationRecord record) {
    final safeQuotationNumber = record.quotationNumber.replaceAll(
      RegExp(r'[^A-Za-z0-9._-]+'),
      '_',
    );
    return '${safeQuotationNumber}_${DateTime.now().millisecondsSinceEpoch}.pdf';
  }

  bool _hasPdfSignature(Uint8List bytes) {
    if (bytes.length < 5) return false;
    return bytes[0] == 0x25 && // %
        bytes[1] == 0x50 && // P
        bytes[2] == 0x44 && // D
        bytes[3] == 0x46 && // F
        bytes[4] == 0x2D; // -
  }

  String _textValue(dynamic value) => (value ?? '').toString().trim();

  String _withFallback(String preferred, String fallback) {
    final normalizedPreferred = preferred.trim();
    if (normalizedPreferred.isNotEmpty) return normalizedPreferred;
    return fallback.trim();
  }

  Future<Map<String, dynamic>> _loadSenderProfile(String senderUid) async {
    final normalizedUid = senderUid.trim();
    if (normalizedUid.isEmpty) return <String, dynamic>{};

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(normalizedUid)
          .get();
      return doc.data() ?? <String, dynamic>{};
    } catch (error) {
      debugPrint('Unable to load sender profile for PDF: $error');
      return <String, dynamic>{};
    }
  }

  Map<String, dynamic> _senderProfilePayload({
    required QuotationRecord record,
    required Map<String, dynamic> senderProfileRaw,
  }) {
    final organizationName = _textValue(senderProfileRaw['organizationName']);
    final senderVyaparId = _withFallback(
      _textValue(senderProfileRaw['vyaparId']),
      record.createdByVyaparId,
    );

    return <String, dynamic>{
      'uid': _withFallback(
        _textValue(senderProfileRaw['uid']),
        record.createdBy,
      ),
      'vyaparId': senderVyaparId,
      'organizationName': _withFallback(organizationName, senderVyaparId),
      'ownerName': _textValue(senderProfileRaw['ownerName']),
      'email': _textValue(senderProfileRaw['email']),
      'phone': _textValue(senderProfileRaw['phone']),
      'gstState': _textValue(senderProfileRaw['gstState']),
      'gstStateCode': _textValue(senderProfileRaw['gstStateCode']),
      'gstNumber': _textValue(senderProfileRaw['gstNumber']),
      'bankName': _textValue(senderProfileRaw['bankName']),
      'bankAccountNumber': _textValue(senderProfileRaw['bankAccountNumber']),
      'bankAccountHolderName': _textValue(
        senderProfileRaw['bankAccountHolderName'],
      ),
      'bankIfscCode': _textValue(senderProfileRaw['bankIfscCode']),
      'bankBranch': _textValue(senderProfileRaw['bankBranch']),
      'companyLogoBase64': _textValue(senderProfileRaw['companyLogoBase64']),
      'companyLogoFileName': _textValue(
        senderProfileRaw['companyLogoFileName'],
      ),
      'addressLine1': _textValue(senderProfileRaw['addressLine1']),
      'addressLine2': _textValue(senderProfileRaw['addressLine2']),
      'city': _textValue(senderProfileRaw['city']),
      'pincode': _textValue(senderProfileRaw['pincode']),
      'country': _textValue(senderProfileRaw['country']),
    };
  }

  Map<String, dynamic> _receiverProfilePayload({
    required QuotationRecord record,
    required AuthUser receiverUser,
  }) {
    final party = record.party;
    final receiverVyaparId = _withFallback(
      receiverUser.vyaparId,
      _withFallback(record.recipientVyaparId ?? '', party.vyaparId),
    );

    return <String, dynamic>{
      'uid': receiverUser.uid,
      'vyaparId': receiverVyaparId,
      'organizationName': _withFallback(
        receiverUser.organizationName,
        party.organizationName,
      ),
      'ownerName': _withFallback(receiverUser.ownerName, party.ownerName),
      'email': _withFallback(receiverUser.email, party.email),
      'phone': _withFallback(receiverUser.phone, party.phone),
      'gstState': _withFallback(receiverUser.gstState ?? '', party.gstState),
      'gstStateCode': _textValue(receiverUser.gstStateCode),
      'gstNumber': _withFallback(receiverUser.gstNumber ?? '', party.gstNumber),
      'bankName': _textValue(receiverUser.bankName),
      'bankAccountNumber': _textValue(receiverUser.bankAccountNumber),
      'bankAccountHolderName': _textValue(receiverUser.bankAccountHolderName),
      'bankIfscCode': _textValue(receiverUser.bankIfscCode),
      'bankBranch': _textValue(receiverUser.bankBranch),
      'companyLogoBase64': _textValue(receiverUser.companyLogoBase64),
      'companyLogoFileName': _textValue(receiverUser.companyLogoFileName),
    };
  }

  Map<String, dynamic> _quotationPdfPayload({
    required QuotationRecord record,
    required Map<String, dynamic> senderProfile,
    required Map<String, dynamic> receiverProfile,
  }) {
    final senderVyaparId = _textValue(senderProfile['vyaparId']);
    final receiverVyaparId = _textValue(receiverProfile['vyaparId']);

    return <String, dynamic>{
      'quotation': <String, dynamic>{
        'id': record.id,
        'quotationId': record.id,
        'quotationNumber': record.quotationNumber,
        'status': record.status.name,
        'revision': record.revision,
        'financialYear': record.financialYear,
        'quotationDate': record.quotationDate.toIso8601String(),
        'validTillDate': record.validTillDate.toIso8601String(),
        'validityDays': record.validityDays,
        'createdByVyaparId': _withFallback(
          senderVyaparId,
          record.createdByVyaparId,
        ),
        'recipientVyaparId': _withFallback(
          receiverVyaparId,
          _withFallback(record.recipientVyaparId ?? '', record.party.vyaparId),
        ),
        'recipientMessage': record.recipientMessage ?? '',
        'notes': record.notes,
        'termsAndConditions': record.termsAndConditions,
        'subtotal': record.subtotal,
        'discountTotal': record.discountTotal,
        'gstTotal': record.gstTotal,
        'grandTotal': record.grandTotal,
        'party': <String, dynamic>{...receiverProfile},
        'items': record.items
            .map(
              (item) => <String, dynamic>{
                'title': item.title,
                'description': item.description,
                'hsnCode': item.hsnCode,
                'quantity': item.quantity,
                'unit': item.unit,
                'amount': item.amount,
                'discountType': item.discountType.name,
                'discountValue': item.discountValue,
                'gstPercent': item.gstPercent,
              },
            )
            .toList(growable: false),
      },
      'issuer': <String, dynamic>{...senderProfile},
      'party': <String, dynamic>{...receiverProfile},
    };
  }

  Color _statusColor(QuotationStatus status) {
    switch (status) {
      case QuotationStatus.draft:
        return AppColors.warning;
      case QuotationStatus.sent:
        return AppColors.info;
      case QuotationStatus.reverted:
        return Colors.deepOrange;
      case QuotationStatus.accepted:
        return AppColors.success;
    }
  }

  Widget _statusPill(QuotationStatus status) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.md,
        vertical: AppSizes.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(AppSizes.radiusPill),
      ),
      child: Text(
        status.label,
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }

  Future<String?> _promptMessage({required bool requireMessage}) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(requireMessage ? 'Revert Quotation' : 'Accept Quotation'),
          content: TextFormField(
            controller: controller,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: requireMessage
                  ? 'Reason / Message (required)'
                  : 'Message (optional)',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final message = controller.text.trim();
                if (requireMessage && message.isEmpty) {
                  return;
                }
                Navigator.of(dialogContext).pop(message);
              },
              child: Text(requireMessage ? 'Revert' : 'Accept'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    return result;
  }

  Future<void> _updateResponse({
    required QuotationRecord record,
    required AuthUserSnapshot auth,
    required bool isAccept,
  }) async {
    if (_isSubmitting) return;

    final message = await _promptMessage(requireMessage: !isAccept);
    if (message == null) return;

    setState(() {
      _isSubmitting = true;
    });

    try {
      final docRef = FirebaseFirestore.instance
          .collection('quotations')
          .doc(record.id);

      final action = isAccept ? 'accepted' : 'reverted';
      final status = isAccept
          ? QuotationStatus.accepted
          : QuotationStatus.reverted;
      final fallbackMessage = isAccept ? 'Accepted' : 'Reverted';

      await docRef.set(<String, dynamic>{
        'status': status.name,
        'lastResponseMessage': message.isEmpty ? fallbackMessage : message,
        'lastResponseAt': FieldValue.serverTimestamp(),
        if (isAccept) 'acceptedAt': FieldValue.serverTimestamp(),
        if (!isAccept) 'revertedAt': FieldValue.serverTimestamp(),
        'revision': record.revision + 1,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await appendQuotationRevision(
        quotationRef: docRef,
        action: action,
        actorUid: auth.uid,
        actorVyaparId: auth.vyaparId,
        note: message,
      );

      if (!mounted) return;
      CherryToast.success(
        title: Text(isAccept ? 'Quotation Accepted' : 'Quotation Reverted'),
        description: Text(
          isAccept
              ? 'The sender has been notified of acceptance.'
              : 'The sender can now edit and resend this quotation.',
        ),
      ).show(context);
    } catch (_) {
      if (!mounted) return;
      CherryToast.error(
        title: const Text('Update Failed'),
        description: const Text('Unable to submit your response.'),
      ).show(context);
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> _downloadQuotation({
    required QuotationRecord record,
    required String requesterUid,
    required AuthUser receiverUser,
  }) async {
    if (_isDownloading) return;

    setState(() {
      _isDownloading = true;
    });

    try {
      final uri = _quotationPdfUri(
        quotationId: record.id,
        requesterUid: requesterUid,
      );
      final senderProfileRaw = await _loadSenderProfile(record.createdBy);
      final senderProfile = _senderProfilePayload(
        record: record,
        senderProfileRaw: senderProfileRaw,
      );
      final receiverProfile = _receiverProfilePayload(
        record: record,
        receiverUser: receiverUser,
      );

      final useFirestoreEndpoint = _quotationPdfEndpoint.contains(
        '{quotationId}',
      );
      debugPrint(
        'Downloading quotation PDF via ${useFirestoreEndpoint ? 'GET' : 'POST'} from: $uri',
      );

      final response =
          await (useFirestoreEndpoint
                  ? http.get(
                      uri,
                      headers: <String, String>{
                        'Accept': 'application/pdf',
                        'x-user-uid': requesterUid,
                      },
                    )
                  : http.post(
                      uri,
                      headers: <String, String>{
                        'Accept': 'application/pdf',
                        'Content-Type': 'application/json',
                        'x-user-uid': requesterUid,
                      },
                      body: jsonEncode(
                        _quotationPdfPayload(
                          record: record,
                          senderProfile: senderProfile,
                          receiverProfile: receiverProfile,
                        ),
                      ),
                    ))
              .timeout(const Duration(seconds: 120));

      if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
        debugPrint(
          'Quotation PDF download failed with status: ${response.statusCode}',
        );
        throw Exception(_downloadErrorMessage(response));
      }
      final contentType = (response.headers['content-type'] ?? '')
          .toLowerCase();
      if (!contentType.contains('application/pdf')) {
        debugPrint('Unexpected content-type for quotation PDF: $contentType');
        throw Exception('Backend returned an invalid file type.');
      }
      if (!_hasPdfSignature(response.bodyBytes)) {
        throw Exception('Backend did not return a valid PDF binary.');
      }

      final savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Download Quotation',
        fileName: _pdfFileName(record),
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        bytes: response.bodyBytes,
      );

      if (!mounted) return;
      CherryToast.success(
        title: const Text('Downloaded'),
        description: Text(
          savedPath == null
              ? 'Quotation download started.'
              : 'Saved to: $savedPath',
        ),
      ).show(context);
    } catch (error) {
      if (!mounted) return;
      debugPrint('Quotation PDF download error: $error');
      final message = error.toString().replaceFirst('Exception: ', '').trim();
      CherryToast.error(
        title: const Text('Download Failed'),
        description: Text(
          message.isEmpty ? 'Unable to download quotation PDF.' : message,
        ),
      ).show(context);
    } finally {
      if (mounted) {
        setState(() {
          _isDownloading = false;
        });
      }
    }
  }

  Widget _readOnlyField({required String label, required String value}) {
    return TextFormField(
      initialValue: value,
      readOnly: true,
      decoration: InputDecoration(labelText: label),
    );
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

    final authSnapshot = AuthUserSnapshot(
      uid: authUser.uid,
      vyaparId: authUser.vyaparId,
    );

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('quotations')
          .doc(widget.quotationId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ListView(
            padding: AppInsets.screen,
            children: [
              AppCard(
                child: Text(
                  'Unable to load received quotation details.',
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
            children: const [
              AppCard(child: Text('Received quotation not found.')),
            ],
          );
        }

        final record = QuotationRecord.fromDoc(doc);
        if (record.recipientUid != authSnapshot.uid) {
          return ListView(
            padding: AppInsets.screen,
            children: const [
              AppCard(child: Text('You do not have access to this quotation.')),
            ],
          );
        }

        return ListView(
          padding: AppInsets.screen,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () {
                  if (context.canPop()) {
                    context.pop();
                    return;
                  }
                  context.go(AppRoutePaths.quotations);
                },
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
                        'Received ${record.quotationNumber}',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                      ),
                      AppGaps.vXs,
                      _statusPill(record.status),
                    ],
                  ),
                ),
                Wrap(
                  spacing: AppSizes.sm,
                  runSpacing: AppSizes.sm,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _isSubmitting || _isDownloading
                          ? null
                          : () => _downloadQuotation(
                              record: record,
                              requesterUid: authSnapshot.uid,
                              receiverUser: authUser,
                            ),
                      icon: _isDownloading
                          ? const SizedBox(
                              width: AppSizes.iconSm,
                              height: AppSizes.iconSm,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.download_outlined),
                      label: const Text('Download'),
                    ),
                    OutlinedButton.icon(
                      onPressed:
                          _isSubmitting || record.status != QuotationStatus.sent
                          ? null
                          : () => _updateResponse(
                              record: record,
                              auth: authSnapshot,
                              isAccept: false,
                            ),
                      icon: const Icon(Icons.undo_outlined),
                      label: const Text('Revert'),
                    ),
                    ElevatedButton.icon(
                      onPressed:
                          _isSubmitting || record.status != QuotationStatus.sent
                          ? null
                          : () => _updateResponse(
                              record: record,
                              auth: authSnapshot,
                              isAccept: true,
                            ),
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: AppSizes.iconSm,
                              height: AppSizes.iconSm,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check_circle_outline),
                      label: const Text('Accept'),
                    ),
                  ],
                ),
              ],
            ),
            AppGaps.vMd,
            if (record.notes.trim().isNotEmpty ||
                record.termsAndConditions.trim().isNotEmpty)
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Additional Details',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (record.notes.trim().isNotEmpty) ...[
                      AppGaps.vMd,
                      Text(
                        'Notes',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      AppGaps.vXs,
                      SelectionArea(
                        child: Text(
                          record.notes,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                    if (record.termsAndConditions.trim().isNotEmpty) ...[
                      AppGaps.vMd,
                      Text(
                        'Terms & Conditions',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      AppGaps.vXs,
                      SelectionArea(
                        child: Text(
                          record.termsAndConditions,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            AppGaps.vMd,
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Quotation Info',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  AppGaps.vMd,
                  Wrap(
                    spacing: AppSizes.md,
                    runSpacing: AppSizes.md,
                    children: [
                      SizedBox(
                        width: 280,
                        child: _readOnlyField(
                          label: 'Quotation Number',
                          value: record.quotationNumber,
                        ),
                      ),
                      SizedBox(
                        width: 280,
                        child: _readOnlyField(
                          label: 'Sender Vyapar ID',
                          value: record.createdByVyaparId,
                        ),
                      ),
                      SizedBox(
                        width: 280,
                        child: _readOnlyField(
                          label: 'Quotation Date',
                          value: formatIndianDate(record.quotationDate),
                        ),
                      ),
                      SizedBox(
                        width: 280,
                        child: _readOnlyField(
                          label: 'Valid Till',
                          value: formatIndianDate(record.validTillDate),
                        ),
                      ),
                      SizedBox(
                        width: 280,
                        child: _readOnlyField(
                          label: 'Party',
                          value: record.party.organizationName,
                        ),
                      ),
                      SizedBox(
                        width: 280,
                        child: _readOnlyField(
                          label: 'Party Vyapar ID',
                          value: record.party.vyaparId,
                        ),
                      ),
                    ],
                  ),
                  if ((record.recipientMessage ?? '').isNotEmpty) ...[
                    AppGaps.vMd,
                    Text('Sender Message: ${record.recipientMessage}'),
                  ],
                  if ((record.lastResponseMessage ?? '').isNotEmpty) ...[
                    AppGaps.vSm,
                    Text('Your Last Response: ${record.lastResponseMessage}'),
                  ],
                ],
              ),
            ),
            AppGaps.vMd,
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Items',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  AppGaps.vMd,
                  AppDataTable(
                    type: AppTableType.headerRow,
                    headers: const [
                      'S/N',
                      'Item',
                      'HSN',
                      'Qty',
                      'Amount ($kRupeeSymbol)',
                      'Discount',
                      'GST %',
                      'Total ($kRupeeSymbol)',
                    ],
                    rows: List.generate(record.items.length, (index) {
                      final item = record.items[index];
                      return [
                        DataCell(Text('${index + 1}')),
                        DataCell(
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.title),
                              if (item.description.isNotEmpty)
                                Text(
                                  item.description,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                            ],
                          ),
                        ),
                        DataCell(Text(item.hsnCode)),
                        DataCell(
                          Text(
                            '${item.quantity.toStringAsFixed(2)} ${item.unit}',
                          ),
                        ),
                        DataCell(Text(formatCurrency(item.amount))),
                        DataCell(
                          Text(
                            '${item.discountValue.toStringAsFixed(2)} ${item.discountType.shortLabel}',
                          ),
                        ),
                        DataCell(Text(item.gstPercent.toStringAsFixed(2))),
                        DataCell(Text(formatCurrency(item.totalAmount))),
                      ];
                    }),
                  ),
                ],
              ),
            ),
            AppGaps.vMd,
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Totals',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  AppGaps.vMd,
                  _TotalRow(
                    label: 'Subtotal',
                    value: formatCurrency(record.subtotal),
                  ),
                  _TotalRow(
                    label: 'Discount',
                    value: formatCurrency(record.discountTotal),
                  ),
                  _TotalRow(
                    label: 'GST',
                    value: formatCurrency(record.gstTotal),
                  ),
                  const Divider(),
                  _TotalRow(
                    label: 'Grand Total',
                    value: formatCurrency(record.grandTotal),
                    isStrong: true,
                  ),
                ],
              ),
            ),
            AppGaps.vXxl,
          ],
        );
      },
    );
  }
}

class AuthUserSnapshot {
  const AuthUserSnapshot({required this.uid, required this.vyaparId});

  final String uid;
  final String vyaparId;
}

class _TotalRow extends StatelessWidget {
  const _TotalRow({
    required this.label,
    required this.value,
    this.isStrong = false,
  });

  final String label;
  final String value;
  final bool isStrong;

  @override
  Widget build(BuildContext context) {
    final style = isStrong
        ? Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)
        : Theme.of(context).textTheme.bodyLarge;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSizes.xs),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }
}
