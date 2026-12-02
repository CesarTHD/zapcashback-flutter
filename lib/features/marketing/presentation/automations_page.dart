import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/formatters.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_shell.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/form_fields.dart';
import '../../access/sat_access.dart';
import '../data/marketing_repository.dart';
import 'audience_page.dart';

/// Automações de WhatsApp por evento (somente administrador da rede).
class AutomationsPage extends ConsumerStatefulWidget {
  const AutomationsPage({super.key});

  @override
  ConsumerState<AutomationsPage> createState() => _AutomationsPageState();
}

class _AutomationsPageState extends ConsumerState<AutomationsPage> {
  String _event = 'granted';

  @override
  Widget build(BuildContext context) {
    final access = ref.watch(satAccessProvider);
    return PageScaffold(
      title: 'Automações SAT',
      subtitle: 'Mensagens enviadas pela fila SAT a partir de eventos do ERP',
      children: [
        AsyncValueView<SatAccess>(
          value: access,
          onRetry: () => ref.invalidate(satAccessProvider),
          data: (scope) {
            if (!scope.isNetworkAdmin) {
              return const PermissionNotice('Automações são configuradas por administradores com acesso a toda a rede.');
            }
            final rules = ref.watch(automationsProvider);
            return AsyncValueView<List<Json>>(
              value: rules,
              onRetry: () => ref.invalidate(automationsProvider),
              data: (rows) {
                bool enabled(String key) => rows.any((row) => row['event'] == key && row['enabled'] == true);
                final selected = rows.where((row) => row['event'] == _event).firstOrNull;
                final form = _AutomationForm(
                  key: ValueKey('$_event${selected?['template']}${selected?['enabled']}${selected?['days']}'),
                  event: _event,
                  current: selected,
                );
                return LayoutBuilder(builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 760;
                  final menu = _EventMenu(
                    selected: _event,
                    enabled: enabled,
                    horizontal: !wide,
                    onSelect: (event) => setState(() => _event = event),
                  );
                  return Card(
                    clipBehavior: Clip.antiAlias,
                    child: wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 270,
                                decoration: const BoxDecoration(border: Border(right: BorderSide(color: AppColors.border))),
                                child: menu,
                              ),
                              Expanded(child: form),
                            ],
                          )
                        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [menu, const Divider(), form]),
                  );
                });
              },
            );
          },
        ),
      ],
    );
  }
}

class _EventMenu extends StatelessWidget {
  const _EventMenu({required this.selected, required this.enabled, required this.horizontal, required this.onSelect});

  final String selected;
  final bool Function(String) enabled;
  final bool horizontal;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    if (horizontal) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            for (final entry in automationNames.entries)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  selected: entry.key == selected,
                  onSelected: (_) => onSelect(entry.key),
                  avatar: Icon(Icons.circle, size: 9, color: enabled(entry.key) ? AppColors.success : AppColors.muted),
                  label: Text(entry.value),
                ),
              ),
          ],
        ),
      );
    }
    return Container(
      color: const Color(0xFFF7FAF8),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          for (final entry in automationNames.entries)
            Material(
              color: entry.key == selected ? Colors.white : Colors.transparent,
              child: InkWell(
                onTap: () => onSelect(entry.key),
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    border: Border(left: BorderSide(color: entry.key == selected ? AppColors.primary : Colors.transparent, width: 3)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          entry.value,
                          style: TextStyle(fontSize: 13.5, fontWeight: entry.key == selected ? FontWeight.w600 : FontWeight.w400),
                        ),
                      ),
                      Text(
                        enabled(entry.key) ? 'Ativa' : 'Inativa',
                        style: TextStyle(
                            fontSize: 11.5, fontWeight: FontWeight.w600, color: enabled(entry.key) ? AppColors.success : AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AutomationForm extends ConsumerStatefulWidget {
  const _AutomationForm({super.key, required this.event, required this.current});

  final String event;
  final Json? current;

  @override
  ConsumerState<_AutomationForm> createState() => _AutomationFormState();
}

class _AutomationFormState extends ConsumerState<_AutomationForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _template;
  late final TextEditingController _days;
  late bool _enabled;
  bool _saving = false;
  String? _error;
  bool _saved = false;

  bool get _needsDays => widget.event == 'expiring' || widget.event == 'inactive';

  @override
  void initState() {
    super.initState();
    _template = TextEditingController(text: asText(widget.current?['template']) ?? '');
    _days = TextEditingController(text: '${asInt(widget.current?['days']) ?? 7}');
    _enabled = widget.current?['enabled'] == true;
  }

  @override
  void dispose() {
    _template.dispose();
    _days.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
      _saved = false;
    });
    try {
      await ref.read(marketingRepositoryProvider).saveAutomation(
            widget.event,
            enabled: _enabled,
            template: _template.text.trim(),
            days: _needsDays ? int.parse(_days.text) : 1,
          );
      if (mounted) {
        setState(() => _saved = true);
        showMessage(context, 'Automação atualizada.');
      }
      ref.invalidate(automationsProvider);
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(automationNames[widget.event]!, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            if (widget.event == 'released') ...[
              const SizedBox(height: 8),
              const Text(
                'No SAT o crédito fica disponível assim que a venda é registrada, então este evento dispara junto com "Cashback gerado". Ative apenas um dos dois.',
                style: TextStyle(fontSize: 12.5, color: AppColors.muted),
              ),
            ],
            const SizedBox(height: 16),
            if (_needsDays) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: 260,
                  child: LabeledTextField(
                    label: widget.event == 'expiring' ? 'Dias de antecedência' : 'Dias sem comprar',
                    controller: _days,
                    digitsOnly: true,
                    validator: (value) {
                      final days = int.tryParse(value ?? '');
                      return days == null || days < 1 || days > 3650 ? 'Informe de 1 a 3650 dias' : null;
                    },
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
            LabeledTextField(
              label: 'Mensagem',
              controller: _template,
              maxLines: 6,
              maxLength: 2000,
              validator: (value) => (value ?? '').trim().isEmpty ? 'Escreva a mensagem' : null,
            ),
            const SizedBox(height: 6),
            const VariablesHint(),
            const Divider(height: 32),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(value: _enabled, onChanged: (value) => setState(() => _enabled = value)),
                    const SizedBox(width: 8),
                    const Text('Ativar automação'),
                  ],
                ),
                FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Salvando…' : 'Salvar automação')),
              ],
            ),
            if (_error != null) ...[const SizedBox(height: 12), MessageBanner(_error!)],
            if (_saved) ...[const SizedBox(height: 12), const MessageBanner('Automação atualizada.', tone: BannerTone.success)],
          ],
        ),
      ),
    );
  }
}
