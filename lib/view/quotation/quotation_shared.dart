import 'package:cloud_firestore/cloud_firestore.dart';

enum QuotationDiscountType { rupees, percentage }

enum QuotationStatus { draft, sent, reverted, accepted }

enum QuotationPartyType { customer, vendor }

const String kRupeeSymbol = '\u20B9';

class QuotationPartyOption {
  const QuotationPartyOption({
    required this.id,
    required this.type,
    required this.vyaparId,
    required this.organizationName,
    required this.ownerName,
    required this.email,
    required this.phone,
    required this.gstNumber,
    required this.gstState,
  });

  final String id;
  final QuotationPartyType type;
  final String vyaparId;
  final String organizationName;
  final String ownerName;
  final String email;
  final String phone;
  final String gstNumber;
  final String gstState;

  String get displayName => '$organizationName ($vyaparId)';

  String get typeLabel =>
      type == QuotationPartyType.customer ? 'Customer' : 'Vendor';

  factory QuotationPartyOption.fromMap({
    required String id,
    required QuotationPartyType type,
    required Map<String, dynamic> map,
  }) {
    return QuotationPartyOption(
      id: id,
      type: type,
      vyaparId: (map['vyaparId'] ?? '').toString().trim(),
      organizationName: (map['organizationName'] ?? '').toString().trim(),
      ownerName: (map['ownerName'] ?? '').toString().trim(),
      email: (map['email'] ?? '').toString().trim(),
      phone: (map['phone'] ?? '').toString().trim(),
      gstNumber: (map['gstNumber'] ?? '').toString().trim(),
      gstState: (map['gstState'] ?? '').toString().trim(),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'type': type.name,
      'vyaparId': vyaparId,
      'organizationName': organizationName,
      'ownerName': ownerName,
      'email': email,
      'phone': phone,
      'gstNumber': gstNumber,
      'gstState': gstState,
    };
  }
}

class QuotationLineItem {
  const QuotationLineItem({
    required this.title,
    required this.description,
    required this.hsnCode,
    required this.quantity,
    required this.unit,
    required this.amount,
    required this.discountType,
    required this.discountValue,
    required this.gstPercent,
  });

  final String title;
  final String description;
  final String hsnCode;
  final double quantity;
  final String unit;
  final double amount;
  final QuotationDiscountType discountType;
  final double discountValue;
  final double gstPercent;

  double get lineAmount => quantity * amount;

  double get discountAmount {
    if (discountType == QuotationDiscountType.rupees) {
      return discountValue.clamp(0, lineAmount).toDouble();
    }
    final percentage = discountValue.clamp(0, 100).toDouble();
    return lineAmount * (percentage / 100);
  }

  double get taxableAmount => (lineAmount - discountAmount).clamp(0, double.infinity);

  double get gstAmount => taxableAmount * (gstPercent.clamp(0, 100) / 100);

  double get totalAmount => taxableAmount + gstAmount;

  factory QuotationLineItem.fromMap(Map<String, dynamic> map) {
    return QuotationLineItem(
      title: (map['title'] ?? '').toString().trim(),
      description: (map['description'] ?? '').toString().trim(),
      hsnCode: (map['hsnCode'] ?? '').toString().trim(),
      quantity: _asDouble(map['quantity']),
      unit: (map['unit'] ?? 'Nos').toString().trim(),
      amount: _asDouble(map['amount']),
      discountType: quotationDiscountTypeFromName(
        (map['discountType'] ?? '').toString().trim(),
      ),
      discountValue: _asDouble(map['discountValue']),
      gstPercent: _asDouble(map['gstPercent']),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'title': title,
      'description': description,
      'hsnCode': hsnCode,
      'quantity': quantity,
      'unit': unit,
      'amount': amount,
      'discountType': discountType.name,
      'discountValue': discountValue,
      'gstPercent': gstPercent,
      'lineAmount': lineAmount,
      'discountAmount': discountAmount,
      'taxableAmount': taxableAmount,
      'gstAmount': gstAmount,
      'totalAmount': totalAmount,
    };
  }
}

class QuotationRecord {
  const QuotationRecord({
    required this.id,
    required this.quotationNumber,
    required this.numberSequence,
    required this.financialYear,
    required this.createdBy,
    required this.createdByVyaparId,
    required this.party,
    required this.items,
    required this.notes,
    required this.termsAndConditions,
    required this.quotationDate,
    required this.validTillDate,
    required this.validityDays,
    required this.subtotal,
    required this.discountTotal,
    required this.gstTotal,
    required this.grandTotal,
    required this.status,
    required this.revision,
    required this.createdAt,
    required this.updatedAt,
    required this.recipientUid,
    required this.recipientVyaparId,
    required this.recipientMessage,
    required this.sentAt,
    required this.lastResponseAt,
    required this.lastResponseMessage,
    required this.acceptedAt,
    required this.revertedAt,
  });

  final String id;
  final String quotationNumber;
  final int numberSequence;
  final String financialYear;
  final String createdBy;
  final String createdByVyaparId;
  final QuotationPartyOption party;
  final List<QuotationLineItem> items;
  final String notes;
  final String termsAndConditions;
  final DateTime quotationDate;
  final DateTime validTillDate;
  final int validityDays;
  final double subtotal;
  final double discountTotal;
  final double gstTotal;
  final double grandTotal;
  final QuotationStatus status;
  final int revision;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? recipientUid;
  final String? recipientVyaparId;
  final String? recipientMessage;
  final DateTime? sentAt;
  final DateTime? lastResponseAt;
  final String? lastResponseMessage;
  final DateTime? acceptedAt;
  final DateTime? revertedAt;

  bool get isLockedForEdit =>
      status == QuotationStatus.sent || status == QuotationStatus.accepted;

  bool get canEdit =>
      status == QuotationStatus.draft || status == QuotationStatus.reverted;

  factory QuotationRecord.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final map = doc.data() ?? <String, dynamic>{};
    final items = ((map['items'] as List<dynamic>? ?? const <dynamic>[]))
        .whereType<Map<String, dynamic>>()
        .map(QuotationLineItem.fromMap)
        .toList(growable: false);

    final quotationDate = _asDateTime(map['quotationDate']) ?? DateTime.now();
    final validTillDate = _asDateTime(map['validTillDate']) ?? quotationDate;

    final partyMap = (map['party'] as Map<String, dynamic>? ?? <String, dynamic>{});
    final partyTypeName = (partyMap['type'] ?? 'customer').toString().trim();
    final partyType = partyTypeName == QuotationPartyType.vendor.name
        ? QuotationPartyType.vendor
        : QuotationPartyType.customer;

    return QuotationRecord(
      id: doc.id,
      quotationNumber: (map['quotationNumber'] ?? '').toString().trim(),
      numberSequence: _asInt(map['numberSequence']),
      financialYear: (map['financialYear'] ?? '').toString().trim(),
      createdBy: (map['createdBy'] ?? '').toString().trim(),
      createdByVyaparId: (map['createdByVyaparId'] ?? '').toString().trim(),
      party: QuotationPartyOption.fromMap(
        id: (partyMap['id'] ?? '').toString().trim(),
        type: partyType,
        map: partyMap,
      ),
      items: items,
      notes: (map['notes'] ?? '').toString(),
      termsAndConditions: (map['termsAndConditions'] ?? '').toString(),
      quotationDate: quotationDate,
      validTillDate: validTillDate,
      validityDays: _asInt(map['validityDays']),
      subtotal: _asDouble(map['subtotal']),
      discountTotal: _asDouble(map['discountTotal']),
      gstTotal: _asDouble(map['gstTotal']),
      grandTotal: _asDouble(map['grandTotal']),
      status: quotationStatusFromName((map['status'] ?? '').toString().trim()),
      revision: _asInt(map['revision']),
      createdAt: _asDateTime(map['createdAt']),
      updatedAt: _asDateTime(map['updatedAt']),
      recipientUid: _nullableString(map['recipientUid']),
      recipientVyaparId: _nullableString(map['recipientVyaparId']),
      recipientMessage: _nullableString(map['recipientMessage']),
      sentAt: _asDateTime(map['sentAt']),
      lastResponseAt: _asDateTime(map['lastResponseAt']),
      lastResponseMessage: _nullableString(map['lastResponseMessage']),
      acceptedAt: _asDateTime(map['acceptedAt']),
      revertedAt: _asDateTime(map['revertedAt']),
    );
  }

  Map<String, dynamic> toMap({required bool includeServerUpdateTime}) {
    return <String, dynamic>{
      'quotationNumber': quotationNumber,
      'numberSequence': numberSequence,
      'financialYear': financialYear,
      'createdBy': createdBy,
      'createdByVyaparId': createdByVyaparId,
      'party': party.toMap(),
      'items': items.map((item) => item.toMap()).toList(growable: false),
      'notes': notes,
      'termsAndConditions': termsAndConditions,
      'quotationDate': Timestamp.fromDate(quotationDate),
      'validTillDate': Timestamp.fromDate(validTillDate),
      'validityDays': validityDays,
      'subtotal': subtotal,
      'discountTotal': discountTotal,
      'gstTotal': gstTotal,
      'grandTotal': grandTotal,
      'status': status.name,
      'revision': revision,
      'recipientUid': recipientUid,
      'recipientVyaparId': recipientVyaparId,
      'recipientMessage': recipientMessage,
      'sentAt': sentAt == null ? null : Timestamp.fromDate(sentAt!),
      'lastResponseAt': lastResponseAt == null
          ? null
          : Timestamp.fromDate(lastResponseAt!),
      'lastResponseMessage': lastResponseMessage,
      'acceptedAt': acceptedAt == null ? null : Timestamp.fromDate(acceptedAt!),
      'revertedAt': revertedAt == null ? null : Timestamp.fromDate(revertedAt!),
      if (includeServerUpdateTime) 'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  QuotationRecord copyWith({
    String? id,
    String? quotationNumber,
    int? numberSequence,
    String? financialYear,
    String? createdBy,
    String? createdByVyaparId,
    QuotationPartyOption? party,
    List<QuotationLineItem>? items,
    String? notes,
    String? termsAndConditions,
    DateTime? quotationDate,
    DateTime? validTillDate,
    int? validityDays,
    double? subtotal,
    double? discountTotal,
    double? gstTotal,
    double? grandTotal,
    QuotationStatus? status,
    int? revision,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? recipientUid,
    String? recipientVyaparId,
    String? recipientMessage,
    DateTime? sentAt,
    DateTime? lastResponseAt,
    String? lastResponseMessage,
    DateTime? acceptedAt,
    DateTime? revertedAt,
  }) {
    return QuotationRecord(
      id: id ?? this.id,
      quotationNumber: quotationNumber ?? this.quotationNumber,
      numberSequence: numberSequence ?? this.numberSequence,
      financialYear: financialYear ?? this.financialYear,
      createdBy: createdBy ?? this.createdBy,
      createdByVyaparId: createdByVyaparId ?? this.createdByVyaparId,
      party: party ?? this.party,
      items: items ?? this.items,
      notes: notes ?? this.notes,
      termsAndConditions: termsAndConditions ?? this.termsAndConditions,
      quotationDate: quotationDate ?? this.quotationDate,
      validTillDate: validTillDate ?? this.validTillDate,
      validityDays: validityDays ?? this.validityDays,
      subtotal: subtotal ?? this.subtotal,
      discountTotal: discountTotal ?? this.discountTotal,
      gstTotal: gstTotal ?? this.gstTotal,
      grandTotal: grandTotal ?? this.grandTotal,
      status: status ?? this.status,
      revision: revision ?? this.revision,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      recipientUid: recipientUid ?? this.recipientUid,
      recipientVyaparId: recipientVyaparId ?? this.recipientVyaparId,
      recipientMessage: recipientMessage ?? this.recipientMessage,
      sentAt: sentAt ?? this.sentAt,
      lastResponseAt: lastResponseAt ?? this.lastResponseAt,
      lastResponseMessage: lastResponseMessage ?? this.lastResponseMessage,
      acceptedAt: acceptedAt ?? this.acceptedAt,
      revertedAt: revertedAt ?? this.revertedAt,
    );
  }
}

class QuotationTotals {
  const QuotationTotals({
    required this.subtotal,
    required this.discountTotal,
    required this.gstTotal,
    required this.grandTotal,
  });

  final double subtotal;
  final double discountTotal;
  final double gstTotal;
  final double grandTotal;
}

class QuotationNumberBundle {
  const QuotationNumberBundle({
    required this.quotationNumber,
    required this.financialYear,
    required this.sequence,
  });

  final String quotationNumber;
  final String financialYear;
  final int sequence;
}

extension QuotationDiscountTypeX on QuotationDiscountType {
  String get label =>
      this == QuotationDiscountType.rupees
      ? '$kRupeeSymbol (Rupees)'
      : '% (Percentage)';

  String get shortLabel =>
      this == QuotationDiscountType.rupees ? kRupeeSymbol : '%';
}

extension QuotationStatusX on QuotationStatus {
  String get label {
    switch (this) {
      case QuotationStatus.draft:
        return 'Draft';
      case QuotationStatus.sent:
        return 'Sent';
      case QuotationStatus.reverted:
        return 'Reverted';
      case QuotationStatus.accepted:
        return 'Accepted';
    }
  }
}

QuotationDiscountType quotationDiscountTypeFromName(String raw) {
  if (raw == QuotationDiscountType.percentage.name) {
    return QuotationDiscountType.percentage;
  }
  return QuotationDiscountType.rupees;
}

QuotationStatus quotationStatusFromName(String raw) {
  if (raw == QuotationStatus.sent.name) {
    return QuotationStatus.sent;
  }
  if (raw == QuotationStatus.reverted.name) {
    return QuotationStatus.reverted;
  }
  if (raw == QuotationStatus.accepted.name) {
    return QuotationStatus.accepted;
  }
  return QuotationStatus.draft;
}

DateTime? _asDateTime(dynamic value) {
  if (value is Timestamp) {
    return value.toDate();
  }
  if (value is DateTime) {
    return value;
  }
  return null;
}

String? _nullableString(dynamic value) {
  final normalized = (value ?? '').toString().trim();
  if (normalized.isEmpty) return null;
  return normalized;
}

double _asDouble(dynamic value) {
  if (value is num) {
    return value.toDouble();
  }
  return double.tryParse((value ?? '').toString()) ?? 0;
}

int _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse((value ?? '').toString()) ?? 0;
}

String quotationFinancialYear(DateTime date) {
  final startYear = date.month >= 4 ? date.year : date.year - 1;
  final endYear = (startYear + 1) % 100;
  return '$startYear-${endYear.toString().padLeft(2, '0')}';
}

String createQuotationNumber({
  required String documentPrefix,
  required String financialYear,
  required int sequence,
}) {
  final prefix = documentPrefix.trim().isEmpty
      ? 'Generated'
      : documentPrefix.trim().toUpperCase();
  return '$prefix/QTN/$financialYear/${sequence.toString().padLeft(3, '0')}';
}

Future<QuotationNumberBundle> generateNextQuotationNumber({
  required FirebaseFirestore firestore,
  required String createdBy,
  required DateTime quotationDate,
  required String documentPrefix,
}) async {
  final financialYear = quotationFinancialYear(quotationDate);
  final existing = await firestore
      .collection('quotations')
      .where('createdBy', isEqualTo: createdBy)
      .get();

  var maxSequence = 0;
  for (final doc in existing.docs) {
    final map = doc.data();
    if ((map['financialYear'] ?? '').toString().trim() != financialYear) {
      continue;
    }
    final nextValue = _asInt(map['numberSequence']);
    if (nextValue > maxSequence) {
      maxSequence = nextValue;
    }
  }

  final sequence = maxSequence + 1;
  return QuotationNumberBundle(
    quotationNumber: createQuotationNumber(
      documentPrefix: documentPrefix,
      financialYear: financialYear,
      sequence: sequence,
    ),
    financialYear: financialYear,
    sequence: sequence,
  );
}

QuotationTotals calculateQuotationTotals(List<QuotationLineItem> items) {
  var subtotal = 0.0;
  var discountTotal = 0.0;
  var gstTotal = 0.0;
  var grandTotal = 0.0;

  for (final item in items) {
    subtotal += item.lineAmount;
    discountTotal += item.discountAmount;
    gstTotal += item.gstAmount;
    grandTotal += item.totalAmount;
  }

  return QuotationTotals(
    subtotal: subtotal,
    discountTotal: discountTotal,
    gstTotal: gstTotal,
    grandTotal: grandTotal,
  );
}

String formatIndianDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  final year = date.year.toString();
  return '$day/$month/$year';
}

String formatCurrency(double value) {
  final negative = value < 0;
  final normalized = value.abs().toStringAsFixed(2);
  final pieces = normalized.split('.');
  final integerPart = pieces[0];
  final decimalPart = pieces.length > 1 ? pieces[1] : '00';
  final groupedInteger = _formatIndianInteger(integerPart);
  final sign = negative ? '-' : '';
  return '$sign$kRupeeSymbol$groupedInteger.$decimalPart';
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

Future<void> appendQuotationRevision({
  required DocumentReference<Map<String, dynamic>> quotationRef,
  required String action,
  required String actorUid,
  required String actorVyaparId,
  String? note,
  Map<String, dynamic>? snapshot,
}) async {
  await quotationRef.collection('revisions').add(<String, dynamic>{
    'action': action,
    'actorUid': actorUid,
    'actorVyaparId': actorVyaparId,
    'note': (note ?? '').trim(),
    'snapshot': snapshot,
    'createdAt': FieldValue.serverTimestamp(),
  });
}

Future<List<QuotationPartyOption>> fetchQuotationParties({
  required FirebaseFirestore firestore,
  required String createdBy,
}) async {
  final responses = await Future.wait([
    firestore
        .collection('customers')
        .where('createdBy', isEqualTo: createdBy)
        .get(),
    firestore
        .collection('vendors')
        .where('createdBy', isEqualTo: createdBy)
        .get(),
  ]);

  final options = <QuotationPartyOption>[];

  for (final doc in responses[0].docs) {
    options.add(
      QuotationPartyOption.fromMap(
        id: doc.id,
        type: QuotationPartyType.customer,
        map: doc.data(),
      ),
    );
  }
  for (final doc in responses[1].docs) {
    options.add(
      QuotationPartyOption.fromMap(
        id: doc.id,
        type: QuotationPartyType.vendor,
        map: doc.data(),
      ),
    );
  }

  options.sort(
    (a, b) => a.organizationName.toLowerCase().compareTo(
      b.organizationName.toLowerCase(),
    ),
  );

  return options;
}
