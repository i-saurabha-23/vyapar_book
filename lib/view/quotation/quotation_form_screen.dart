import 'dart:math';

import 'package:cherry_toast/cherry_toast.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:vyapar_book/config/app_routes.dart';
import 'package:vyapar_book/config/app_sizes.dart';
import 'package:vyapar_book/config/themes.dart';
import 'package:vyapar_book/view/quotation/quotation_shared.dart';
import 'package:vyapar_book/view_model/auth_view_model.dart';
import 'package:vyapar_book/widgets/widgets.dart';

class QuotationFormScreen extends StatefulWidget {
  const QuotationFormScreen({this.quotationId, super.key});

  final String? quotationId;

  bool get isEdit => quotationId != null;

  @override
  State<QuotationFormScreen> createState() => _QuotationFormScreenState();
}

class _QuotationFormScreenState extends State<QuotationFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  static const String _rupeeSymbol = '\u20B9';
  static const List<String> _unitOptions = [
    'Nos',
    'Kg',
    'Gm',
    'Ltr',
    'Ml',
    'Box',
    'Pack',
    'Set',
    'Mtr',
    'Sqft',
  ];

  final TextEditingController _quotationNumberController =
      TextEditingController();
  final TextEditingController _partyVyaparIdController =
      TextEditingController();
  final TextEditingController _partyOrganizationController =
      TextEditingController();
  final TextEditingController _partyOwnerController = TextEditingController();
  final TextEditingController _partyEmailController = TextEditingController();
  final TextEditingController _partyPhoneController = TextEditingController();
  final TextEditingController _partyGstController = TextEditingController();
  final TextEditingController _partyGstStateController =
      TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _termsController = TextEditingController();

  bool _didInitialize = false;
  bool _isLoadingInitialData = false;
  bool _isSaving = false;

  DateTime _quotationDate = DateTime.now();
  DateTime _validTillDate = DateTime.now().add(const Duration(days: 30));

  List<QuotationPartyOption> _parties = const <QuotationPartyOption>[];
  QuotationPartyOption? _selectedParty;
  QuotationPartyType _partyType = QuotationPartyType.customer;

  QuotationRecord? _loadedRecord;

  final List<_QuotationLineItemDraft> _itemDrafts = <_QuotationLineItemDraft>[];

  int get _validityDays {
    final diff = _validTillDate.difference(_quotationDate).inDays + 1;
    return max(1, diff);
  }

  @override
  void initState() {
    super.initState();
    _itemDrafts.add(_QuotationLineItemDraft());
  }

  @override
  void dispose() {
    _quotationNumberController.dispose();
    _partyVyaparIdController.dispose();
    _partyOrganizationController.dispose();
    _partyOwnerController.dispose();
    _partyEmailController.dispose();
    _partyPhoneController.dispose();
    _partyGstController.dispose();
    _partyGstStateController.dispose();
    _notesController.dispose();
    _termsController.dispose();
    for (final draft in _itemDrafts) {
      draft.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInitialize) return;
    _didInitialize = true;
    _loadInitialData();
  }

  void _applyPartyDetails(QuotationPartyOption party) {
    _partyType = party.type;
    _partyVyaparIdController.text = party.vyaparId.toUpperCase();
    _partyOrganizationController.text = party.organizationName;
    _partyOwnerController.text = party.ownerName;
    _partyEmailController.text = party.email;
    _partyPhoneController.text = party.phone;
    _partyGstController.text = party.gstNumber.toUpperCase();
    _partyGstStateController.text = party.gstState;
  }

  void _onSelectedPartyChanged(QuotationPartyOption? party) {
    setState(() {
      _selectedParty = party;
      if (party != null) {
        _applyPartyDetails(party);
      }
    });
  }

  Future<void> _loadInitialData() async {
    final authUser = context.read<AuthViewModel>().currentUser;
    if (authUser == null) return;

    setState(() {
      _isLoadingInitialData = true;
    });

    try {
      final parties = await fetchQuotationParties(
        firestore: FirebaseFirestore.instance,
        createdBy: authUser.uid,
      );

      if (widget.isEdit) {
        final quotationId = widget.quotationId;
        if (quotationId == null) return;

        final doc = await FirebaseFirestore.instance
            .collection('quotations')
            .doc(quotationId)
            .get();

        if (!doc.exists || doc.data() == null) {
          if (!mounted) return;
          CherryToast.error(
            title: const Text('Not Found'),
            description: const Text('Quotation details could not be loaded.'),
          ).show(context);
          context.go(AppRoutePaths.quotations);
          return;
        }

        final record = QuotationRecord.fromDoc(doc);
        if (record.createdBy != authUser.uid) {
          if (!mounted) return;
          CherryToast.error(
            title: const Text('Access Denied'),
            description: const Text(
              'You do not have access to edit this record.',
            ),
          ).show(context);
          context.go(AppRoutePaths.quotations);
          return;
        }

        if (!record.canEdit) {
          if (!mounted) return;
          CherryToast.warning(
            title: const Text('Edit Restricted'),
            description: const Text(
              'This quotation is locked. It can be edited only after revert.',
            ),
          ).show(context);
          context.go(AppRoutePaths.quotationViewPath(record.id));
          return;
        }

        for (final draft in _itemDrafts) {
          draft.dispose();
        }
        _itemDrafts.clear();

        if (record.items.isEmpty) {
          _itemDrafts.add(_QuotationLineItemDraft());
        } else {
          for (final item in record.items) {
            _itemDrafts.add(_QuotationLineItemDraft.fromLineItem(item));
          }
        }

        QuotationPartyOption? selectedParty;
        for (final party in parties) {
          if (party.id == record.party.id && party.type == record.party.type) {
            selectedParty = party;
            break;
          }
        }

        setState(() {
          _loadedRecord = record;
          _parties = parties;
          _selectedParty = selectedParty;
          _quotationDate = record.quotationDate;
          _validTillDate = record.validTillDate;
          _quotationNumberController.text = record.quotationNumber;
          _notesController.text = record.notes;
          _termsController.text = record.termsAndConditions;
          _applyPartyDetails(record.party);
        });
      } else {
        final nextNumber = await generateNextQuotationNumber(
          firestore: FirebaseFirestore.instance,
          createdBy: authUser.uid,
          quotationDate: _quotationDate,
          documentPrefix: _quotationPrefixFromProfile(authUser.documentPrefix),
        );

        setState(() {
          _parties = parties;
          _selectedParty = null;
          _partyType = QuotationPartyType.customer;
          _partyVyaparIdController.clear();
          _partyOrganizationController.clear();
          _partyOwnerController.clear();
          _partyEmailController.clear();
          _partyPhoneController.clear();
          _partyGstController.clear();
          _partyGstStateController.clear();
          _notesController.clear();
          _termsController.clear();
          _quotationNumberController.text = nextNumber.quotationNumber;
        });
      }
    } catch (_) {
      if (!mounted) return;
      CherryToast.error(
        title: const Text('Load Failed'),
        description: const Text('Unable to load quotation form data.'),
      ).show(context);
      context.go(AppRoutePaths.quotations);
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingInitialData = false;
        });
      }
    }
  }

  QuotationLineItem _lineItemFromDraft(_QuotationLineItemDraft draft) {
    final quantity = _toPositiveDouble(draft.quantityController.text);
    final amount = _toPositiveDouble(draft.amountController.text);
    final discountValue = _toPositiveDouble(draft.discountController.text);
    final gstPercent = _toPositiveDouble(draft.gstController.text);

    return QuotationLineItem(
      title: draft.titleController.text.trim(),
      description: draft.descriptionController.text.trim(),
      hsnCode: draft.hsnController.text.trim(),
      quantity: quantity,
      unit: draft.unit,
      amount: amount,
      discountType: draft.discountType,
      discountValue: discountValue,
      gstPercent: gstPercent,
    );
  }

  String _quotationPrefixFromProfile(String? prefix) {
    final normalized = (prefix ?? '').trim().toUpperCase();
    if (normalized.isEmpty) return 'Generated';
    return normalized;
  }

  double _toPositiveDouble(String raw) {
    final cleaned = raw.replaceAll(',', '').replaceAll(kRupeeSymbol, '').trim();
    final parsed = double.tryParse(cleaned) ?? 0;
    if (parsed.isNaN || parsed.isInfinite) return 0;
    return parsed < 0 ? 0 : parsed;
  }

  QuotationTotals _totals() {
    final items = _itemDrafts.map(_lineItemFromDraft).toList(growable: false);
    return calculateQuotationTotals(items);
  }

  Future<void> _pickQuotationDate() async {
    final initialDate = _quotationDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (picked == null) return;

    var nextValidTill = _validTillDate;
    if (nextValidTill.isBefore(picked)) {
      nextValidTill = picked;
    }

    setState(() {
      _quotationDate = picked;
      _validTillDate = nextValidTill;
    });

    if (!widget.isEdit) {
      if (!mounted) return;
      final authUser = context.read<AuthViewModel>().currentUser;
      if (authUser == null) return;
      final nextNumber = await generateNextQuotationNumber(
        firestore: FirebaseFirestore.instance,
        createdBy: authUser.uid,
        quotationDate: picked,
        documentPrefix: _quotationPrefixFromProfile(authUser.documentPrefix),
      );
      if (!mounted) return;
      setState(() {
        _quotationNumberController.text = nextNumber.quotationNumber;
      });
    }
  }

  Future<void> _pickValidTillDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _validTillDate,
      firstDate: _quotationDate,
      lastDate: DateTime(2100),
    );

    if (picked == null) return;
    setState(() {
      _validTillDate = picked;
    });
  }

  void _goBack() {
    if (context.canPop()) {
      context.pop();
      return;
    }
    context.go(AppRoutePaths.quotations);
  }

  void _addItemRow() {
    setState(() {
      _itemDrafts.add(_QuotationLineItemDraft());
    });
  }

  void _removeItemRow(int index) {
    if (_itemDrafts.length == 1) {
      CherryToast.warning(
        title: const Text('Minimum Row Required'),
        description: const Text('At least one item row is required.'),
      ).show(context);
      return;
    }

    setState(() {
      _itemDrafts[index].dispose();
      _itemDrafts.removeAt(index);
    });
  }

  bool _validateBeforeSave() {
    if (!_formKey.currentState!.validate()) {
      return false;
    }

    if (_partyOrganizationController.text.trim().isEmpty) {
      CherryToast.error(
        title: const Text('Party Name Required'),
        description: const Text('Enter the party/company name.'),
      ).show(context);
      return false;
    }

    for (var i = 0; i < _itemDrafts.length; i++) {
      final draft = _itemDrafts[i];
      if (draft.titleController.text.trim().isEmpty) {
        CherryToast.error(
          title: const Text('Item Title Required'),
          description: Text('Item title is required for row ${i + 1}.'),
        ).show(context);
        return false;
      }
      if (_toPositiveDouble(draft.quantityController.text) <= 0) {
        CherryToast.error(
          title: const Text('Invalid Quantity'),
          description: Text(
            'Quantity must be greater than zero for row ${i + 1}.',
          ),
        ).show(context);
        return false;
      }
      if (_toPositiveDouble(draft.amountController.text) <= 0) {
        CherryToast.error(
          title: const Text('Invalid Amount'),
          description: Text(
            'Amount must be greater than zero for row ${i + 1}.',
          ),
        ).show(context);
        return false;
      }
    }

    return true;
  }

  Future<void> _saveQuotation() async {
    if (_isSaving) return;

    final authUser = context.read<AuthViewModel>().currentUser;
    if (authUser == null) return;

    if (!_validateBeforeSave()) return;

    final party = QuotationPartyOption(
      id: _selectedParty?.id ?? '',
      type: _partyType,
      vyaparId: _partyVyaparIdController.text.trim().toUpperCase(),
      organizationName: _partyOrganizationController.text.trim(),
      ownerName: _partyOwnerController.text.trim(),
      email: _partyEmailController.text.trim(),
      phone: _partyPhoneController.text.trim(),
      gstNumber: _partyGstController.text.trim().toUpperCase(),
      gstState: _partyGstStateController.text.trim(),
    );

    if (widget.isEdit && (_loadedRecord == null || !_loadedRecord!.canEdit)) {
      CherryToast.warning(
        title: const Text('Edit Restricted'),
        description: const Text(
          'This quotation can no longer be edited unless it is reverted.',
        ),
      ).show(context);
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final items = _itemDrafts.map(_lineItemFromDraft).toList(growable: false);
      final totals = calculateQuotationTotals(items);

      final collection = FirebaseFirestore.instance.collection('quotations');
      late final DocumentReference<Map<String, dynamic>> quotationRef;
      late final QuotationRecord record;

      if (widget.isEdit) {
        final existing = _loadedRecord!;
        quotationRef = collection.doc(existing.id);

        record = existing.copyWith(
          party: party,
          items: items,
          notes: _notesController.text,
          termsAndConditions: _termsController.text,
          quotationDate: _quotationDate,
          validTillDate: _validTillDate,
          validityDays: _validityDays,
          subtotal: totals.subtotal,
          discountTotal: totals.discountTotal,
          gstTotal: totals.gstTotal,
          grandTotal: totals.grandTotal,
          status: QuotationStatus.draft,
          revision: existing.revision + 1,
          recipientUid: null,
          recipientVyaparId: null,
          recipientMessage: null,
          sentAt: null,
          lastResponseAt: null,
          lastResponseMessage: null,
          acceptedAt: null,
          revertedAt: null,
        );

        await quotationRef.set(
          record.toMap(includeServerUpdateTime: true),
          SetOptions(merge: true),
        );

        await appendQuotationRevision(
          quotationRef: quotationRef,
          action: 'edited',
          actorUid: authUser.uid,
          actorVyaparId: authUser.vyaparId,
          snapshot: record.toMap(includeServerUpdateTime: false),
        );
      } else {
        final numberBundle = await generateNextQuotationNumber(
          firestore: FirebaseFirestore.instance,
          createdBy: authUser.uid,
          quotationDate: _quotationDate,
          documentPrefix: _quotationPrefixFromProfile(authUser.documentPrefix),
        );

        quotationRef = collection.doc();

        record = QuotationRecord(
          id: quotationRef.id,
          quotationNumber: numberBundle.quotationNumber,
          numberSequence: numberBundle.sequence,
          financialYear: numberBundle.financialYear,
          createdBy: authUser.uid,
          createdByVyaparId: authUser.vyaparId,
          party: party,
          items: items,
          notes: _notesController.text,
          termsAndConditions: _termsController.text,
          quotationDate: _quotationDate,
          validTillDate: _validTillDate,
          validityDays: _validityDays,
          subtotal: totals.subtotal,
          discountTotal: totals.discountTotal,
          gstTotal: totals.gstTotal,
          grandTotal: totals.grandTotal,
          status: QuotationStatus.draft,
          revision: 1,
          createdAt: null,
          updatedAt: null,
          recipientUid: null,
          recipientVyaparId: null,
          recipientMessage: null,
          sentAt: null,
          lastResponseAt: null,
          lastResponseMessage: null,
          acceptedAt: null,
          revertedAt: null,
        );

        await quotationRef.set(<String, dynamic>{
          ...record.toMap(includeServerUpdateTime: true),
          'createdAt': FieldValue.serverTimestamp(),
        });

        await appendQuotationRevision(
          quotationRef: quotationRef,
          action: 'created',
          actorUid: authUser.uid,
          actorVyaparId: authUser.vyaparId,
          snapshot: record.toMap(includeServerUpdateTime: false),
        );
      }

      if (!mounted) return;
      CherryToast.success(
        title: const Text('Saved'),
        description: const Text('Quotation saved successfully.'),
      ).show(context);
      context.go(AppRoutePaths.quotationViewPath(quotationRef.id));
    } catch (_) {
      if (!mounted) return;
      CherryToast.error(
        title: const Text('Save Failed'),
        description: const Text('Unable to save quotation. Please try again.'),
      ).show(context);
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Widget _headerCell(String label, double width) {
    return SizedBox(
      width: width,
      child: Center(child: Text(label, textAlign: TextAlign.center)),
    );
  }

  Widget _centeredCell({required double width, required Widget child}) {
    return SizedBox(
      width: width,
      child: Align(alignment: Alignment.center, child: child),
    );
  }

  Widget _buildItemTable() {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: DataTable(
              columnSpacing: AppSizes.sm,
              dataRowMinHeight: 96,
              dataRowMaxHeight: 148,
              columns: [
                DataColumn(label: _headerCell('S/N', 28)),
                DataColumn(
                  label: _headerCell('Item (Title + Description)', 520),
                ),
                DataColumn(label: _headerCell('HSN Code', 110)),
                DataColumn(label: _headerCell('Qty / Unit', 96)),
                DataColumn(label: _headerCell('Amount ($_rupeeSymbol)', 112)),
                DataColumn(label: _headerCell('Discount', 146)),
                DataColumn(label: _headerCell('GST %', 70)),
                DataColumn(label: _headerCell('Total ($_rupeeSymbol)', 110)),
                DataColumn(label: _headerCell('Action', 68)),
              ],
              rows: List.generate(_itemDrafts.length, (index) {
                final draft = _itemDrafts[index];
                final lineItem = _lineItemFromDraft(draft);

                return DataRow(
                  cells: [
                    DataCell(
                      _centeredCell(
                        width: 28,
                        child: Text(
                          '${index + 1}',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    DataCell(
                      _centeredCell(
                        width: 520,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            UnicodeShortcutTextField(
                              controller: draft.titleController,
                              hintText: 'Item title',
                              showShortcutHint: false,
                              onChanged: (_) => setState(() {}),
                            ),
                            AppGaps.vXs,
                            UnicodeShortcutTextField(
                              controller: draft.descriptionController,
                              hintText: 'Description',
                              maxLines: 1,
                              showShortcutHint: false,
                              onChanged: (_) => setState(() {}),
                            ),
                          ],
                        ),
                      ),
                    ),
                    DataCell(
                      _centeredCell(
                        width: 110,
                        child: AppTextField(
                          controller: draft.hsnController,
                          hintText: 'HSN',
                          textAlign: TextAlign.center,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ),
                    DataCell(
                      _centeredCell(
                        width: 96,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppTextField(
                              controller: draft.quantityController,
                              hintText: 'Qty',
                              textAlign: TextAlign.center,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              onChanged: (_) => setState(() {}),
                            ),
                            AppGaps.vXs,
                            DropdownButtonFormField<String>(
                              key: ValueKey<String>(
                                'unit-type-$index-${draft.unit}',
                              ),
                              isExpanded: true,
                              initialValue: draft.unit,
                              items: _unitOptions
                                  .map(
                                    (unit) => DropdownMenuItem<String>(
                                      value: unit,
                                      child: Text(
                                        unit,
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  )
                                  .toList(growable: false),
                              onChanged: (value) {
                                if (value == null) return;
                                setState(() {
                                  draft.unit = value;
                                });
                              },
                              decoration: const InputDecoration(
                                hintText: 'Unit',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    DataCell(
                      _centeredCell(
                        width: 112,
                        child: AppTextField(
                          controller: draft.amountController,
                          hintText: 'Amount',
                          textAlign: TextAlign.center,
                          prefixText: '$_rupeeSymbol ',
                          inputFormatters: const [
                            _IndianCurrencyTextInputFormatter(),
                          ],
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ),
                    DataCell(
                      _centeredCell(
                        width: 146,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppTextField(
                              controller: draft.discountController,
                              hintText: 'Value',
                              textAlign: TextAlign.center,
                              prefixText:
                                  draft.discountType ==
                                      QuotationDiscountType.rupees
                                  ? '$_rupeeSymbol '
                                  : null,
                              inputFormatters: const [
                                _IndianCurrencyTextInputFormatter(),
                              ],
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              onChanged: (_) => setState(() {}),
                            ),
                            AppGaps.vXs,
                            SizedBox(
                              width: double.infinity,
                              height: AppSizes.buttonHeightSm,
                              child: ToggleButtons(
                                borderRadius: BorderRadius.circular(
                                  AppSizes.radiusSm,
                                ),
                                constraints: const BoxConstraints(
                                  minHeight: AppSizes.buttonHeightSm,
                                  minWidth: 52,
                                ),
                                isSelected: [
                                  draft.discountType ==
                                      QuotationDiscountType.rupees,
                                  draft.discountType ==
                                      QuotationDiscountType.percentage,
                                ],
                                onPressed: (selectedIndex) {
                                  setState(() {
                                    draft.discountType = selectedIndex == 0
                                        ? QuotationDiscountType.rupees
                                        : QuotationDiscountType.percentage;
                                  });
                                },
                                children: const [Text(kRupeeSymbol), Text('%')],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    DataCell(
                      _centeredCell(
                        width: 70,
                        child: AppTextField(
                          controller: draft.gstController,
                          hintText: 'GST %',
                          textAlign: TextAlign.center,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ),
                    DataCell(
                      _centeredCell(
                        width: 110,
                        child: Text(
                          formatCurrency(lineItem.totalAmount),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    DataCell(
                      _centeredCell(
                        width: 68,
                        child: IconButton(
                          tooltip: 'Delete row',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _removeItemRow(index),
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ),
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

    if (_isLoadingInitialData) {
      return ListView(
        padding: AppInsets.screen,
        children: const [Center(child: CircularProgressIndicator())],
      );
    }

    final totals = _totals();
    final selectedParty = _selectedParty;
    final title = widget.isEdit ? 'Edit Quotation' : 'Create Quotation';

    return Form(
      key: _formKey,
      child: ListView(
        padding: AppInsets.screen,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _goBack,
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
                      title,
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                    ),
                    AppGaps.vXs,
                    Text(
                      'Generate and manage detailed quotations with revision tracking.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              AppGaps.hMd,
              SizedBox(
                height: AppSizes.buttonHeightLg,
                child: ElevatedButton.icon(
                  onPressed: _isSaving ? null : _saveQuotation,
                  icon: _isSaving
                      ? const SizedBox(
                          width: AppSizes.iconSm,
                          height: AppSizes.iconSm,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: const Text('Save Quotation'),
                ),
              ),
            ],
          ),
          AppGaps.vLg,
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quotation Details',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                AppGaps.vMd,
                LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxWidth < 860;

                    final fields = [
                      AppTextField(
                        controller: _quotationNumberController,
                        labelText: 'Quotation Number',
                        readOnly: true,
                      ),
                      DropdownButtonFormField<QuotationPartyOption?>(
                        key: ValueKey<String>(
                          'party-select-${selectedParty?.id ?? 'manual'}-${selectedParty?.type.name ?? 'none'}',
                        ),
                        isExpanded: true,
                        initialValue: selectedParty,
                        decoration: const InputDecoration(
                          labelText: 'Select Saved Party (Optional)',
                        ),
                        items: [
                          const DropdownMenuItem<QuotationPartyOption?>(
                            value: null,
                            child: Text('Manual Entry'),
                          ),
                          ..._parties.map(
                            (party) => DropdownMenuItem<QuotationPartyOption?>(
                              value: party,
                              child: Text(
                                '${party.organizationName} (${party.typeLabel}) - ${party.vyaparId}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: _onSelectedPartyChanged,
                      ),
                      _DateField(
                        key: ValueKey<String>(
                          'quotation-date-${_quotationDate.toIso8601String()}',
                        ),
                        label: 'Quotation Date',
                        value: formatIndianDate(_quotationDate),
                        onTap: _pickQuotationDate,
                      ),
                      _DateField(
                        key: ValueKey<String>(
                          'valid-till-${_validTillDate.toIso8601String()}',
                        ),
                        label: 'Valid Till',
                        value: formatIndianDate(_validTillDate),
                        onTap: _pickValidTillDate,
                      ),
                      TextFormField(
                        key: ValueKey<int>(_validityDays),
                        initialValue: _validityDays.toString(),
                        readOnly: true,
                        decoration: const InputDecoration(
                          labelText: 'Validity (Days)',
                        ),
                      ),
                    ];

                    if (compact) {
                      return Column(
                        children: [
                          ...fields.map(
                            (field) => Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSizes.md,
                              ),
                              child: field,
                            ),
                          ),
                        ],
                      );
                    }

                    return Wrap(
                      spacing: AppSizes.md,
                      runSpacing: AppSizes.md,
                      children: fields
                          .map(
                            (field) => SizedBox(
                              width: (constraints.maxWidth - AppSizes.md) / 2,
                              child: field,
                            ),
                          )
                          .toList(growable: false),
                    );
                  },
                ),
                AppGaps.vMd,
                Text(
                  'Party Details',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                AppGaps.vXs,
                Text(
                  'Selecting a saved party auto-fills these fields. You can still edit them manually.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                AppGaps.vMd,
                LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final columns = width >= 1260
                        ? 4
                        : width >= 920
                        ? 3
                        : width >= 560
                        ? 2
                        : 1;
                    final gap = AppSizes.md;
                    final itemWidth = (width - (columns - 1) * gap) / columns;

                    final partyFields = <Widget>[
                      DropdownButtonFormField<QuotationPartyType>(
                        key: ValueKey<String>('party-type-${_partyType.name}'),
                        initialValue: _partyType,
                        decoration: const InputDecoration(
                          labelText: 'Party Type',
                        ),
                        items: QuotationPartyType.values
                            .map(
                              (type) => DropdownMenuItem<QuotationPartyType>(
                                value: type,
                                child: Text(
                                  type == QuotationPartyType.customer
                                      ? 'Customer'
                                      : 'Vendor',
                                ),
                              ),
                            )
                            .toList(growable: false),
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() {
                            _partyType = value;
                          });
                        },
                      ),
                      AppTextField(
                        controller: _partyVyaparIdController,
                        labelText: 'Party Vyapar ID',
                        onChanged: (value) {
                          final upper = value.toUpperCase();
                          if (upper == value) return;
                          _partyVyaparIdController.value = TextEditingValue(
                            text: upper,
                            selection: TextSelection.collapsed(
                              offset: upper.length,
                            ),
                          );
                        },
                      ),
                      AppTextField(
                        controller: _partyOrganizationController,
                        labelText: 'Company Name',
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Company name is required';
                          }
                          return null;
                        },
                      ),
                      AppTextField(
                        controller: _partyOwnerController,
                        labelText: 'Owner Name',
                      ),
                      AppTextField(
                        controller: _partyEmailController,
                        labelText: 'Email',
                        keyboardType: TextInputType.emailAddress,
                        validator: (value) {
                          final email = (value ?? '').trim();
                          if (email.isEmpty) return null;
                          if (!RegExp(
                            r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                          ).hasMatch(email)) {
                            return 'Enter a valid email';
                          }
                          return null;
                        },
                      ),
                      AppTextField(
                        controller: _partyPhoneController,
                        labelText: 'Phone',
                        keyboardType: TextInputType.phone,
                        validator: (value) {
                          final phone = (value ?? '').trim();
                          if (phone.isEmpty) return null;
                          if (!RegExp(r'^\+?[0-9]{10,13}$').hasMatch(phone)) {
                            return 'Enter a valid phone number';
                          }
                          return null;
                        },
                      ),
                      AppTextField(
                        controller: _partyGstController,
                        labelText: 'GST Number',
                        onChanged: (value) {
                          final upper = value.toUpperCase();
                          if (upper == value) return;
                          _partyGstController.value = TextEditingValue(
                            text: upper,
                            selection: TextSelection.collapsed(
                              offset: upper.length,
                            ),
                          );
                        },
                      ),
                      AppTextField(
                        controller: _partyGstStateController,
                        labelText: 'GST State',
                      ),
                    ];

                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: partyFields
                          .map(
                            (field) => SizedBox(width: itemWidth, child: field),
                          )
                          .toList(growable: false),
                    );
                  },
                ),
              ],
            ),
          ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Quotation Items',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    OutlinedButton.icon(
                      onPressed: _addItemRow,
                      icon: const Icon(Icons.add_outlined),
                      label: const Text('Add Row'),
                    ),
                  ],
                ),
                AppGaps.vSm,
                Text(
                  'Use Ctrl+B for bold, Ctrl+I for italic and Ctrl+U for underline in item title/description.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                AppGaps.vMd,
                _buildItemTable(),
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
                  value: formatCurrency(totals.subtotal),
                ),
                _TotalRow(
                  label: 'Total Discount',
                  value: formatCurrency(totals.discountTotal),
                ),
                _TotalRow(
                  label: 'Total GST',
                  value: formatCurrency(totals.gstTotal),
                ),
                const Divider(),
                _TotalRow(
                  label: 'Grand Total',
                  value: formatCurrency(totals.grandTotal),
                  isStrong: true,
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
                  'Additional Details',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                AppGaps.vSm,
                Text(
                  'Add notes and terms with bullets/numbering. Tab adds indentation inside these fields.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                AppGaps.vMd,
                StructuredTextEditor(
                  controller: _notesController,
                  labelText: 'Notes',
                  hintText: 'Add quotation notes',
                  minLines: 4,
                  maxLines: 8,
                ),
                AppGaps.vMd,
                StructuredTextEditor(
                  controller: _termsController,
                  labelText: 'Terms & Conditions',
                  hintText: 'Add terms and conditions',
                  minLines: 6,
                  maxLines: 12,
                ),
              ],
            ),
          ),
          AppGaps.vXxl,
        ],
      ),
    );
  }
}

class _QuotationLineItemDraft {
  _QuotationLineItemDraft()
    : titleController = TextEditingController(),
      descriptionController = TextEditingController(),
      hsnController = TextEditingController(),
      quantityController = TextEditingController(text: '1'),
      amountController = TextEditingController(),
      discountController = TextEditingController(text: '0'),
      gstController = TextEditingController(text: '18');

  _QuotationLineItemDraft.fromLineItem(QuotationLineItem item)
    : titleController = TextEditingController(text: item.title),
      descriptionController = TextEditingController(text: item.description),
      hsnController = TextEditingController(text: item.hsnCode),
      quantityController = TextEditingController(
        text: item.quantity.toString(),
      ),
      amountController = TextEditingController(text: item.amount.toString()),
      discountController = TextEditingController(
        text: item.discountValue.toString(),
      ),
      gstController = TextEditingController(text: item.gstPercent.toString()),
      discountType = item.discountType,
      unit = item.unit;

  final TextEditingController titleController;
  final TextEditingController descriptionController;
  final TextEditingController hsnController;
  final TextEditingController quantityController;
  final TextEditingController amountController;
  final TextEditingController discountController;
  final TextEditingController gstController;

  QuotationDiscountType discountType = QuotationDiscountType.rupees;
  String unit = 'Nos';

  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    hsnController.dispose();
    quantityController.dispose();
    amountController.dispose();
    discountController.dispose();
    gstController.dispose();
  }
}

class _IndianCurrencyTextInputFormatter extends TextInputFormatter {
  const _IndianCurrencyTextInputFormatter();

  static const int _decimalRange = 2;

  static final RegExp _numberPattern = RegExp(r'^\d*\.?\d*$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final raw = newValue.text.replaceAll(',', '').trim();
    if (raw.isEmpty) {
      return const TextEditingValue();
    }

    if (!_numberPattern.hasMatch(raw)) {
      return oldValue;
    }

    final parts = raw.split('.');
    if (parts.length > 2) {
      return oldValue;
    }
    if (parts.length == 2 && parts[1].length > _decimalRange) {
      return oldValue;
    }

    var integerPart = parts.first;
    final hasDecimal = parts.length == 2;
    final decimalPart = hasDecimal ? parts[1] : '';

    if (integerPart.isEmpty) {
      integerPart = '0';
    }
    integerPart = integerPart.replaceFirst(RegExp(r'^0+(?=\d)'), '');

    final formattedInteger = _formatIndianInteger(integerPart);
    final formattedText = hasDecimal
        ? '$formattedInteger.$decimalPart'
        : formattedInteger;

    return TextEditingValue(
      text: formattedText,
      selection: TextSelection.collapsed(offset: formattedText.length),
    );
  }

  String _formatIndianInteger(String digits) {
    if (digits.length <= 3) return digits;

    final lastThree = digits.substring(digits.length - 3);
    var prefix = digits.substring(0, digits.length - 3);
    final groups = <String>[];

    while (prefix.length > 2) {
      groups.insert(0, prefix.substring(prefix.length - 2));
      prefix = prefix.substring(0, prefix.length - 2);
    }

    if (prefix.isNotEmpty) {
      groups.insert(0, prefix);
    }

    return '${groups.join(',')},$lastThree';
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      initialValue: value,
      readOnly: true,
      onTap: onTap,
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: const Icon(Icons.calendar_today_outlined),
      ),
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
    final textStyle = isStrong
        ? Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)
        : Theme.of(context).textTheme.bodyLarge;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSizes.xs),
      child: Row(
        children: [
          Expanded(child: Text(label, style: textStyle)),
          Text(value, style: textStyle),
        ],
      ),
    );
  }
}
