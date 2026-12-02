import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_shell.dart';
import '../../../core/widgets/blocks.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/form_fields.dart';
import '../../../core/widgets/responsive_table.dart';
import '../../access/sat_access.dart';
import '../../clients/data/clients_repository.dart';
import '../data/cashback_repository.dart';
import 'cashback_forms.dart';

class CashbackPage extends ConsumerStatefulWidget {
  const CashbackPage({super.key, this.customer, this.saleDate, this.saleId});

  final String? customer;
  final String? saleDate;
  final String? saleId;

  @override
  ConsumerState<CashbackPage> createState() => _CashbackPageState();
}

class _CashbackPageState extends ConsumerState<CashbackPage> {
  final _search = TextEditingController();
  final _branch = TextEditingController();
  String? _start;
  String? _end;
  String _status = '';
  late CashbackQuery _query;

  int? get _customer => int.tryParse(widget.customer ?? '');

  @override
  void initState() {
    super.initState();
    _query = (customer: _customer, q: '', branch: '', start: '', end: '', status: '', offset: 0);
  }

  @override
  void dispose() {
    _search.dispose();
    _branch.dispose();
    super.dispose();
  }

  void _apply() {
    setState(() => _query = (
          customer: _customer,
          q: _search.text.trim(),
          branch: _branch.text.trim(),
          start: _start ?? '',
          end: _end ?? '',
          status: _status,
          offset: 0,
        ));
  }

  void _page(int offset) => setState(() => _query = (
        customer: _query.customer,
        q: _query.q,
        branch: _query.branch,
        start: _query.start,
        end: _query.end,
        status: _query.status,
        offset: offset,
      ));

  @override
  Widget build(BuildContext context) {
    final access = ref.watch(satAccessProvider).valueOrNull;
    final statement = ref.watch(cashbackStatementProvider(_query));
    final canWrite = access?.canWriteErp ?? false;
    final customer = _customer;

    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          title: 'Movimentações',
          flush: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: ResponsiveFields(
                  minFieldWidth: 170,
                  maxColumns: 6,
                  children: [
                    LabeledTextField(
                        label: 'Cliente',
                        hint: 'Nome, CPF/CNPJ ou telefone',
                        controller: _search,
                        maxLength: 100,
                        onSubmitted: (_) => _apply()),
                    TextField(
                      controller: _branch,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      onSubmitted: (_) => _apply(),
                      decoration: const InputDecoration(labelText: 'Filial', hintText: 'Todas'),
                    ),
                    DateField(label: 'Venda a partir de', value: _start, onChanged: (v) => setState(() => _start = v)),
                    DateField(label: 'Venda até', value: _end, onChanged: (v) => setState(() => _end = v)),
                    LabeledDropdown<String>(
                      label: 'Status',
                      value: _status,
                      items: [('', 'Todos'), for (final status in cashbackStatuses) (status, status)],
                      onChanged: (value) => setState(() => _status = value),
                    ),
                    OutlinedButton.icon(onPressed: _apply, icon: const Icon(Icons.filter_list, size: 18), label: const Text('Filtrar')),
                  ],
                ),
              ),
              const Divider(),
              AsyncValueView<PageResult>(
                value: statement,
                padding: const EdgeInsets.all(16),
                onRetry: () => ref.invalidate(cashbackStatementProvider(_query)),
                data: (page) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ResponsiveTable<Json>(
                      rows: page.rows,
                      columns: [
                        TableColumnDef(
                          'Cliente',
                          (r) => Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextLink(asText(r['name']) ?? 'Cliente ${r['customer']}', to: '/contacts/${r['customer']}'),
                              Text('${r['phone'] ?? 'Sem telefone'} · #${r['customer']}',
                                  style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
                            ],
                          ),
                          title: true,
                        ),
                        TableColumnDef('Venda', (r) => ValueText(r['sale_id'])),
                        TableColumnDef('Data da venda', (r) => Text(brDate(r['sale_date']))),
                        TableColumnDef('Filial', (r) => ValueText(r['branch'])),
                        TableColumnDef('Valor da venda', (r) => Text(cents(r['sale_cents'])), numeric: true, hideOnMobile: true),
                        TableColumnDef('Cashback', (r) => ValueText(cents(r['amount_cents']), bold: true), numeric: true),
                        TableColumnDef('Resgatado', (r) => Text(cents(r['redeemed_cents'])), numeric: true),
                        TableColumnDef('Saldo', (r) => Text(cents(r['remaining_cents'])), numeric: true),
                        TableColumnDef('Validade', (r) => Text(brDate(r['expires_at']))),
                        TableColumnDef('Status', (r) => StatusText(asText(r['status']))),
                      ],
                    ),
                    PaginationBar(offset: _query.offset, more: page.more, onChange: _page),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _OperationsCard(customer: customer),
      ],
    );

    final forms = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LaunchCreditCard(initialDate: widget.saleDate, initialSale: widget.saleId, onDone: () => refreshCashbackData(ref)),
        const SizedBox(height: 20),
        RedeemCreditCard(initialCustomer: widget.customer, onDone: () => refreshCashbackData(ref)),
      ],
    );

    return PageScaffold(
      title: 'Cashback',
      subtitle: customer != null ? 'Cliente SAT $customer' : 'Créditos de cashback no ERP SAT',
      actions: [
        if (customer != null)
          OutlinedButton.icon(
            onPressed: () => context.go('/cashback'),
            icon: const Icon(Icons.clear, size: 18),
            label: const Text('Todos os clientes'),
          ),
        if (access?.isAdmin ?? false)
          OutlinedButton.icon(
            onPressed: () => context.push('/cashback/rules'),
            icon: const Icon(Icons.rule, size: 18),
            label: const Text('Regras das lojas'),
          ),
      ],
      children: [
        LayoutBuilder(builder: (context, constraints) {
          if (!canWrite) return list;
          if (constraints.maxWidth < 1200) return Column(children: [forms, const SizedBox(height: 20), list]);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Expanded(child: list), const SizedBox(width: 20), SizedBox(width: 370, child: forms)],
          );
        }),
      ],
    );
  }
}

class _OperationsCard extends ConsumerWidget {
  const _OperationsCard({required this.customer});

  final int? customer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final operations = ref.watch(cashbackOperationsProvider(customer));
    return SectionCard(
      title: 'Lançamentos e resgates pelo sistema',
      flush: true,
      child: AsyncValueView<List<Json>>(
        value: operations,
        padding: const EdgeInsets.all(16),
        onRetry: () => ref.invalidate(cashbackOperationsProvider(customer)),
        data: (rows) => ResponsiveTable<Json>(
          rows: rows,
          columns: [
            TableColumnDef('Quando', (r) => Text(brDateTime(r['created_at'])), title: true),
            TableColumnDef('Operação', (r) => StatusText(r['kind'] == 'credit' ? 'Lançamento' : 'Resgate')),
            TableColumnDef('Cliente', (r) => TextLink('${r['customer']}', to: '/contacts/${r['customer']}')),
            TableColumnDef('Valor', (r) => ValueText(cents(r['amount_cents']), bold: true), numeric: true),
            TableColumnDef(
              'Venda / referência',
              (r) => ValueText(r['kind'] == 'credit' ? 'Venda ${r['sale_id']} de ${brDate(r['sale_date'])}' : asText(r['reference'])),
            ),
          ],
        ),
      ),
    );
  }
}
