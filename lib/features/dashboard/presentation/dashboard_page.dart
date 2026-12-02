import 'dart:async';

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
import '../data/dashboard_repository.dart';
import '../domain/dashboard_models.dart';
import 'charts.dart';

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  late String _start;
  late String _end;
  int? _branch;
  final _branchController = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    final today = saoPauloToday();
    _start = apiDate(today.subtract(const Duration(days: 29)));
    _end = apiDate(today);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _branchController.dispose();
    super.dispose();
  }

  List<(String, String)> get _ranges {
    final today = saoPauloToday();
    return [
      ('7 dias', apiDate(today.subtract(const Duration(days: 6)))),
      ('30 dias', apiDate(today.subtract(const Duration(days: 29)))),
      ('90 dias', apiDate(today.subtract(const Duration(days: 89)))),
      ('Ano', '${today.year}-01-01'),
    ];
  }

  void _onBranch(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), () {
      final value = int.tryParse(text);
      setState(() => _branch = value != null && value > 0 ? value : null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final query = (start: _start, end: _end, branch: _branch);
    final sales = ref.watch(dashboardProvider(query));
    final cashback = ref.watch(dashboardCashbackProvider(query));
    final today = apiDate(saoPauloToday());

    return PageScaffold(
      title: 'Visão geral',
      subtitle: 'Vendas do ERP SAT e cashback gerado',
      actions: [
        SegmentedButton<String>(
          showSelectedIcon: false,
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
          emptySelectionAllowed: true,
          segments: [for (final (label, start) in _ranges) ButtonSegment(value: start, label: Text(label))],
          selected: {if (_end == today && _ranges.any((range) => range.$2 == _start)) _start},
          onSelectionChanged: (selection) {
            if (selection.isEmpty) return;
            setState(() {
              _start = selection.first;
              _end = today;
            });
          },
        ),
      ],
      children: [
        ResponsiveFields(
          minFieldWidth: 180,
          maxColumns: 4,
          children: [
            DateField(label: 'De', value: _start, required: true, onChanged: (v) => setState(() => _start = v ?? _start)),
            DateField(label: 'Até', value: _end, required: true, onChanged: (v) => setState(() => _end = v ?? _end)),
            TextField(
              controller: _branchController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: _onBranch,
              decoration: const InputDecoration(labelText: 'Código da filial', hintText: 'Todas'),
            ),
          ],
        ),
        AsyncValueView<DashboardData>(
          value: sales,
          onRetry: () => ref.invalidate(dashboardProvider(query)),
          data: (data) => _SalesSection(data: data),
        ),
        const Text('Cashback gerado no período', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        AsyncValueView<List<Json>>(
          value: cashback,
          onRetry: () => ref.invalidate(dashboardCashbackProvider(query)),
          data: (rows) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StatsStrip(items: [
                StatItem('Gerado', cents(sumField(rows, 'generated'))),
                StatItem('Ainda disponível', cents(sumField(rows, 'available'))),
                StatItem('Resgatado', cents(sumField(rows, 'redeemed'))),
                StatItem('Expirado', cents(sumField(rows, 'expired'))),
              ]),
              if (sales.valueOrNull != null) ...[
                const SizedBox(height: 20),
                SectionCard(
                  title: 'Comparativo de vendas, cashback e resgates',
                  child: sales.requireValue.daily.isEmpty
                      ? const EmptyView('Sem vendas no período.')
                      : ComparisonChart(rows: sales.requireValue.daily),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SalesSection extends StatelessWidget {
  const _SalesSection({required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    final summary = DashboardSummary.from(data);
    final variation = summary.variation;
    final days = [for (final row in data.daily) '${row['DIA']}'];
    final hours = [for (final row in data.hours) '${row['HORA']}h'];
    double total(Json row) => (asNum(row['TOTAL']) ?? 0).toDouble();

    final evolution = SectionCard(
      title: 'Evolução de vendas',
      child: data.daily.isEmpty
          ? const EmptyView('Sem vendas no período.')
          : BarSeriesChart(
              labels: days.map(shortDay).toList(),
              tooltipLabels: days.map(brDate).toList(),
              values: data.daily.map(total).toList(),
              height: 280,
            ),
    );
    final period = SectionCard(
      title: 'Resumo do período',
      child: Facts(items: [
        ('Última venda registrada', ValueText(brDate(data.last['ULTIMA_VENDA']))),
        ('Dia de maior faturamento', ValueText(summary.bestDay == null ? null : brDate(summary.bestDay!['DIA']))),
        ('Hora de maior faturamento', ValueText(summary.peakHour == null ? null : '${summary.peakHour!['HORA']}h')),
        ('Vendas no período anterior', ValueText(money(data.prior['TOTAL']))),
        ('Variação de vendas', ValueText(variation == null ? null : percent(variation))),
        ('Compraram só no período anterior', ValueText(data.cohorts['INATIVOS'])),
      ]),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatsStrip(items: [
          StatItem(
            'Vendas no período',
            money(data.totals['TOTAL']),
            hint: variation == null ? null : '${variation < 0 ? '▼' : '▲'} ${percent(variation)} vs. período anterior',
            hintColor: variation == null ? null : (variation < 0 ? const Color(0xFFFECACA) : const Color(0xFFD1FAE5)),
          ),
          StatItem('Quantidade de vendas', integer(data.totals['VENDAS'])),
          StatItem('Ticket médio', money(data.totals['TICKET_MEDIO'])),
          StatItem('Clientes compradores', integer(data.totals['CLIENTES'])),
          StatItem('Vendas com resgate de cashback', integer(data.totals['VENDAS_COM_CASHBACK'])),
          StatItem('Novos compradores', integer(data.cohorts['NOVOS'])),
          StatItem('Compradores recorrentes', integer(data.cohorts['RECORRENTES'])),
          StatItem('Taxa de recompra no período', summary.repurchaseRate == null ? null : percent(summary.repurchaseRate)),
        ]),
        const SizedBox(height: 20),
        LayoutBuilder(builder: (context, constraints) {
          if (constraints.maxWidth < 1000) return Column(children: [evolution, const SizedBox(height: 20), period]);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Expanded(flex: 2, child: evolution), const SizedBox(width: 20), Expanded(child: period)],
          );
        }),
        if (summary.insights.isNotEmpty) ...[
          const SizedBox(height: 20),
          _Insights(items: summary.insights),
        ],
        const SizedBox(height: 20),
        LayoutBuilder(builder: (context, constraints) {
          final weekday = SectionCard(
            title: 'Vendas por dia da semana',
            child: data.daily.isEmpty
                ? const EmptyView('Sem vendas no período.')
                : BarSeriesChart(labels: weekdayLabels, values: summary.weekdays, color: AppColors.chartSecondary),
          );
          final hourly = SectionCard(
            title: 'Vendas por horário',
            child: data.hours.isEmpty
                ? const EmptyView('Sem vendas no período.')
                : BarSeriesChart(labels: hours, values: data.hours.map(total).toList(), color: AppColors.chartSecondary),
          );
          if (constraints.maxWidth < 1000) return Column(children: [weekday, const SizedBox(height: 20), hourly]);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Expanded(child: weekday), const SizedBox(width: 20), Expanded(child: hourly)],
          );
        }),
      ],
    );
  }
}

class _Insights extends StatelessWidget {
  const _Insights({required this.items});

  final List<Insight> items;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Insights do período',
      child: ResponsiveFields(
        minFieldWidth: 360,
        maxColumns: 2,
        children: [
          for (final item in items)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF7FAF8),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.lightbulb_outline, size: 18, color: Color(0xFFF59E0B)),
                  const SizedBox(width: 10),
                  Expanded(child: _InsightText(item)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _InsightText extends StatelessWidget {
  const _InsightText(this.insight);

  final Insight insight;

  @override
  Widget build(BuildContext context) {
    final parts = insight.text.split('**');
    return Text.rich(
      TextSpan(
        style: const TextStyle(fontSize: 13.5, height: 1.4),
        children: [
          for (var i = 0; i < parts.length; i++)
            TextSpan(text: parts[i], style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w700) : null),
          if (insight.linkLabel != null) ...[
            const TextSpan(text: ' '),
            WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: GestureDetector(
                onTap: () => context.go(insight.linkPath!),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: Text('${insight.linkLabel}.',
                      style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 13.5)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
