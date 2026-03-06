import 'package:flutter/material.dart';
import 'package:vyapar_book/config/themes.dart';

enum AppTableType {
  headerRow,
  headerColumn,
  headerRowAndColumn,
}

class AppDataTable extends StatelessWidget {
  const AppDataTable({
    required this.type,
    required this.rows,
    super.key,
    this.headers = const [],
    this.horizontalPadding = 12,
    this.verticalPadding = 10,
  });

  final AppTableType type;
  final List<String> headers;
  final List<List<DataCell>> rows;
  final double horizontalPadding;
  final double verticalPadding;

  bool get _hasHeaderRow =>
      type == AppTableType.headerRow || type == AppTableType.headerRowAndColumn;
  bool get _hasHeaderColumn =>
      type == AppTableType.headerColumn ||
      type == AppTableType.headerRowAndColumn;

  @override
  Widget build(BuildContext context) {
    final headerBackground = AppColors.primary.withValues(alpha: 0.12);
    final borderColor = AppColors.border;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: Table(
              border: TableBorder.all(color: borderColor),
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                if (_hasHeaderRow && headers.isNotEmpty)
                  TableRow(
                    children: headers.asMap().entries.map((entry) {
                      final index = entry.key;
                      final text = entry.value;
                      final isCornerHeader = _hasHeaderColumn && index == 0;
                      return _buildCell(
                        context,
                        Text(
                          text,
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        backgroundColor:
                            isCornerHeader ? AppColors.primary.withValues(alpha: 0.2) : headerBackground,
                      );
                    }).toList(growable: false),
                  ),
                ...rows.map((row) {
                  return TableRow(
                    children: row.asMap().entries.map((entry) {
                      final index = entry.key;
                      final dataCell = entry.value;
                      final isHeaderCell = _hasHeaderColumn && index == 0;
                      return _buildCell(
                        context,
                        dataCell.child,
                        backgroundColor: isHeaderCell ? headerBackground : null,
                        textStyleOverride: isHeaderCell
                            ? Theme.of(context).textTheme.titleSmall?.copyWith(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                )
                            : null,
                      );
                    }).toList(growable: false),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCell(
    BuildContext context,
    Widget child, {
    Color? backgroundColor,
    TextStyle? textStyleOverride,
  }) {
    final defaultTextStyle = Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary);

    return Container(
      color: backgroundColor,
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: verticalPadding,
      ),
      child: textStyleOverride == null
          ? DefaultTextStyle(
              style: defaultTextStyle ?? const TextStyle(),
              child: child,
            )
          : DefaultTextStyle(
              style: textStyleOverride,
              child: child,
            ),
    );
  }
}
