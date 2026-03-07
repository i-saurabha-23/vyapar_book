import 'dart:math';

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

enum _OwnQuotationAction { view, edit }

enum _ReceivedQuotationAction { view }

enum _QuotationTab { created, received }

class QuotationListScreen extends StatefulWidget {
  const QuotationListScreen({super.key});

  @override
  State<QuotationListScreen> createState() => _QuotationListScreenState();
}

class _QuotationListScreenState extends State<QuotationListScreen> {
  _QuotationTab _activeTab = _QuotationTab.created;
  static const int _rowsPerPage = 8;

  final TextEditingController _createdSearchController =
      TextEditingController();
  final TextEditingController _receivedSearchController =
      TextEditingController();

  String _createdSearchQuery = '';
  String _receivedSearchQuery = '';
  int _createdPage = 0;
  int _receivedPage = 0;
  String? _streamUserId;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _createdQuotationsStream;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _receivedQuotationsStream;

  @override
  void dispose() {
    _createdSearchController.dispose();
    _receivedSearchController.dispose();
    super.dispose();
  }

  void _ensureQuotationStreams(String userId) {
    if (_streamUserId == userId &&
        _createdQuotationsStream != null &&
        _receivedQuotationsStream != null) {
      return;
    }

    _streamUserId = userId;
    _createdQuotationsStream = FirebaseFirestore.instance
        .collection('quotations')
        .where('createdBy', isEqualTo: userId)
        .snapshots();
    _receivedQuotationsStream = FirebaseFirestore.instance
        .collection('quotations')
        .where('recipientUid', isEqualTo: userId)
        .snapshots();
  }

  void _onOwnActionSelected(
    _OwnQuotationAction action,
    QuotationRecord record,
  ) {
    if (action == _OwnQuotationAction.view) {
      context.go(AppRoutePaths.quotationViewPath(record.id));
      return;
    }

    if (!record.canEdit) {
      CherryToast.warning(
        title: const Text('Edit Restricted'),
        description: const Text(
          'This quotation is locked. Edit is allowed only in Draft/Reverted state.',
        ),
      ).show(context);
      return;
    }

    context.go(AppRoutePaths.quotationEditPath(record.id));
  }

  void _onReceivedActionSelected(
    _ReceivedQuotationAction action,
    QuotationRecord record,
  ) {
    if (action == _ReceivedQuotationAction.view) {
      context.go(AppRoutePaths.quotationReceivedViewPath(record.id));
    }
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
        horizontal: AppSizes.sm,
        vertical: AppSizes.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppSizes.radiusPill),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }

  String _normalizeSearch(String value) => value.trim().toLowerCase();

  int _safeCurrentPage({required int requestedPage, required int totalRows}) {
    if (totalRows <= 0) return 0;
    final maxPage = (totalRows - 1) ~/ _rowsPerPage;
    return requestedPage.clamp(0, maxPage).toInt();
  }

  List<T> _pageRows<T>({required List<T> rows, required int currentPage}) {
    if (rows.isEmpty) return <T>[];
    final start = currentPage * _rowsPerPage;
    if (start >= rows.length) return <T>[];
    final end = min(start + _rowsPerPage, rows.length);
    return rows.sublist(start, end);
  }

  bool _containsCreatedQuery(QuotationRecord record, String normalizedQuery) {
    if (normalizedQuery.isEmpty) return true;

    final values = [
      record.quotationNumber,
      record.party.organizationName,
      record.party.ownerName,
      record.party.vyaparId,
      record.party.typeLabel,
      record.status.label,
      formatIndianDate(record.quotationDate),
      formatIndianDate(record.validTillDate),
      formatCurrency(record.grandTotal),
      'R${record.revision}',
    ];

    final haystack = values.join(' ').toLowerCase();
    return haystack.contains(normalizedQuery);
  }

  bool _containsReceivedQuery(QuotationRecord record, String normalizedQuery) {
    if (normalizedQuery.isEmpty) return true;

    final receivedOn = record.sentAt ?? record.updatedAt ?? DateTime.now();
    final values = [
      record.quotationNumber,
      record.createdByVyaparId,
      record.party.organizationName,
      record.party.ownerName,
      record.party.vyaparId,
      record.status.label,
      formatIndianDate(receivedOn),
      formatCurrency(record.grandTotal),
    ];

    final haystack = values.join(' ').toLowerCase();
    return haystack.contains(normalizedQuery);
  }

  Widget _buildSearchField({
    required TextEditingController controller,
    required String hintText,
    required ValueChanged<String> onChanged,
  }) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hintText,
        prefixIcon: const Icon(Icons.search),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
                icon: const Icon(Icons.close),
              ),
      ),
    );
  }

  Widget _buildPagination({
    required int totalRows,
    required int currentPage,
    required ValueChanged<int> onPageChanged,
  }) {
    final totalPages = max(1, (totalRows / _rowsPerPage).ceil());
    final hasRows = totalRows > 0;
    final startRow = hasRows ? (currentPage * _rowsPerPage) + 1 : 0;
    final endRow = hasRows
        ? min((currentPage + 1) * _rowsPerPage, totalRows)
        : 0;
    final canGoPrevious = currentPage > 0;
    final canGoNext = currentPage + 1 < totalPages;

    return Row(
      children: [
        Expanded(
          child: Text(
            hasRows ? 'Showing $startRow-$endRow of $totalRows' : 'No rows',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
        ),
        IconButton(
          tooltip: 'Previous page',
          onPressed: canGoPrevious
              ? () => onPageChanged(currentPage - 1)
              : null,
          icon: const Icon(Icons.chevron_left),
        ),
        Text(
          'Page ${currentPage + 1}/$totalPages',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        IconButton(
          tooltip: 'Next page',
          onPressed: canGoNext ? () => onPageChanged(currentPage + 1) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }

  Widget _tabButton({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: AppSizes.buttonHeightLg,
      child: FilledButton.tonalIcon(
        onPressed: onTap,
        icon: Icon(icon, size: AppSizes.iconSm),
        label: Text(label),
        style: FilledButton.styleFrom(
          backgroundColor: selected ? AppColors.primary : AppColors.surface,
          foregroundColor: selected
              ? AppColors.textOnPrimary
              : AppColors.textSecondary,
          side: BorderSide(
            color: selected ? AppColors.primary : AppColors.border,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSizes.radiusMd),
          ),
          elevation: 0,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSizes.lg,
            vertical: AppSizes.sm,
          ),
        ),
      ),
    );
  }

  Widget _emptyState({
    required String title,
    required String subtitle,
    String? ctaLabel,
    VoidCallback? onCta,
  }) {
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(top: AppSizes.xxxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.description_outlined,
              size: 56,
              color: AppColors.textSecondary.withValues(alpha: 0.55),
            ),
            AppGaps.vMd,
            Text(
              title,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            AppGaps.vSm,
            Text(
              subtitle,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
            if (ctaLabel != null && onCta != null) ...[
              AppGaps.vLg,
              ElevatedButton.icon(
                onPressed: onCta,
                icon: const Icon(Icons.add_outlined),
                label: Text(ctaLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCreatedBody(String userId) {
    _ensureQuotationStreams(userId);
    final stream = _createdQuotationsStream;
    if (stream == null) return const SizedBox.shrink();

    return Padding(
      padding: AppInsets.allLg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSearchField(
            controller: _createdSearchController,
            hintText: 'Search created quotations',
            onChanged: (value) {
              setState(() {
                _createdSearchQuery = value;
                _createdPage = 0;
              });
            },
          ),
          AppGaps.vMd,
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: stream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Align(
                    alignment: Alignment.topCenter,
                    child: Text(
                      'Unable to load quotations.',
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(color: AppColors.error),
                    ),
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: EdgeInsets.only(top: AppSizes.xl),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }

                final records =
                    snapshot.data?.docs
                        .map(QuotationRecord.fromDoc)
                        .toList(growable: false) ??
                    const <QuotationRecord>[];

                final sorted = records.toList(growable: false)
                  ..sort((a, b) {
                    final aDate =
                        a.updatedAt ??
                        a.createdAt ??
                        DateTime.fromMillisecondsSinceEpoch(0);
                    final bDate =
                        b.updatedAt ??
                        b.createdAt ??
                        DateTime.fromMillisecondsSinceEpoch(0);
                    return bDate.compareTo(aDate);
                  });

                final normalizedQuery = _normalizeSearch(_createdSearchQuery);
                final filtered = sorted
                    .where(
                      (record) =>
                          _containsCreatedQuery(record, normalizedQuery),
                    )
                    .toList(growable: false);
                final currentPage = _safeCurrentPage(
                  requestedPage: _createdPage,
                  totalRows: filtered.length,
                );
                final pageRows = _pageRows(
                  rows: filtered,
                  currentPage: currentPage,
                );

                if (filtered.isEmpty) {
                  return _emptyState(
                    title: sorted.isEmpty
                        ? 'No quotations yet'
                        : 'No matching quotations',
                    subtitle: sorted.isEmpty
                        ? 'Create your first quotation to get started'
                        : 'Try another search keyword.',
                    ctaLabel: sorted.isEmpty ? 'Create Quotation' : null,
                    onCta: sorted.isEmpty
                        ? () => context.go(AppRoutePaths.quotationCreate)
                        : null,
                  );
                }

                return Column(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: SingleChildScrollView(
                          child: AppDataTable(
                            type: AppTableType.headerRow,
                            headers: const [
                              'Quotation No',
                              'Party',
                              'Date',
                              'Valid Till',
                              'Status',
                              'Total ($kRupeeSymbol)',
                              'Rev',
                              'Actions',
                            ],
                            rows: pageRows
                                .map(
                                  (record) => [
                                    DataCell(Text(record.quotationNumber)),
                                    DataCell(
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(record.party.organizationName),
                                          Text(
                                            '${record.party.typeLabel} | ${record.party.vyaparId}',
                                            style: Theme.of(
                                              context,
                                            ).textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        formatIndianDate(record.quotationDate),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        formatIndianDate(record.validTillDate),
                                      ),
                                    ),
                                    DataCell(_statusPill(record.status)),
                                    DataCell(
                                      Text(formatCurrency(record.grandTotal)),
                                    ),
                                    DataCell(Text('R${record.revision}')),
                                    DataCell(
                                      PopupMenuButton<_OwnQuotationAction>(
                                        icon: const Icon(
                                          Icons.more_vert_outlined,
                                        ),
                                        onSelected: (value) =>
                                            _onOwnActionSelected(value, record),
                                        itemBuilder: (context) {
                                          return [
                                            const PopupMenuItem<
                                              _OwnQuotationAction
                                            >(
                                              value: _OwnQuotationAction.view,
                                              child: Text('View'),
                                            ),
                                            PopupMenuItem<_OwnQuotationAction>(
                                              value: _OwnQuotationAction.edit,
                                              enabled: record.canEdit,
                                              child: const Text('Edit'),
                                            ),
                                          ];
                                        },
                                      ),
                                    ),
                                  ],
                                )
                                .toList(growable: false),
                          ),
                        ),
                      ),
                    ),
                    AppGaps.vSm,
                    _buildPagination(
                      totalRows: filtered.length,
                      currentPage: currentPage,
                      onPageChanged: (nextPage) {
                        setState(() {
                          _createdPage = nextPage;
                        });
                      },
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReceivedBody(String userId) {
    _ensureQuotationStreams(userId);
    final stream = _receivedQuotationsStream;
    if (stream == null) return const SizedBox.shrink();

    return Padding(
      padding: AppInsets.allLg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSearchField(
            controller: _receivedSearchController,
            hintText: 'Search received quotations',
            onChanged: (value) {
              setState(() {
                _receivedSearchQuery = value;
                _receivedPage = 0;
              });
            },
          ),
          AppGaps.vMd,
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: stream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Align(
                    alignment: Alignment.topCenter,
                    child: Text(
                      'Unable to load received quotations.',
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(color: AppColors.error),
                    ),
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: EdgeInsets.only(top: AppSizes.xl),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }

                final records =
                    snapshot.data?.docs
                        .map(QuotationRecord.fromDoc)
                        .where(
                          (record) => record.status != QuotationStatus.draft,
                        )
                        .toList(growable: false) ??
                    const <QuotationRecord>[];

                final sorted = records.toList(growable: false)
                  ..sort((a, b) {
                    final aDate =
                        a.sentAt ??
                        a.updatedAt ??
                        a.createdAt ??
                        DateTime(1970);
                    final bDate =
                        b.sentAt ??
                        b.updatedAt ??
                        b.createdAt ??
                        DateTime(1970);
                    return bDate.compareTo(aDate);
                  });

                final normalizedQuery = _normalizeSearch(_receivedSearchQuery);
                final filtered = sorted
                    .where(
                      (record) =>
                          _containsReceivedQuery(record, normalizedQuery),
                    )
                    .toList(growable: false);
                final currentPage = _safeCurrentPage(
                  requestedPage: _receivedPage,
                  totalRows: filtered.length,
                );
                final pageRows = _pageRows(
                  rows: filtered,
                  currentPage: currentPage,
                );

                if (filtered.isEmpty) {
                  return _emptyState(
                    title: sorted.isEmpty
                        ? 'No received quotations yet'
                        : 'No matching quotations',
                    subtitle: sorted.isEmpty
                        ? 'Incoming quotations from other users appear here.'
                        : 'Try another search keyword.',
                  );
                }

                return Column(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: SingleChildScrollView(
                          child: AppDataTable(
                            type: AppTableType.headerRow,
                            headers: const [
                              'Quotation No',
                              'Sender Vyapar ID',
                              'Party',
                              'Received On',
                              'Status',
                              'Total ($kRupeeSymbol)',
                              'Actions',
                            ],
                            rows: pageRows
                                .map(
                                  (record) => [
                                    DataCell(Text(record.quotationNumber)),
                                    DataCell(Text(record.createdByVyaparId)),
                                    DataCell(
                                      Text(record.party.organizationName),
                                    ),
                                    DataCell(
                                      Text(
                                        formatIndianDate(
                                          record.sentAt ??
                                              record.updatedAt ??
                                              DateTime.now(),
                                        ),
                                      ),
                                    ),
                                    DataCell(_statusPill(record.status)),
                                    DataCell(
                                      Text(formatCurrency(record.grandTotal)),
                                    ),
                                    DataCell(
                                      PopupMenuButton<_ReceivedQuotationAction>(
                                        icon: const Icon(
                                          Icons.more_vert_outlined,
                                        ),
                                        onSelected: (value) =>
                                            _onReceivedActionSelected(
                                              value,
                                              record,
                                            ),
                                        itemBuilder: (context) => const [
                                          PopupMenuItem<
                                            _ReceivedQuotationAction
                                          >(
                                            value:
                                                _ReceivedQuotationAction.view,
                                            child: Text('View'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                )
                                .toList(growable: false),
                          ),
                        ),
                      ),
                    ),
                    AppGaps.vSm,
                    _buildPagination(
                      totalRows: filtered.length,
                      currentPage: currentPage,
                      onPageChanged: (nextPage) {
                        setState(() {
                          _receivedPage = nextPage;
                        });
                      },
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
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

    return Padding(
      padding: AppInsets.screen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 960;

              final controls = Wrap(
                spacing: AppSizes.sm,
                runSpacing: AppSizes.sm,
                children: [
                  _tabButton(
                    icon: Icons.edit_document,
                    label: 'Created',
                    selected: _activeTab == _QuotationTab.created,
                    onTap: () {
                      if (_activeTab == _QuotationTab.created) return;
                      setState(() {
                        _activeTab = _QuotationTab.created;
                      });
                    },
                  ),
                  _tabButton(
                    icon: Icons.inbox_outlined,
                    label: 'Received',
                    selected: _activeTab == _QuotationTab.received,
                    onTap: () {
                      if (_activeTab == _QuotationTab.received) return;
                      setState(() {
                        _activeTab = _QuotationTab.received;
                      });
                    },
                  ),
                  SizedBox(
                    height: AppSizes.buttonHeightLg,
                    child: ElevatedButton.icon(
                      onPressed: () =>
                          context.go(AppRoutePaths.quotationCreate),
                      icon: const Icon(Icons.add_outlined),
                      label: const Text('Create Quotation'),
                    ),
                  ),
                ],
              );

              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Quotations',
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                    ),
                    AppGaps.vXs,
                    Text(
                      'Manage your quotations',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    AppGaps.vMd,
                    controls,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quotations',
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                        ),
                        AppGaps.vXs,
                        Text(
                          'Manage your quotations',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  controls,
                ],
              );
            },
          ),
          AppGaps.vMd,
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppSizes.radiusLg),
                border: Border.all(color: AppColors.border),
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                layoutBuilder: (currentChild, previousChildren) {
                  final children = <Widget>[...previousChildren];
                  if (currentChild != null) {
                    children.add(currentChild);
                  }
                  return Stack(
                    alignment: Alignment.topCenter,
                    children: children,
                  );
                },
                child: _activeTab == _QuotationTab.created
                    ? KeyedSubtree(
                        key: const ValueKey<String>('created-panel'),
                        child: _buildCreatedBody(authUser.uid),
                      )
                    : KeyedSubtree(
                        key: const ValueKey<String>('received-panel'),
                        child: _buildReceivedBody(authUser.uid),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
