import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/download/file_saver.dart';
import '../../../core/format/formatters.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/app_shell.dart';
import '../../../core/widgets/blocks.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/form_fields.dart';
import '../../../core/widgets/responsive_table.dart';
import '../data/clients_repository.dart';

class ClientsPage extends ConsumerStatefulWidget {
  const ClientsPage({super.key});

  @override
  ConsumerState<ClientsPage> createState() => _ClientsPageState();
}

class _ClientsPageState extends ConsumerState<ClientsPage> {
  final _search = TextEditingController();
  final _city = TextEditingController();
  String _q = '';
  String _cityFilter = '';
  String _sort = '';
  int _offset = 0;
  bool _exporting = false;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _city.dispose();
    super.dispose();
  }

  void _onFilterChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () {
      setState(() {
        _q = _search.text.trim();
        _cityFilter = _city.text.trim();
        _offset = 0;
      });
    });
  }

  Future<void> _export(String format) async {
    setState(() => _exporting = true);
    try {
      final bytes = await ref.read(clientsRepositoryProvider).export(format, q: _q, city: _cityFilter, sort: _sort);
      final mime = format == 'csv' ? 'text/csv' : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      final path = await saveBytes(bytes, 'clientes-sat.$format', mime);
      if (mounted) showMessage(context, path == null ? 'Exportação concluída.' : 'Arquivo salvo em $path');
    } catch (error) {
      if (mounted) showMessage(context, errorMessage(error), error: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = (q: _q, city: _cityFilter, sort: _sort, offset: _offset);
    final page = ref.watch(clientsPageProvider(query));
    final summary = ref.watch(clientsSummaryProvider);

    return PageScaffold(
      title: 'Clientes',
      subtitle: 'Cadastro do ERP SAT',
      actions: [
        OutlinedButton.icon(
          onPressed: _exporting ? null : () => _export('xlsx'),
          icon: const Icon(Icons.download_outlined, size: 18),
          label: const Text('Exportar XLSX'),
        ),
        OutlinedButton.icon(
          onPressed: _exporting ? null : () => _export('csv'),
          icon: const Icon(Icons.download_outlined, size: 18),
          label: const Text('CSV'),
        ),
      ],
      children: [
        if (summary.hasValue)
          StatsStrip(maxColumns: 5, items: [
            StatItem('Clientes cadastrados', integer(summary.requireValue.total)),
            StatItem('Compraram nos últimos 90 dias', integer(summary.requireValue.active90)),
            StatItem('Com cashback disponível', integer(summary.requireValue.withCashback)),
            StatItem('Aniversariantes do mês', integer(summary.requireValue.birthdays)),
            StatItem(
                'WhatsApp promocional autorizado', summary.requireValue.whatsapp == null ? null : integer(summary.requireValue.whatsapp)),
          ]),
        SectionCard(
          flush: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: ResponsiveFields(
                  minFieldWidth: 200,
                  maxColumns: 3,
                  children: [
                    LabeledTextField(
                      label: 'Busca',
                      hint: 'Nome, CPF/CNPJ ou telefone',
                      controller: _search,
                      prefixIcon: Icons.search,
                      maxLength: 100,
                      onChanged: (_) => _onFilterChanged(),
                    ),
                    LabeledTextField(
                        label: 'Cidade', hint: 'Todas', controller: _city, maxLength: 100, onChanged: (_) => _onFilterChanged()),
                    LabeledDropdown<String>(
                      label: 'Ordenação',
                      value: _sort,
                      items: const [('', 'Nome'), ('recent', 'Última compra'), ('spent', 'Total gasto')],
                      onChanged: (value) => setState(() {
                        _sort = value;
                        _offset = 0;
                      }),
                    ),
                  ],
                ),
              ),
              const Divider(),
              AsyncValueView<PageResult>(
                value: page,
                padding: const EdgeInsets.all(16),
                onRetry: () => ref.invalidate(clientsPageProvider(query)),
                data: (result) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (page.isLoading) const LinearProgressIndicator(minHeight: 2),
                    ResponsiveTable<Json>(
                      rows: result.rows,
                      columns: [
                        TableColumnDef(
                            'Nome', (r) => TextLink(asText(r['NOME']) ?? 'Cliente ${r['CODCLI']}', to: '/contacts/${r['CODCLI']}'),
                            title: true),
                        TableColumnDef('Telefone', (r) => ValueText(r['TELEFONE'])),
                        TableColumnDef('Documento', (r) => ValueText(r['CPF'])),
                        TableColumnDef('Nascimento', (r) => ValueText(r['NASCIMENTO'] == null ? null : brDate(r['NASCIMENTO'])),
                            hideOnMobile: true),
                        TableColumnDef('Compras', (r) => ValueText(integer(r['COMPRAS'])), numeric: true),
                        TableColumnDef('Total gasto', (r) => ValueText(money(r['TOTAL_GASTO'])), numeric: true),
                        TableColumnDef('Última compra', (r) => ValueText(r['ULTIMA_COMPRA'] == null ? null : brDate(r['ULTIMA_COMPRA']))),
                        TableColumnDef('Dias sem comprar', (r) => ValueText(r['DIAS_SEM_COMPRAR']), numeric: true, hideOnMobile: true),
                        TableColumnDef('Cashback', (r) => ValueText(r.containsKey('AVAILABLE') ? cents(r['AVAILABLE']) : null),
                            numeric: true),
                        TableColumnDef('WhatsApp promocional', (r) => StatusText(asText(r['WHATSAPP']))),
                      ],
                    ),
                    PaginationBar(offset: _offset, more: result.more, onChange: (offset) => setState(() => _offset = offset)),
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
