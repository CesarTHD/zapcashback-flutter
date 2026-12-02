import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';

const _axisStyle = TextStyle(fontSize: 10.5, color: AppColors.muted);
const _leftReserved = 58.0;
const _rightReserved = 54.0;
const _bottomReserved = 26.0;

/// Máximo "redondo" do eixo e intervalo para 4 linhas de grade.
(double, double) _niceScale(double maxValue) {
  if (maxValue <= 0) return (1, 0.25);
  final rough = maxValue / 4;
  final magnitude = math.pow(10, (math.log(rough) / math.ln10).floor()).toDouble();
  final step = [1, 2, 2.5, 5, 10].map((m) => m * magnitude).firstWhere((s) => s >= rough);
  return (step * 4, step);
}

int _labelEvery(int count) => count <= 12 ? 1 : (count / 10).ceil();

Widget _bottomLabel(List<String> labels, double value) {
  final index = value.round();
  if ((value - index).abs() > 0.01 || index < 0 || index >= labels.length || index % _labelEvery(labels.length) != 0) {
    return const SizedBox.shrink();
  }
  return Padding(padding: const EdgeInsets.only(top: 6), child: Text(labels[index], style: _axisStyle));
}

/// "2026-11-28" → "28/11"; outros rótulos ficam como estão.
String shortDay(String label) {
  final match = RegExp(r'^\d{4}-(\d{2})-(\d{2})$').firstMatch(label);
  return match == null ? label : '${match.group(2)}/${match.group(1)}';
}

/// Gráfico de barras com tooltip em reais.
class BarSeriesChart extends StatelessWidget {
  const BarSeriesChart({
    super.key,
    required this.labels,
    required this.values,
    this.color = AppColors.chartSales,
    this.height = 240,
    this.seriesName = 'Vendas',
    this.tooltipLabels,
  });

  final List<String> labels;
  final List<double> values;
  final Color color;
  final double height;
  final String seriesName;

  /// Rótulos completos no tooltip (ex.: data com ano).
  final List<String>? tooltipLabels;

  @override
  Widget build(BuildContext context) {
    final (maxY, interval) = _niceScale(values.fold(0, math.max));
    final barWidth = values.length > 60
        ? 4.0
        : values.length > 31
            ? 7.0
            : 18.0;
    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.only(top: 8, right: 8),
        child: BarChart(
          BarChartData(
            maxY: maxY,
            minY: 0,
            alignment: BarChartAlignment.spaceAround,
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              drawVerticalLine: false,
              horizontalInterval: interval,
              getDrawingHorizontalLine: (_) => const FlLine(color: AppColors.border, strokeWidth: 1),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: _leftReserved,
                  interval: interval,
                  getTitlesWidget: (value, meta) => Text(compact(value), style: _axisStyle),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: _bottomReserved,
                  interval: 1,
                  getTitlesWidget: (value, meta) => _bottomLabel(labels, value),
                ),
              ),
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => AppColors.sidebar,
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
                  '${(tooltipLabels ?? labels)[group.x]}\n',
                  const TextStyle(color: Colors.white70, fontSize: 11.5),
                  children: [
                    TextSpan(
                      text: '$seriesName: ${money(rod.toY)}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < values.length; i++)
                BarChartGroupData(x: i, barRods: [
                  BarChartRodData(
                    toY: values[i],
                    color: color,
                    width: barWidth,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                  ),
                ]),
            ],
          ),
        ),
      ),
    );
  }
}

/// Vendas (barras, eixo esquerdo) comparadas com cashback gerado e resgatado (linhas, eixo direito).
class ComparisonChart extends StatelessWidget {
  const ComparisonChart({super.key, required this.rows, this.height = 290});

  final List<Json> rows;
  final double height;

  @override
  Widget build(BuildContext context) {
    double value(Json row, String key) => (asNum(row[key]) ?? 0).toDouble();
    final labels = [for (final row in rows) shortDay('${row['DIA']}')];
    final sales = [for (final row in rows) value(row, 'TOTAL')];
    final generated = [for (final row in rows) value(row, 'CASHBACK_GERADO')];
    final redeemed = [for (final row in rows) value(row, 'CASHBACK_RESGATADO')];
    final (salesMax, salesInterval) = _niceScale(sales.fold(0, math.max));
    final (lineMax, lineInterval) = _niceScale([...generated, ...redeemed].fold(0, math.max));
    final n = rows.length;
    Widget empty(double _, TitleMeta __) => const SizedBox.shrink();

    return Column(
      children: [
        SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Stack(
              children: [
                BarChart(BarChartData(
                  maxY: salesMax,
                  minY: 0,
                  alignment: BarChartAlignment.spaceAround,
                  borderData: FlBorderData(show: false),
                  barTouchData: BarTouchData(enabled: false),
                  gridData: FlGridData(
                    drawVerticalLine: false,
                    horizontalInterval: salesInterval,
                    getDrawingHorizontalLine: (_) => const FlLine(color: AppColors.border, strokeWidth: 1),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: _rightReserved, getTitlesWidget: empty)),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: _leftReserved,
                        interval: salesInterval,
                        getTitlesWidget: (value, meta) => Text(compact(value), style: _axisStyle),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: _bottomReserved,
                        interval: 1,
                        getTitlesWidget: (value, meta) => _bottomLabel(labels, value),
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < n; i++)
                      BarChartGroupData(x: i, barRods: [
                        BarChartRodData(
                          toY: sales[i],
                          color: AppColors.chartSales.withOpacity(0.8),
                          width: n > 60
                              ? 4
                              : n > 31
                                  ? 7
                                  : 16,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                        ),
                      ]),
                  ],
                )),
                LineChart(LineChartData(
                  minX: -0.5,
                  maxX: n - 0.5,
                  minY: 0,
                  maxY: lineMax,
                  borderData: FlBorderData(show: false),
                  gridData: const FlGridData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: _leftReserved, getTitlesWidget: empty)),
                    bottomTitles:
                        AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: _bottomReserved, getTitlesWidget: empty)),
                    rightTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: _rightReserved,
                        interval: lineInterval,
                        getTitlesWidget: (value, meta) => Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Text(compact(value), style: _axisStyle),
                        ),
                      ),
                    ),
                  ),
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => AppColors.sidebar,
                      fitInsideHorizontally: true,
                      fitInsideVertically: true,
                      getTooltipItems: (spots) => [
                        for (var i = 0; i < spots.length; i++)
                          LineTooltipItem(
                            i == 0
                                ? '${brDate(rows[spots[i].x.toInt()]['DIA'])}\n'
                                    'Vendas: ${money(sales[spots[i].x.toInt()])}\n'
                                : '',
                            const TextStyle(color: Colors.white70, fontSize: 11.5),
                            children: [
                              TextSpan(
                                text: '${spots[i].barIndex == 0 ? 'Gerado' : 'Resgatado'}: ${money(spots[i].y)}',
                                style: TextStyle(
                                  color: spots[i].barIndex == 0 ? AppColors.chartGenerated : const Color(0xFF7CC4EE),
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  lineBarsData: [
                    _line(generated, AppColors.chartGenerated),
                    _line(redeemed, AppColors.chartRedeemed),
                  ],
                )),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Wrap(
          spacing: 18,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            _Legend(color: AppColors.chartSales, label: 'Vendas (eixo esquerdo)'),
            _Legend(color: AppColors.chartGenerated, label: 'Cashback gerado'),
            _Legend(color: AppColors.chartRedeemed, label: 'Cashback resgatado'),
          ],
        ),
      ],
    );
  }

  LineChartBarData _line(List<double> values, Color color) => LineChartBarData(
        spots: [for (var i = 0; i < values.length; i++) FlSpot(i.toDouble(), values[i])],
        isCurved: true,
        preventCurveOverShooting: true,
        color: color,
        barWidth: 2.2,
        dotData: FlDotData(show: values.length == 1),
      );
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 12, height: 12, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
        ],
      );
}
