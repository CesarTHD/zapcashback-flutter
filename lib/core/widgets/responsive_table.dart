import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class TableColumnDef<T> {
  const TableColumnDef(this.label, this.cell, {this.numeric = false, this.title = false, this.hideOnMobile = false});

  final String label;
  final Widget Function(T row) cell;

  /// Alinhado à direita.
  final bool numeric;

  /// Usado como título do cartão no celular.
  final bool title;

  final bool hideOnMobile;
}

/// Tabela no desktop e lista de cartões em telas estreitas.
class ResponsiveTable<T> extends StatelessWidget {
  const ResponsiveTable({
    super.key,
    required this.columns,
    required this.rows,
    this.emptyText = 'Nenhum registro encontrado.',
    this.breakpoint = 760,
  });

  final List<TableColumnDef<T>> columns;
  final List<T> rows;
  final String emptyText;
  final double breakpoint;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
        child: Text(emptyText, style: const TextStyle(color: AppColors.muted, fontSize: 13.5)),
      );
    }
    return LayoutBuilder(builder: (context, constraints) {
      return constraints.maxWidth < breakpoint ? _cards() : _table(constraints.maxWidth);
    });
  }

  Widget _table(double width) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: width),
        child: DataTable(
          headingRowHeight: 42,
          dataRowMinHeight: 46,
          dataRowMaxHeight: 66,
          horizontalMargin: 18,
          columnSpacing: 22,
          dividerThickness: 0.6,
          columns: [for (final column in columns) DataColumn(label: Text(column.label), numeric: column.numeric)],
          rows: [
            for (final row in rows) DataRow(cells: [for (final column in columns) DataCell(column.cell(row))]),
          ],
        ),
      ),
    );
  }

  Widget _cards() {
    final title = columns.where((column) => column.title).firstOrNull;
    final details = columns.where((column) => !column.title && !column.hideOnMobile).toList();
    return Column(
      children: [
        for (var i = 0; i < rows.length; i++)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(border: i == 0 ? null : const Border(top: BorderSide(color: AppColors.border))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: DefaultTextStyle.merge(style: const TextStyle(fontSize: 15), child: title.cell(rows[i])),
                  ),
                for (final column in details)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 130,
                          child: Text(column.label, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                        ),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: DefaultTextStyle.merge(style: const TextStyle(fontSize: 13.5), child: column.cell(rows[i])),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
