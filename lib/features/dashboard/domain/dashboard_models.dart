import '../../../core/format/formatters.dart';

/// Resposta de `GET /sat/dashboard`. As linhas vêm do ERP com colunas em maiúsculas.
class DashboardData {
  const DashboardData({
    required this.daily,
    required this.hours,
    required this.totals,
    required this.last,
    required this.cohorts,
    required this.prior,
  });

  final List<Json> daily;
  final List<Json> hours;
  final Json totals;
  final Json last;
  final Json cohorts;
  final Json prior;

  factory DashboardData.fromJson(Json json) => DashboardData(
        daily: asJsonList(json['daily']),
        hours: asJsonList(json['hours']),
        totals: asJson(json['totals']),
        last: asJson(json['last']),
        cohorts: asJson(json['cohorts']),
        prior: asJson(json['prior']),
      );
}

/// Insight com trechos em **negrito** e um link opcional.
class Insight {
  const Insight(this.text, {this.linkLabel, this.linkPath});

  final String text;
  final String? linkLabel;
  final String? linkPath;
}

const weekdayLabels = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];
const _weekdayNames = ['domingo', 'segunda-feira', 'terça-feira', 'quarta-feira', 'quinta-feira', 'sexta-feira', 'sábado'];

/// Cálculos de apresentação feitos sobre os indicadores do backend (mesmas regras do frontend React).
/// Não envolvem valores financeiros de cashback; estes vêm prontos da API.
class DashboardSummary {
  DashboardSummary._({
    required this.weekdays,
    required this.bestDay,
    required this.peakHour,
    required this.variation,
    required this.repurchaseRate,
    required this.insights,
  });

  /// Total vendido por dia da semana (0 = domingo, como `EXTRACT(WEEKDAY)` do Firebird).
  final List<double> weekdays;
  final Json? bestDay;
  final Json? peakHour;

  /// Variação em relação ao período anterior; `null` sem base de comparação.
  final double? variation;
  final double? repurchaseRate;
  final List<Insight> insights;

  factory DashboardSummary.from(DashboardData data) {
    double value(dynamic v) => (asNum(v) ?? 0).toDouble();
    final weekdays = List<double>.filled(7, 0);
    for (final row in data.daily) {
      final day = asInt(row['SEMANA']);
      if (day != null && day >= 0 && day < 7) weekdays[day] += value(row['TOTAL']);
    }
    Json? maxBy(List<Json> rows) {
      Json? best;
      for (final row in rows) {
        if (best == null || value(row['TOTAL']) > value(best['TOTAL'])) best = row;
      }
      return best;
    }

    final bestDay = maxBy(data.daily);
    final peakHour = maxBy(data.hours);
    final priorTotal = value(data.prior['TOTAL']);
    final variation = priorTotal > 0 ? value(data.totals['TOTAL']) / priorTotal - 1 : null;
    final clients = value(data.totals['CLIENTES']);
    final repurchaseRate = clients > 0 ? value(data.cohorts['RECOMPRA']) / clients : null;

    final insights = <Insight>[];
    final salesCount = value(data.totals['VENDAS']);
    if (salesCount > 0) {
      var bestWeekday = 0;
      for (var i = 1; i < 7; i++) {
        if (weekdays[i] > weekdays[bestWeekday]) bestWeekday = i;
      }
      if (weekdays[bestWeekday] > 0) {
        insights.add(Insight('Seu público compra mais às **${_weekdayNames[bestWeekday]}s**. Agende campanhas para a véspera.'));
      }
      if (peakHour != null) {
        insights.add(Insight(
            'O pico de faturamento é por volta das **${peakHour['HORA']}h**. Mensagens enviadas antes desse horário tendem a ter mais efeito.'));
      }
      insights
          .add(Insight('**${percent(value(data.totals['VENDAS_COM_GERACAO']) / salesCount)}** das vendas do período geraram cashback.'));
      final generated = value(data.totals['CASHBACK_GERADO']);
      final redeemed = value(data.totals['CASHBACK_RESGATADO']);
      if (generated > 0 && redeemed == 0) {
        insights.add(const Insight('Nenhum cashback foi resgatado no período.',
            linkLabel: 'Lembre os clientes com saldo disponível', linkPath: '/sat-audience'));
      }
      if (redeemed > 0) {
        final withRedemption = value(data.totals['FATURAMENTO_COM_RESGATE']);
        insights.add(Insight('As vendas com resgate somaram **${money(withRedemption)}**, ou '
            '${money(withRedemption / redeemed)} para cada R\$ 1,00 resgatado.'));
      }
      final inactive = value(data.cohorts['INATIVOS']);
      if (inactive > 0) {
        insights.add(Insight('**${data.cohorts['INATIVOS']}** clientes compraram no período anterior e não voltaram.',
            linkLabel: 'Monte uma campanha de reativação', linkPath: '/sat-audience'));
      }
    }
    return DashboardSummary._(
      weekdays: weekdays,
      bestDay: bestDay,
      peakHour: peakHour,
      variation: variation,
      repurchaseRate: repurchaseRate,
      insights: insights,
    );
  }
}

/// Soma de um campo das linhas de cashback (centavos, enviados como texto).
num sumField(List<Json> rows, String field) => rows.fold<num>(0, (sum, row) => sum + (asNum(row[field]) ?? 0));
