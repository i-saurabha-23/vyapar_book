import 'package:cherry_toast/cherry_toast.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:vyapar_book/config/app_sizes.dart';
import 'package:vyapar_book/config/themes.dart';
import 'package:vyapar_book/view/party/party_shared.dart';
import 'package:vyapar_book/view_model/auth_view_model.dart';
import 'package:vyapar_book/widgets/widgets.dart';

enum _RowAction { view, edit, delete }

class PartyListScreen extends StatefulWidget {
  const PartyListScreen({required this.type, super.key});

  final PartyType type;

  @override
  State<PartyListScreen> createState() => _PartyListScreenState();
}

class _PartyListScreenState extends State<PartyListScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesSearch(PartyRecord record) {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return true;
    return record.vyaparId.toLowerCase().contains(query) ||
        record.organizationName.toLowerCase().contains(query) ||
        record.ownerName.toLowerCase().contains(query) ||
        record.email.toLowerCase().contains(query) ||
        record.phone.toLowerCase().contains(query);
  }

  Future<void> _handleRowAction({
    required _RowAction action,
    required PartyRecord record,
  }) async {
    if (action == _RowAction.view) {
      context.go(widget.type.viewPath(record.id));
      return;
    }
    if (action == _RowAction.edit) {
      context.go(widget.type.editPath(record.id));
      return;
    }

    final shouldDelete = await showAppConfirmDialog(
      context: context,
      title: 'Delete ${widget.type.singularLabel}',
      message:
          'Do you want to delete "${record.organizationName}" from ${widget.type.pluralLabel}?',
      confirmText: 'Delete',
      isDestructive: true,
    );
    if (!shouldDelete || !mounted) return;

    try {
      await FirebaseFirestore.instance
          .collection(widget.type.collectionName)
          .doc(record.id)
          .delete();
      if (!mounted) return;
      CherryToast.success(
        title: const Text('Deleted'),
        description: Text('${widget.type.singularLabel} deleted successfully.'),
      ).show(context);
    } catch (_) {
      if (!mounted) return;
      CherryToast.error(
        title: const Text('Delete Failed'),
        description: Text(
          'Unable to delete ${widget.type.singularLabel.toLowerCase()}. Please try again.',
        ),
      ).show(context);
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

    final isCompact = MediaQuery.sizeOf(context).width < 720;
    final sectionTitleStyle = Theme.of(context).textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
      color: AppColors.textPrimary,
    );
    final actionButton = SizedBox(
      height: AppSizes.buttonHeightLg,
      child: ElevatedButton.icon(
        onPressed: () => context.go(widget.type.createPath),
        icon: const Icon(Icons.add_outlined),
        label: Text('Add ${widget.type.singularLabel}'),
      ),
    );

    return ListView(
      padding: AppInsets.screen,
      children: [
        if (isCompact)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.type.pluralLabel,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              AppGaps.vXs,
              Text(
                'Search, view, edit and manage ${widget.type.pluralLabel.toLowerCase()}.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              AppGaps.vMd,
              SizedBox(width: double.infinity, child: actionButton),
            ],
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.type.pluralLabel,
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                    ),
                    AppGaps.vXs,
                    Text(
                      'Search, view, edit and manage ${widget.type.pluralLabel.toLowerCase()}.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              actionButton,
            ],
          ),
        AppGaps.vMd,
        PartySectionCard(
          icon: Icons.search_outlined,
          title: 'Search ${widget.type.pluralLabel}',
          titleStyle: sectionTitleStyle,
          child: TextFormField(
            controller: _searchController,
            onChanged: (value) {
              setState(() {
                _searchQuery = value;
              });
            },
            decoration: InputDecoration(
              hintText: 'Search by Vyapar ID, name, owner, email or phone',
              prefixIcon: const Icon(Icons.search_outlined),
              suffixIcon: _searchQuery.trim().isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() {
                          _searchQuery = '';
                        });
                      },
                      icon: const Icon(Icons.close_outlined),
                    ),
            ),
          ),
        ),
        AppGaps.vMd,
        PartySectionCard(
          icon: Icons.table_rows_outlined,
          title: 'All ${widget.type.pluralLabel}',
          titleStyle: sectionTitleStyle,
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection(widget.type.collectionName)
                .where('createdBy', isEqualTo: authUser.uid)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text(
                  'Unable to load ${widget.type.pluralLabel.toLowerCase()}.',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: AppColors.error),
                );
              }

              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              final records =
                  snapshot.data?.docs
                      .map(PartyRecord.fromDoc)
                      .where(_matchesSearch)
                      .toList(growable: false) ??
                  const <PartyRecord>[];
              final sortedRecords = records.toList(growable: false)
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

              if (sortedRecords.isEmpty) {
                return Text(
                  _searchQuery.trim().isEmpty
                      ? 'No ${widget.type.pluralLabel.toLowerCase()} found. Click "Add ${widget.type.singularLabel}" to create one.'
                      : 'No results matched your search.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                );
              }

              return LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: constraints.maxWidth,
                      ),
                      child: DataTable(
                        columns: const [
                          DataColumn(label: Text('Vyapar ID')),
                          DataColumn(label: Text('Company Name')),
                          DataColumn(label: Text('Owner')),
                          DataColumn(label: Text('Email')),
                          DataColumn(label: Text('Phone')),
                          DataColumn(label: Text('Actions')),
                        ],
                        rows: sortedRecords
                            .map(
                              (record) => DataRow(
                                cells: [
                                  DataCell(Text(record.vyaparId)),
                                  DataCell(Text(record.organizationName)),
                                  DataCell(Text(record.ownerName)),
                                  DataCell(Text(record.email)),
                                  DataCell(Text(record.phone)),
                                  DataCell(
                                    PopupMenuButton<_RowAction>(
                                      icon: const Icon(
                                        Icons.more_vert_outlined,
                                      ),
                                      onSelected: (value) => _handleRowAction(
                                        action: value,
                                        record: record,
                                      ),
                                      itemBuilder: (context) => const [
                                        PopupMenuItem<_RowAction>(
                                          value: _RowAction.view,
                                          child: Text('View'),
                                        ),
                                        PopupMenuItem<_RowAction>(
                                          value: _RowAction.edit,
                                          child: Text('Edit'),
                                        ),
                                        PopupMenuItem<_RowAction>(
                                          value: _RowAction.delete,
                                          child: Text('Delete'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            )
                            .toList(growable: false),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
