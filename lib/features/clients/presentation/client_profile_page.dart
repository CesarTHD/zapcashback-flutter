import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/formatters.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_shell.dart';
import '../../../core/widgets/blocks.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/responsive_table.dart';
import '../../access/sat_access.dart';
import '../data/clients_repository.dart';
import 'sale_items_dialog.dart';

class ClientProfilePage extends ConsumerStatefulWidget {
  const ClientProfilePage({super.key, required this.customerId});

  final int customerId;

  @override
  ConsumerState<ClientProfilePage> createState() => _ClientProfilePageState();
}

class _ClientProfilePageState extends ConsumerState<ClientProfilePage> {
  int _offset = 0;

  int get _id => widget.customerId;

  @override
  Widget build(BuildContext context) {
    final query = (id: _id, offset: _offset);
    final detail = ref.watch(clientDetailProvider(query));
    final wallet = ref.watch(clientWalletProvider(_id));
    final name = asText(detail.valueOrNull?.client['NOME']);

    return PageScaffold(
      title: name ?? 'Perfil do cliente',
      subtitle: 'Cliente SAT $_id',
      actions: [
        FilledButton.icon(
          onPressed: () => context.go('/cashback?customer=$_id'),
          icon: const Icon(Icons.account_balance_wallet_outlined, size: 18),
          label: const Text('Cashback: movimentar, lançar e resgatar'),
        ),
      ],
      children: [
        AsyncValueView<ClientDetail>(
          value: detail,
          onRetry: () => ref.invalidate(clientDetailProvider(query)),
          data: (data) {
            final side = _WalletColumn(customerId: _id, wallet: wallet);
            final sales = _SalesCard(
              customerId: _id,
              detail: data,
              offset: _offset,
              onPage: (offset) => setState(() => _offset = offset),
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Hero(client: data.client, available: wallet.valueOrNull?.availableCents),
                const SizedBox(height: 20),
                StatsStrip(maxColumns: 6, items: [
                  StatItem('Total gasto', money(data.metrics['TOTAL_GASTO'])),
                  StatItem('Compras', integer(data.metrics['COMPRAS'])),
                  StatItem('Ticket médio', money(data.metrics['TICKET_MEDIO'])),
                  StatItem('Última compra', data.metrics['ULTIMA_COMPRA'] == null ? null : brDate(data.metrics['ULTIMA_COMPRA'])),
                  StatItem('Dias sem comprar', asText(data.metrics['DIAS_SEM_COMPRAR'])),
                  StatItem('Intervalo médio em dias', data.metrics['FREQUENCIA'] == null ? null : decimal(data.metrics['FREQUENCIA'])),
                ]),
                const SizedBox(height: 20),
                LayoutBuilder(builder: (context, constraints) {
                  if (constraints.maxWidth < 1050) return Column(children: [sales, const SizedBox(height: 20), side]);
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [Expanded(child: sales), const SizedBox(width: 20), SizedBox(width: 350, child: side)],
                  );
                }),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.client, required this.available});

  final Json client;
  final num? available;

  @override
  Widget build(BuildContext context) {
    final name = asText(client['NOME']);
    final subtle = TextStyle(color: Colors.white.withOpacity(0.82), fontSize: 13.5);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(gradient: AppColors.heroGradient, borderRadius: BorderRadius.circular(16)),
      child: LayoutBuilder(
          builder: (context, constraints) => Wrap(
                spacing: 18,
                runSpacing: 14,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: constraints.maxWidth < 700 ? constraints.maxWidth : 700),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.white.withOpacity(0.25)),
                          ),
                          child:
                              Text(initials(name), style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: 16),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(name ?? '—', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
                                  if (birthdayThisMonth(client['NASCIMENTO']))
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(color: const Color(0xFFFCD34D), borderRadius: BorderRadius.circular(6)),
                                      child: const Text('Aniversário neste mês',
                                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF451A03))),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Wrap(spacing: 16, runSpacing: 2, children: [
                                Text(asText(client['CPF']) ?? 'Sem documento', style: subtle),
                                Text(asText(client['TELEFONE']) ?? 'Sem telefone', style: subtle),
                                Text(asText(client['CIDADE']) ?? 'Sem cidade', style: subtle),
                                Text('Nascimento ${client['NASCIMENTO'] == null ? '—' : brDate(client['NASCIMENTO'])}', style: subtle),
                              ]),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (available != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white.withOpacity(0.2)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('Cashback disponível', style: subtle.copyWith(fontSize: 12)),
                          Text(cents(available), style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                ],
              )),
    );
  }
}

class _SalesCard extends StatelessWidget {
  const _SalesCard({required this.customerId, required this.detail, required this.offset, required this.onPage});

  final int customerId;
  final ClientDetail detail;
  final int offset;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Compras',
      flush: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ResponsiveTable<Json>(
            rows: detail.sales,
            columns: [
              TableColumnDef('Data', (r) => Text(brDate(r['DIA'])), title: true),
              TableColumnDef('Venda', (r) => ValueText(r['ID_OE'])),
              TableColumnDef('Filial', (r) => ValueText(r['LOJA'])),
              TableColumnDef('Total', (r) => ValueText(money(r['TOTAL']), bold: true), numeric: true),
              TableColumnDef('Desconto', (r) => ValueText(money(r['DESCONTO'])), numeric: true),
              TableColumnDef(
                'Itens',
                (r) => TextButton(
                  onPressed: () => showSaleItems(context, customerId: customerId, sale: r),
                  child: const Text('Ver itens'),
                ),
              ),
              TableColumnDef('Cashback',
                  (r) => TextLink('Lançar', to: '/cashback?customer=$customerId&date=${r['DIA']}&sale=${r['ID_OE']}', push: false)),
            ],
          ),
          PaginationBar(offset: offset, more: detail.more, onChange: onPage),
        ],
      ),
    );
  }
}

class _WalletColumn extends ConsumerWidget {
  const _WalletColumn({required this.customerId, required this.wallet});

  final int customerId;
  final AsyncValue<ClientWallet> wallet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(satAccessProvider).valueOrNull;
    return AsyncValueView<ClientWallet>(
      value: wallet,
      onRetry: () => ref.invalidate(clientWalletProvider(customerId)),
      data: (data) {
        final consent = data.consent;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionCard(
              title: 'Carteira',
              child: Facts(items: [
                ('Disponível', Text(cents(data.balance['available']), style: const TextStyle(color: AppColors.primary))),
                ('Resgatado', Text(cents(data.balance['redeemed']))),
                ('Total gerado', Text(cents(data.balance['generated']))),
                ('Expirado', Text(cents(data.balance['expired']))),
              ]),
            ),
            const SizedBox(height: 20),
            SectionCard(
              title: 'Comunicação',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Facts(items: [('WhatsApp promocional', StatusText(consent?.label ?? 'Sem autorização registrada'))]),
                  if (consent != null && consent.promotional && !consent.optedOut && (access?.canOperate ?? false)) ...[
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: () => context.go('/sat-audience?customer=$customerId'),
                      child: const Text('Preparar comunicação individual'),
                    ),
                  ],
                  if (access?.isNetworkAdmin ?? false) ...[
                    const SizedBox(height: 10),
                    _ConsentForm(customerId: customerId, current: consent),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),
            SectionCard(
              title: 'Próximos créditos a vencer',
              child: data.credits.isEmpty
                  ? const Text('Nenhum crédito a vencer.', style: TextStyle(color: AppColors.muted))
                  : Facts(items: [
                      for (final credit in data.credits)
                        ('Filial ${credit['branch'] ?? '—'} · ${brDate(credit['expires_at'])}', Text(cents(credit['amount_cents']))),
                    ]),
            ),
            const SizedBox(height: 20),
            SectionCard(
              title: 'Últimas mensagens SAT',
              child: data.messages.isEmpty
                  ? const Text('Nenhuma mensagem enviada.', style: TextStyle(color: AppColors.muted))
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < data.messages.length; i++) ...[
                          if (i > 0) const Divider(height: 18),
                          Text(asText(data.messages[i]['name']) ?? '—', style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text(
                            'Fila: ${data.messages[i]['status'] ?? '—'} · Provedor: ${data.messages[i]['provider_status'] ?? '—'}',
                            style: const TextStyle(fontSize: 12, color: AppColors.muted),
                          ),
                        ],
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}

/// Registro auditado de consentimento ou descadastramento (somente administrador da rede).
class _ConsentForm extends ConsumerStatefulWidget {
  const _ConsentForm({required this.customerId, required this.current});

  final int customerId;
  final Consent? current;

  @override
  ConsumerState<_ConsentForm> createState() => _ConsentFormState();
}

class _ConsentFormState extends ConsumerState<_ConsentForm> {
  final _evidence = TextEditingController();
  bool _promotional = false;
  bool _transactional = false;
  bool _optedOut = false;
  bool _saving = false;
  String? _error;
  bool _saved = false;

  @override
  void dispose() {
    _evidence.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_evidence.text.trim().isEmpty) {
      setState(() => _error = 'Informe a referência da evidência.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
      _saved = false;
    });
    try {
      await ref.read(clientsRepositoryProvider).saveConsent(
            widget.customerId,
            promotional: _promotional,
            transactional: _transactional,
            optedOut: _optedOut,
            evidence: _evidence.text.trim(),
          );
      ref.invalidate(clientWalletProvider(widget.customerId));
      ref.invalidate(clientsPageProvider);
      ref.invalidate(clientsSummaryProvider);
      if (mounted) setState(() => _saved = true);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.border)),
      child: ExpansionTile(
        title: const Text('Registrar consentimento ou descadastramento', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
        shape: const Border(),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _promotional,
            title: const Text('Autoriza mensagens promocionais'),
            onChanged: (value) => setState(() {
              _promotional = value ?? false;
              if (_promotional) _optedOut = false;
            }),
          ),
          CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _transactional,
            title: const Text('Autoriza mensagens transacionais'),
            onChanged: (value) => setState(() {
              _transactional = value ?? false;
              if (_transactional) _optedOut = false;
            }),
          ),
          CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _optedOut,
            title: const Text('Descadastrar de todos os envios SAT'),
            // A API rejeita descadastramento junto com autorizações.
            onChanged: (value) => setState(() {
              _optedOut = value ?? false;
              if (_optedOut) _promotional = _transactional = false;
            }),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _evidence,
            maxLength: 100,
            decoration: const InputDecoration(labelText: 'Referência da evidência', counterText: ''),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Salvando…' : 'Salvar preferências')),
          ),
          if (_error != null) ...[const SizedBox(height: 10), MessageBanner(_error!)],
          if (_saved) ...[const SizedBox(height: 10), const MessageBanner('Preferências registradas.', tone: BannerTone.success)],
        ],
      ),
    );
  }
}
