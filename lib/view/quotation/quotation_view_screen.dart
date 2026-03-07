import 'package:cherry_toast/cherry_toast.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:vyapar_book/config/app_routes.dart';
import 'package:vyapar_book/config/app_sizes.dart';
import 'package:vyapar_book/config/themes.dart';
import 'package:vyapar_book/view/quotation/quotation_shared.dart';
import 'package:vyapar_book/view_model/auth_view_model.dart';
import 'package:vyapar_book/widgets/widgets.dart';

class QuotationViewScreen extends StatefulWidget {
  const QuotationViewScreen({required this.quotationId, super.key});

  final String quotationId;

  @override
  State<QuotationViewScreen> createState() => _QuotationViewScreenState();
}

class _QuotationViewScreenState extends State<QuotationViewScreen> {
  bool _isSending = false;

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

  Widget _readOnlyField({required String label, required String value}) {
    return TextFormField(
      initialValue: value,
      readOnly: true,
      decoration: InputDecoration(labelText: label),
    );
  }

  Future<void> _sendQuotation({
    required QuotationRecord record,
    required String actorUid,
    required String actorVyaparId,
  }) async {
    if (_isSending) return;

    final vyaparIdController = TextEditingController();
    final messageController = TextEditingController();

    final decision = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Send Quotation'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: vyaparIdController,
                decoration: const InputDecoration(
                  labelText: 'Recipient Vyapar ID',
                ),
                textCapitalization: TextCapitalization.characters,
              ),
              AppGaps.vMd,
              TextFormField(
                controller: messageController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Message (optional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Send'),
            ),
          ],
        );
      },
    );

    if (decision != true) {
      vyaparIdController.dispose();
      messageController.dispose();
      return;
    }

    if (!mounted) {
      vyaparIdController.dispose();
      messageController.dispose();
      return;
    }

    final recipientVyaparId = vyaparIdController.text.trim().toUpperCase();
    final sendMessage = messageController.text.trim();

    vyaparIdController.dispose();
    messageController.dispose();

    if (recipientVyaparId.isEmpty) {
      CherryToast.error(
        title: const Text('Vyapar ID Required'),
        description: const Text('Please enter a recipient Vyapar ID.'),
      ).show(context);
      return;
    }

    if (recipientVyaparId == actorVyaparId.trim().toUpperCase()) {
      CherryToast.error(
        title: const Text('Invalid Recipient'),
        description: const Text('You cannot send a quotation to your own account.'),
      ).show(context);
      return;
    }

    setState(() {
      _isSending = true;
    });

    try {
      final recipientMatch = await FirebaseFirestore.instance
          .collection('users')
          .where('vyaparId', isEqualTo: recipientVyaparId)
          .limit(1)
          .get();

      if (recipientMatch.docs.isEmpty) {
        if (!mounted) return;
        CherryToast.error(
          title: const Text('Recipient Not Found'),
          description: const Text('No user exists with this Vyapar ID.'),
        ).show(context);
        return;
      }

      final recipientUid = recipientMatch.docs.first.id;
      final docRef = FirebaseFirestore.instance
          .collection('quotations')
          .doc(record.id);

      await docRef.set(<String, dynamic>{
        'status': QuotationStatus.sent.name,
        'recipientUid': recipientUid,
        'recipientVyaparId': recipientVyaparId,
        'recipientMessage': sendMessage,
        'sentAt': FieldValue.serverTimestamp(),
        'lastResponseAt': null,
        'lastResponseMessage': null,
        'acceptedAt': null,
        'revertedAt': null,
        'revision': record.revision + 1,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await appendQuotationRevision(
        quotationRef: docRef,
        action: 'sent',
        actorUid: actorUid,
        actorVyaparId: actorVyaparId,
        note: sendMessage,
      );

      if (!mounted) return;
      CherryToast.success(
        title: const Text('Quotation Sent'),
        description: Text('Quotation sent to $recipientVyaparId.'),
      ).show(context);
    } catch (_) {
      if (!mounted) return;
      CherryToast.error(
        title: const Text('Send Failed'),
        description: const Text('Unable to send quotation right now.'),
      ).show(context);
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  Widget _revisions(String quotationId) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('quotations')
          .doc(quotationId)
          .collection('revisions')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return AppCard(
            child: Text(
              'Unable to load revision history.',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: AppColors.error),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snapshot.data?.docs ?? const [];
        if (docs.isEmpty) {
          return const AppCard(child: Text('No revision history available.'));
        }

        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Revision History',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
              ),
              AppGaps.vSm,
              ...docs.map((doc) {
                final map = doc.data();
                final action = (map['action'] ?? 'updated').toString();
                final actorVyaparId =
                    (map['actorVyaparId'] ?? '').toString().trim();
                final note = (map['note'] ?? '').toString().trim();
                final timestamp = map['createdAt'];
                final createdAt = timestamp is Timestamp ? timestamp.toDate() : null;

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSizes.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${action.toUpperCase()} by $actorVyaparId',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      if (createdAt != null)
                        Text(
                          formatIndianDate(createdAt),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      if (note.isNotEmpty)
                        Text(
                          note,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      const Divider(),
                    ],
                  ),
                );
              }),
            ],
          ),
        );
      },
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
                  'Unable to load quotation details.',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: AppColors.error),
                ),
              ),
            ],
          );
        }

        if (!snapshot.hasData || snapshot.connectionState == ConnectionState.waiting) {
          return ListView(
            padding: AppInsets.screen,
            children: const [Center(child: CircularProgressIndicator())],
          );
        }

        final doc = snapshot.data!;
        if (!doc.exists || doc.data() == null) {
          return ListView(
            padding: AppInsets.screen,
            children: const [AppCard(child: Text('Quotation not found.'))],
          );
        }

        final record = QuotationRecord.fromDoc(doc);
        if (record.createdBy != authUser.uid) {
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
                        'Quotation ${record.quotationNumber}',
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
                      onPressed: record.canEdit
                          ? () => context.go(
                                AppRoutePaths.quotationEditPath(record.id),
                              )
                          : null,
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit'),
                    ),
                    ElevatedButton.icon(
                      onPressed:
                          _isSending ||
                              record.status == QuotationStatus.sent ||
                              record.status == QuotationStatus.accepted
                          ? null
                          : () => _sendQuotation(
                                record: record,
                                actorUid: authUser.uid,
                                actorVyaparId: authUser.vyaparId,
                              ),
                      icon: _isSending
                          ? const SizedBox(
                              width: AppSizes.iconSm,
                              height: AppSizes.iconSm,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send_outlined),
                      label: const Text('Send via Vyapar ID'),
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
                          label: 'Validity (Days)',
                          value: record.validityDays.toString(),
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
                  if ((record.recipientVyaparId ?? '').isNotEmpty) ...[
                    AppGaps.vMd,
                    Text(
                      'Last Sent To: ${record.recipientVyaparId}',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                  if ((record.lastResponseMessage ?? '').isNotEmpty) ...[
                    AppGaps.vSm,
                    Text(
                      'Receiver Message: ${record.lastResponseMessage}',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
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
                          Text('${item.quantity.toStringAsFixed(2)} ${item.unit}'),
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
            AppGaps.vMd,
            _revisions(record.id),
            AppGaps.vXxl,
          ],
        );
      },
    );
  }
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
        ? Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            )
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
