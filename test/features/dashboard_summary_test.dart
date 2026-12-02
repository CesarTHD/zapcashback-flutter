import 'package:flutter_test/flutter_test.dart';
import 'package:sat_cashback/features/dashboard/domain/dashboard_models.dart';

DashboardData _data({
  List<Map<String, dynamic>> daily = const [],
  List<Map<String, dynamic>> hours = const [],
  Map<String, dynamic> totals = const {},
  Map<String, dynamic> cohorts = const {},
  Map<String, dynamic> prior = const {},
}) =>
    DashboardData.fromJson({
      'daily': daily,
      'hours': hours,
      'totals': totals,
      'last': {'ULTIMA_VENDA': '2026-11-27'},
      'cohorts': cohorts,
      'prior': prior,
    });

void main() {
  test('agrega vendas por dia da semana, melhor dia, pico e variação', () {
    final summary = DashboardSummary.from(_data(
      daily: [
        {'DIA': '2026-11-22', 'SEMANA': 0, 'TOTAL': '100.00'},
        {'DIA': '2026-11-27', 'SEMANA': 5, 'TOTAL': '300.50'},
        {'DIA': '2026-11-20', 'SEMANA': 5, 'TOTAL': 50},
      ],
      hours: [
        {'HORA': 10, 'TOTAL': '120'},
        {'HORA': 18, 'TOTAL': '330.5'},
      ],
      totals: {'TOTAL': '450.50', 'VENDAS': 3, 'CLIENTES': 2, 'VENDAS_COM_GERACAO': 1, 'CASHBACK_GERADO': '5', 'CASHBACK_RESGATADO': '0'},
      cohorts: {'RECOMPRA': 1, 'INATIVOS': 0},
      prior: {'TOTAL': '300'},
    ));

    expect(summary.weekdays[0], 100);
    expect(summary.weekdays[5], closeTo(350.5, 0.001));
    expect(summary.bestDay!['DIA'], '2026-11-27');
    expect(summary.peakHour!['HORA'], 18);
    expect(summary.variation, closeTo(0.5017, 0.0001));
    expect(summary.repurchaseRate, 0.5);

    final texts = summary.insights.map((insight) => insight.text).toList();
    expect(texts.first, contains('sexta-feiras'));
    expect(texts.any((text) => text.contains('18h')), isTrue);
    expect(summary.insights.any((insight) => insight.linkPath == '/sat-audience' && insight.text.contains('Nenhum cashback')), isTrue);
  });

  test('sem vendas não gera insights nem variação', () {
    final summary = DashboardSummary.from(_data(totals: {'VENDAS': 0, 'TOTAL': null}, prior: {'TOTAL': null}));
    expect(summary.insights, isEmpty);
    expect(summary.variation, isNull);
    expect(summary.repurchaseRate, isNull);
    expect(summary.bestDay, isNull);
  });

  test('soma campos de cashback em centavos vindos como texto', () {
    expect(sumField([{'generated': '150'}, {'generated': '50'}, {}], 'generated'), 200);
  });
}
