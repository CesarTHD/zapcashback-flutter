import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/blocks.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/responsive_table.dart';
import '../data/clients_repository.dart';

Future<void> showSaleItems(BuildContext context, {required int customerId, required Json sale}) {
  return showDialog<void>(context: context, builder: (_) => _SaleItemsDialog(customerId: customerId, sale: sale));
}

String? _returned(Json row) {
  if (asText(row['CANC']) != null) return 'Cancelado';
  final returned = asNum(row['QUANT_DEVOLVIDO']) ?? 0;
  return returned > 0 ? 'Devolvido ${decimal(returned)}' : null;
}

class _SaleItemsDialog extends ConsumerWidget {
  const _SaleItemsDialog({required this.customerId, required this.sale});

  final int customerId;
  final Json sale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = (customer: customerId, date: '${sale['DIA']}', sale: asInt(sale['ID_OE']) ?? 0);
    final items = ref.watch(saleItemsProvider(query));
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      insetPadding: EdgeInsets.all(size.width < 600 ? 12 : 40),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 860, maxHeight: size.height * 0.85),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 10, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Itens da venda ${sale['ID_OE']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                        Text(
                          '${brDate(sale['DIA'])} · Filial ${sale['LOJA'] ?? '—'} · Total ${money(sale['TOTAL'])}',
                          style: const TextStyle(color: AppColors.muted, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  IconButton(tooltip: 'Fechar', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close)),
                ],
              ),
            ),
            const Divider(),
            Flexible(
              child: SingleChildScrollView(
                child: AsyncValueView<PageResult>(
                  value: items,
                  padding: const EdgeInsets.all(18),
                  onRetry: () => ref.invalidate(saleItemsProvider(query)),
                  data: (page) => ResponsiveTable<Json>(
                    breakpoint: 620,
                    rows: page.rows,
                    columns: [
                      TableColumnDef(
                        'Produto',
                        (r) => ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 300),
                          child: Text.rich(
                            TextSpan(children: [
                              TextSpan(text: asText(r['NOME']) ?? 'Produto ${r['COD']}'),
                              TextSpan(text: '  #${r['COD']}', style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
                            ]),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        title: true,
                      ),
                      TableColumnDef('Qtd.', (r) => Text(decimal(r['QUANT'] ?? 0)), numeric: true),
                      TableColumnDef('Unitário', (r) => Text(money(r['UNITARIO'])), numeric: true),
                      TableColumnDef('Desconto', (r) => Text(money(r['DESCONTO'])), numeric: true),
                      TableColumnDef('Total', (r) => ValueText(money(r['TOTAL']), bold: true), numeric: true),
                      TableColumnDef(
                          'Situação',
                          (r) => StatusText(
                              _returned(r) == 'Cancelado'
                                  ? 'cancelado'
                                  : _returned(r) == null
                                      ? null
                                      : 'estorno',
                              label: _returned(r))),
                    ],
                  ),
                ),
              ),
            ),
            if (items.hasValue) ...[
              const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${items.requireValue.rows.length} ${items.requireValue.rows.length == 1 ? 'item' : 'itens'}'
                        '${items.requireValue.more ? ' (exibindo os 100 primeiros)' : ''}',
                        style: const TextStyle(color: AppColors.muted, fontSize: 13),
                      ),
                    ),
                    Text(
                      'Total dos itens  ${money(items.requireValue.rows.fold<num>(0, (sum, r) => sum + (asNum(r['TOTAL']) ?? 0)))}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
