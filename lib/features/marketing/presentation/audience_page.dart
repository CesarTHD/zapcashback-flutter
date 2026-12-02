import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/format/formatters.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_shell.dart';
import '../../../core/widgets/blocks.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/form_fields.dart';
import '../../../core/widgets/responsive_table.dart';
import '../../access/sat_access.dart';
import '../../clients/data/clients_repository.dart';
import '../data/marketing_repository.dart';

/// Público SAT: segmentação, contagem, campanha promocional e histórico de envios.
class AudiencePage extends ConsumerWidget {
  const AudiencePage({super.key, this.customer});

  final String? customer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(satAccessProvider);
    return PageScaffold(
      title: 'Marketing · Público SAT',
      subtitle: 'A prévia considera clientes com telefone e autorização promocional registrada.',
      actions: [
        if (access.valueOrNull?.isNetworkAdmin ?? false)
          OutlinedButton.icon(
            onPressed: () => context.push('/sat-audience/automations'),
            icon: const Icon(Icons.auto_mode, size: 18),
            label: const Text('Configurar automações'),
          ),
      ],
      children: [
        AsyncValueView<SatAccess>(
          value: access,
          onRetry: () => ref.invalidate(satAccessProvider),
          data: (scope) => scope.canOperate
              ? _AudienceContent(initialCustomer: customer)
              : const PermissionNotice('Campanhas SAT estão disponíveis para operadores e administradores.'),
        ),
      ],
    );
  }
}

class _AudienceContent extends ConsumerStatefulWidget {
  const _AudienceContent({this.initialCustomer});

  final String? initialCustomer;

  @override
  ConsumerState<_AudienceContent> createState() => _AudienceContentState();
}

class _AudienceContentState extends ConsumerState<_AudienceContent> {
  late final Map<String, TextEditingController> _text;
  String _wallet = '';
  String? _lastPurchaseFrom;
  String? _lastPurchaseTo;

  bool _counting = false;
  int? _count;
  String? _previewError;

  /// Filtros da última contagem: a campanha usa exatamente esse público.
  Map<String, String>? _filters;
  String _campaignId = const Uuid().v4();

  String? _historyId;
  String? _historyName;
  int _historyOffset = 0;

  @override
  void initState() {
    super.initState();
    _text = {
      for (final key in [
        'customer',
        'city',
        'productCodes',
        'expiresWithinDays',
        'minDays',
        'maxDays',
        'minPurchases',
        'minSpent',
        'minTicket'
      ])
        key: TextEditingController(),
    };
    final customer = widget.initialCustomer ?? '';
    if (RegExp(r'^\d+$').hasMatch(customer)) _text['customer']!.text = customer;
    _text['expiresWithinDays']!.text = '7';
    for (final controller in _text.values) {
      controller.addListener(_invalidatePreview);
    }
  }

  @override
  void dispose() {
    for (final controller in _text.values) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Qualquer alteração nos filtros descarta a contagem anterior (como no frontend React).
  void _invalidatePreview() {
    if (_count == null && _filters == null && _previewError == null) return;
    setState(() {
      _count = null;
      _filters = null;
      _previewError = null;
    });
  }

  /// Monta o corpo de `/audiences/preview`. Valores em reais são convertidos para centavos.
  Map<String, String>? _buildFilters() {
    final result = <String, String>{};
    void put(String key, String? value) {
      final text = value?.trim() ?? '';
      if (text.isNotEmpty) result[key] = text;
    }

    put('customer', _text['customer']!.text);
    put('city', _text['city']!.text);
    put('productCodes', _text['productCodes']!.text);
    put('wallet', _wallet);
    put('lastPurchaseFrom', _lastPurchaseFrom);
    put('lastPurchaseTo', _lastPurchaseTo);
    put('expiresWithinDays', _text['expiresWithinDays']!.text);
    put('minDays', _text['minDays']!.text);
    put('maxDays', _text['maxDays']!.text);
    put('minPurchases', _text['minPurchases']!.text);
    for (final (field, key) in [('minSpent', 'minSpentCents'), ('minTicket', 'minTicketCents')]) {
      final text = _text[field]!.text.trim();
      if (text.isEmpty) continue;
      final value = parseMoneyToCents(text);
      if (value == null) {
        setState(() => _previewError = 'Informe valores em reais válidos, por exemplo 150,00.');
        return null;
      }
      result[key] = '$value';
    }
    return result;
  }

  Future<void> _countAudience() async {
    final filters = _buildFilters();
    if (filters == null) return;
    setState(() {
      _counting = true;
      _count = null;
      _filters = null;
      _previewError = null;
      _campaignId = const Uuid().v4();
    });
    try {
      final count = await ref.read(marketingRepositoryProvider).previewAudience(filters);
      if (mounted) {
        setState(() {
          _count = count;
          _filters = filters;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _previewError = errorMessage(error));
    } finally {
      if (mounted) setState(() => _counting = false);
    }
  }

  void _onCampaignQueued(int recipients) {
    setState(() {
      _filters = null;
      _count = null;
    });
    ref.invalidate(campaignsProvider);
    showMessage(context, 'Campanha registrada para $recipients destinatários.');
  }

  @override
  Widget build(BuildContext context) {
    final filters = SectionCard(
      title: 'Filtros do público',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ResponsiveFields(
            minFieldWidth: 210,
            maxColumns: 3,
            children: [
              _number('customer', 'Código do cliente'),
              LabeledTextField(label: 'Cidade', controller: _text['city'], maxLength: 100),
              LabeledTextField(
                  label: 'Comprou o produto (códigos)', hint: 'Ex.: 12, 345', controller: _text['productCodes'], maxLength: 200),
              LabeledDropdown<String>(
                label: 'Cashback',
                value: _wallet,
                items: const [
                  ('', 'Qualquer saldo'),
                  ('available', 'Disponível'),
                  ('expiring', 'Próximo de expirar'),
                  ('used', 'Já resgatou'),
                  ('never_used', 'Nunca resgatou'),
                ],
                onChanged: (value) {
                  _wallet = value;
                  _invalidatePreview();
                  setState(() {});
                },
              ),
              DateField(
                label: 'Última compra a partir de',
                value: _lastPurchaseFrom,
                onChanged: (value) => setState(() {
                  _lastPurchaseFrom = value;
                  _invalidatePreview();
                }),
              ),
              DateField(
                label: 'Última compra até',
                value: _lastPurchaseTo,
                onChanged: (value) => setState(() {
                  _lastPurchaseTo = value;
                  _invalidatePreview();
                }),
              ),
              _number('expiresWithinDays', 'Dias até o vencimento'),
              _number('minDays', 'Mínimo de dias sem comprar'),
              _number('maxDays', 'Máximo de dias sem comprar'),
              _number('minPurchases', 'Mínimo de compras'),
              LabeledTextField(
                  label: r'Gasto mínimo (R$)',
                  hint: '0,00',
                  controller: _text['minSpent'],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true)),
              LabeledTextField(
                  label: r'Ticket médio mínimo (R$)',
                  hint: '0,00',
                  controller: _text['minTicket'],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true)),
            ],
          ),
          const Divider(height: 32),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: _counting ? null : _countAudience,
              icon: const Icon(Icons.groups_outlined, size: 18),
              label: const Text('Contar destinatários elegíveis'),
            ),
          ),
        ],
      ),
    );

    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(gradient: AppColors.heroGradient, borderRadius: BorderRadius.circular(16)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Destinatários elegíveis', style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 12.5)),
              const SizedBox(height: 4),
              Text(_count == null ? '—' : integer(_count),
                  style: const TextStyle(color: Colors.white, fontSize: 38, fontWeight: FontWeight.w800)),
              if (_count == null && !_counting)
                Text('Defina os filtros e conte o público.', style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 12.5)),
              if (_counting)
                const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator(minHeight: 2, color: Colors.white)),
            ],
          ),
        ),
        if (_previewError != null) ...[const SizedBox(height: 12), MessageBanner(_previewError!)],
        if (_filters != null && (_count ?? 0) > 0) ...[
          const SizedBox(height: 16),
          _CampaignForm(key: ValueKey(_campaignId), campaignId: _campaignId, filters: _filters!, onQueued: _onCampaignQueued),
        ],
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(builder: (context, constraints) {
          if (constraints.maxWidth < 1150) return Column(children: [filters, const SizedBox(height: 20), summary]);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Expanded(child: filters), const SizedBox(width: 20), SizedBox(width: 410, child: summary)],
          );
        }),
        const SizedBox(height: 20),
        _CampaignsCard(
          onHistory: (id, name) => setState(() {
            _historyId = id;
            _historyName = name;
            _historyOffset = 0;
          }),
        ),
        if (_historyId != null) ...[
          const SizedBox(height: 20),
          _HistoryCard(
            query: (id: _historyId!, offset: _historyOffset),
            name: _historyName,
            onPage: (offset) => setState(() => _historyOffset = offset),
            onClose: () => setState(() => _historyId = null),
          ),
        ],
      ],
    );
  }

  Widget _number(String key, String label) => TextField(
        controller: _text[key],
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(labelText: label),
      );
}

class _CampaignForm extends ConsumerStatefulWidget {
  const _CampaignForm({super.key, required this.campaignId, required this.filters, required this.onQueued});

  final String campaignId;
  final Map<String, String> filters;
  final ValueChanged<int> onQueued;

  @override
  ConsumerState<_CampaignForm> createState() => _CampaignFormState();
}

class _CampaignFormState extends ConsumerState<_CampaignForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _template = TextEditingController();
  DateTime? _scheduleAt;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _template.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _template.dispose();
    super.dispose();
  }

  Future<void> _pickSchedule() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _scheduleAt ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time =
        await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_scheduleAt ?? now.add(const Duration(hours: 1))));
    if (time == null) return;
    setState(() => _scheduleAt = DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final recipients = await ref.read(marketingRepositoryProvider).queueCampaign(
            id: widget.campaignId,
            name: _name.text.trim(),
            template: _template.text.trim(),
            scheduleAt: isoUtcMillis(_scheduleAt ?? DateTime.now()),
            filters: widget.filters,
          );
      widget.onQueued(recipients);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Campanha promocional SAT',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LabeledTextField(
              label: 'Nome',
              controller: _name,
              maxLength: 100,
              validator: (value) => (value ?? '').trim().isEmpty ? 'Informe o nome da campanha' : null,
            ),
            const SizedBox(height: 12),
            InputDecorator(
              decoration: InputDecoration(
                labelText: 'Agendamento no seu fuso local (opcional)',
                suffixIcon: _scheduleAt == null
                    ? const Icon(Icons.schedule, size: 18)
                    : IconButton(
                        tooltip: 'Enviar agora',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(() => _scheduleAt = null)),
              ),
              child: InkWell(
                onTap: _pickSchedule,
                child: Text(_scheduleAt == null ? 'Enviar assim que possível' : DateFormat('dd/MM/yyyy HH:mm').format(_scheduleAt!)),
              ),
            ),
            const SizedBox(height: 12),
            LabeledTextField(
              label: 'Mensagem',
              controller: _template,
              maxLines: 5,
              maxLength: 2000,
              validator: (value) => (value ?? '').trim().isEmpty ? 'Escreva a mensagem' : null,
            ),
            const SizedBox(height: 6),
            const VariablesHint(),
            if (_template.text.isNotEmpty) ...[
              const SizedBox(height: 10),
              MessagePreview(text: previewTemplate(_template.text)),
            ],
            const SizedBox(height: 14),
            FilledButton(onPressed: _saving ? null : _submit, child: Text(_saving ? 'Registrando…' : 'Colocar na fila')),
            if (_error != null) ...[const SizedBox(height: 12), MessageBanner(_error!)],
          ],
        ),
      ),
    );
  }
}

class VariablesHint extends StatelessWidget {
  const VariablesHint({super.key});

  @override
  Widget build(BuildContext context) {
    Widget code(String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
          decoration: BoxDecoration(color: const Color(0xFFEFF3F1), borderRadius: BorderRadius.circular(4)),
          child: Text(text, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
        );
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text('Variáveis disponíveis', style: TextStyle(fontSize: 12, color: AppColors.muted)),
        code('{{nome}}'),
        const Text('e', style: TextStyle(fontSize: 12, color: AppColors.muted)),
        code('{{saldo_cashback}}'),
      ],
    );
  }
}

/// Prévia no formato de balão de conversa.
class MessagePreview extends StatelessWidget {
  const MessagePreview({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF7EF),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(12),
          topRight: Radius.circular(12),
          bottomRight: Radius.circular(12),
          bottomLeft: Radius.circular(3),
        ),
        border: Border.all(color: const Color(0xFFC8E8D4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Prévia com campos ilustrativos',
              style: TextStyle(fontSize: 11.5, color: AppColors.muted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(text, style: const TextStyle(fontSize: 13.5, height: 1.4)),
        ],
      ),
    );
  }
}

class _CampaignsCard extends ConsumerWidget {
  const _CampaignsCard({required this.onHistory});

  final void Function(String id, String? name) onHistory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final campaigns = ref.watch(campaignsProvider);
    Widget count(Json r, String key) => Text(integer(r[key] ?? 0));
    return SectionCard(
      title: 'Campanhas SAT',
      flush: true,
      actions: [
        TextButton.icon(
          onPressed: () => ref.invalidate(campaignsProvider),
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Atualizar'),
        ),
      ],
      child: AsyncValueView<List<Json>>(
        value: campaigns,
        padding: const EdgeInsets.all(16),
        onRetry: () => ref.invalidate(campaignsProvider),
        data: (rows) => ResponsiveTable<Json>(
          rows: rows,
          emptyText: 'Nenhuma campanha registrada por você.',
          columns: [
            TableColumnDef('Campanha', (r) => Text(asText(r['name']) ?? '—', style: const TextStyle(fontWeight: FontWeight.w600)),
                title: true),
            TableColumnDef('Agendada', (r) => Text(brDateTime(r['schedule_at']))),
            TableColumnDef('Público', (r) => count(r, 'total'), numeric: true),
            TableColumnDef('Na fila', (r) => count(r, 'queued'), numeric: true),
            TableColumnDef('Em envio', (r) => count(r, 'sending'), numeric: true),
            TableColumnDef('Aceitas pela API', (r) => count(r, 'accepted'), numeric: true),
            TableColumnDef('Falharam', (r) => count(r, 'failed'), numeric: true),
            TableColumnDef('Ignoradas', (r) => count(r, 'skipped'), numeric: true),
            TableColumnDef('Indeterminadas', (r) => count(r, 'unknown'), numeric: true),
            TableColumnDef(
              'Histórico',
              (r) => TextButton(onPressed: () => onHistory('${r['id']}', asText(r['name'])), child: const Text('Ver mensagens')),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryCard extends ConsumerWidget {
  const _HistoryCard({required this.query, required this.name, required this.onPage, required this.onClose});

  final CampaignMessagesQuery query;
  final String? name;
  final ValueChanged<int> onPage;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(campaignMessagesProvider(query));
    return SectionCard(
      title: 'Mensagens da campanha${name == null ? '' : ' · $name'}',
      flush: true,
      actions: [IconButton(tooltip: 'Fechar', onPressed: onClose, icon: const Icon(Icons.close, size: 20))],
      child: AsyncValueView<PageResult>(
        value: messages,
        padding: const EdgeInsets.all(16),
        onRetry: () => ref.invalidate(campaignMessagesProvider(query)),
        data: (page) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ResponsiveTable<Json>(
              rows: page.rows,
              columns: [
                TableColumnDef('Cliente SAT', (r) => TextLink('${r['customer']}', to: '/contacts/${r['customer']}'), title: true),
                TableColumnDef(
                  'Status da fila',
                  (r) => StatusText(asText(r['status']), label: queueStatusLabels[r['status']] ?? asText(r['status'])),
                ),
                TableColumnDef('Tentativas', (r) => ValueText(r['attempts']), numeric: true),
                TableColumnDef('Última tentativa', (r) => Text(brDateTime(r['attempted_at']))),
                TableColumnDef('Status do provedor', (r) => ValueText(r['provider_status'])),
              ],
            ),
            PaginationBar(offset: query.offset, more: page.more, onChange: onPage),
          ],
        ),
      ),
    );
  }
}
