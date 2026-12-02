import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/formatters.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/blocks.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/form_fields.dart';
import '../../clients/data/clients_repository.dart';
import '../data/cashback_repository.dart';

/// Lançamento de cashback para uma venda do ERP: o backend simula pela regra da loja
/// e a confirmação repete o valor simulado. Nenhum cálculo é feito aqui.
class LaunchCreditCard extends ConsumerStatefulWidget {
  const LaunchCreditCard({super.key, this.initialDate, this.initialSale, required this.onDone});

  final String? initialDate;
  final String? initialSale;
  final VoidCallback onDone;

  @override
  ConsumerState<LaunchCreditCard> createState() => _LaunchCreditCardState();
}

class _LaunchCreditCardState extends ConsumerState<LaunchCreditCard> {
  String? _date;
  late final TextEditingController _sale;
  CreditQuote? _quote;
  CreditQuote? _created;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _date = parseApiDate(widget.initialDate) == null ? null : widget.initialDate;
    _sale = TextEditingController(text: RegExp(r'^\d+$').hasMatch(widget.initialSale ?? '') ? widget.initialSale : '');
  }

  @override
  void dispose() {
    _sale.dispose();
    super.dispose();
  }

  void _reset() => setState(() {
        _quote = null;
        _error = null;
      });

  Future<void> _simulate() async {
    if (_date == null || _sale.text.isEmpty) {
      setState(() => _error = 'Informe a data e o número da venda.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _quote = null;
      _created = null;
    });
    try {
      final quote = await ref.read(cashbackRepositoryProvider).preview(date: _date!, saleId: _sale.text);
      if (mounted) setState(() => _quote = quote);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm() async {
    final quote = _quote;
    if (quote == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final created = await ref.read(cashbackRepositoryProvider).launch(date: _date!, saleId: _sale.text, creditCents: quote.creditCents);
      widget.onDone();
      if (mounted) {
        setState(() {
          _created = created;
          _quote = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final quote = _quote;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            decoration: const BoxDecoration(gradient: AppColors.heroGradient),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Lançar cashback', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
                Text('Para uma venda registrada no ERP, pela regra da loja',
                    style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 12.5)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DateField(
                  label: 'Data da venda',
                  value: _date,
                  enabled: !_busy,
                  onChanged: (value) {
                    _date = value;
                    _reset();
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _sale,
                  enabled: !_busy,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => _reset(),
                  onSubmitted: (_) => _simulate(),
                  decoration: const InputDecoration(labelText: 'Número da venda'),
                ),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: _busy ? null : _simulate, child: const Text('Simular')),
                if (_busy) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator(minHeight: 2)),
                if (_error != null) ...[const SizedBox(height: 12), MessageBanner(_error!)],
                if (quote != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FAF5),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFB7E4CC)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Facts(items: [
                          (
                            'Cliente',
                            quote.customer == null
                                ? const Text('—')
                                : TextLink(quote.name ?? '${quote.customer}', to: '/contacts/${quote.customer}')
                          ),
                          ('Loja', ValueText(quote.branch)),
                          ('Valor da venda', Text(cents(quote.saleCents))),
                          if ((asNum(quote.redeemedCents) ?? 0) > 0) ('Pago com cashback', Text(cents(quote.redeemedCents))),
                          ('Percentual da loja', Text(percentPoints(quote.percent))),
                          ('Validade', Text('${brDate(quote.expiresOn)} (${quote.validityDays ?? '—'} dias)')),
                          ('Saldo atual do cliente', Text(cents(quote.availableCents))),
                        ]),
                        const Divider(height: 22),
                        Row(
                          children: [
                            const Expanded(child: Text('Cashback a lançar', style: TextStyle(fontWeight: FontWeight.w600))),
                            Text(cents(quote.creditCents),
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.primary)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        FilledButton(onPressed: _busy ? null : _confirm, child: const Text('Confirmar lançamento no ERP')),
                      ],
                    ),
                  ),
                ],
                if (_created != null) ...[
                  const SizedBox(height: 12),
                  MessageBanner(
                    'Cashback de ${cents(_created!.creditCents)} lançado (registro ${_created!.code ?? '—'}).',
                    tone: BannerTone.success,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Resgate do saldo disponível no ERP, dos créditos mais antigos para os mais novos (regra do backend).
class RedeemCreditCard extends ConsumerStatefulWidget {
  const RedeemCreditCard({super.key, this.initialCustomer, required this.onDone});

  final String? initialCustomer;
  final VoidCallback onDone;

  @override
  ConsumerState<RedeemCreditCard> createState() => _RedeemCreditCardState();
}

class _RedeemCreditCardState extends ConsumerState<RedeemCreditCard> {
  late final TextEditingController _customer;
  final _amount = TextEditingController();
  final _reference = TextEditingController();
  int? _walletCustomer;
  Timer? _debounce;
  bool _busy = false;
  String? _error;
  Json? _result;

  @override
  void initState() {
    super.initState();
    final initial = RegExp(r'^\d+$').hasMatch(widget.initialCustomer ?? '') ? widget.initialCustomer! : '';
    _customer = TextEditingController(text: initial);
    _walletCustomer = int.tryParse(initial);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _customer.dispose();
    _amount.dispose();
    _reference.dispose();
    super.dispose();
  }

  void _onCustomer(String text) {
    setState(() {
      _result = null;
      _error = null;
    });
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () => setState(() => _walletCustomer = int.tryParse(text)));
  }

  Future<void> _redeem(int amountCents) async {
    final customer = _customer.text;
    final confirmed = await confirmAction(
      context,
      title: 'Confirmar resgate',
      message: 'Resgatar ${cents(amountCents)} do cliente $customer? O valor será baixado no ERP.',
      confirm: 'Resgatar',
    );
    if (!confirmed) return;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await ref.read(cashbackRepositoryProvider).redeem(
            customer: customer,
            amountCents: amountCents,
            reference: _reference.text.trim(),
          );
      widget.onDone();
      if (mounted) {
        setState(() {
          _result = result;
          _amount.clear();
          _reference.clear();
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final customerId = _walletCustomer;
    final wallet = customerId == null ? null : ref.watch(clientWalletProvider(customerId));
    final available = wallet?.valueOrNull?.availableCents;
    final amountCents = parseMoneyToCents(_amount.text);
    final overBalance = amountCents != null && available != null && amountCents > available;
    final canSubmit = !_busy && amountCents != null && available != null && !overBalance && customerId?.toString() == _customer.text;

    return SectionCard(
      title: 'Resgatar cashback',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Baixa o saldo disponível, dos créditos mais antigos para os mais novos',
              style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
          const SizedBox(height: 12),
          TextField(
            controller: _customer,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: _onCustomer,
            decoration: const InputDecoration(labelText: 'Código do cliente'),
          ),
          if (wallet != null) ...[
            const SizedBox(height: 10),
            AsyncValueView<ClientWallet>(
              value: wallet,
              data: (data) => Row(
                children: [
                  const Expanded(child: Text('Saldo disponível', style: TextStyle(color: AppColors.muted))),
                  Text(cents(data.availableCents),
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.primary)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() => _result = null),
            decoration: InputDecoration(
              labelText: r'Valor do resgate (R$)',
              hintText: '0,00',
              errorText: _amount.text.isNotEmpty && amountCents == null
                  ? 'Informe um valor válido, por exemplo 12,50.'
                  : overBalance
                      ? 'Valor acima do saldo disponível.'
                      : null,
            ),
          ),
          const SizedBox(height: 12),
          LabeledTextField(label: 'Referência (opcional)', hint: 'Ex.: venda 1234, cupom', controller: _reference, maxLength: 100),
          const SizedBox(height: 14),
          FilledButton(onPressed: canSubmit ? () => _redeem(amountCents) : null, child: Text(_busy ? 'Resgatando…' : 'Resgatar no ERP')),
          if (_error != null) ...[const SizedBox(height: 12), MessageBanner(_error!)],
          if (_result != null) ...[
            const SizedBox(height: 12),
            MessageBanner(
              'Resgate de ${cents(_result!['redeemedCents'])} registrado. Saldo restante: ${cents(_result!['availableAfterCents'])}.',
              tone: BannerTone.success,
            ),
          ],
        ],
      ),
    );
  }
}
