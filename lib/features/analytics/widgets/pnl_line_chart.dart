import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:tradebuddy/core/theme/app_theme.dart';
import 'package:tradebuddy/core/utils/currency_formatter.dart';

class PnlLineChart extends StatelessWidget {
  final List<MapEntry<DateTime, double>> data;

  const PnlLineChart({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) {
      return const SizedBox(
        height: 180,
        child: Center(child: Text('No data yet', style: TextStyle(color: AppTheme.textSecondary))),
      );
    }

    double cumulative = 0;
    final spots = data.asMap().entries.map((e) {
      cumulative += e.value.value;
      return FlSpot(e.key.toDouble(), cumulative);
    }).toList();

    final maxY = spots.map((s) => s.y).reduce((a, b) => a > b ? a : b);
    final minY = spots.map((s) => s.y).reduce((a, b) => a < b ? a : b);
    final isPositive = cumulative >= 0;
    final lineColor = isPositive ? AppTheme.profit : AppTheme.loss;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Cumulative P&L',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            Text(
              formatPnl(cumulative),
              style: TextStyle(
                color: lineColor,
                fontWeight: FontWeight.w700,
                fontSize: 16,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 160,
          child: LineChart(
            LineChartData(
              minY: minY * 1.1,
              maxY: maxY * 1.1,
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  getTooltipColor: (_) => AppTheme.surfaceElevated,
                  getTooltipItems: (spots) => spots
                      .map((s) => LineTooltipItem(
                            formatPnl(s.y),
                            TextStyle(
                              color: s.y >= 0 ? AppTheme.profit : AppTheme.loss,
                              fontWeight: FontWeight.w600,
                            ),
                          ))
                      .toList(),
                ),
              ),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) =>
                    const FlLine(color: AppTheme.border, strokeWidth: 1),
              ),
              titlesData: FlTitlesData(
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 22,
                    interval: (data.length / 4).ceilToDouble(),
                    getTitlesWidget: (val, _) {
                      final idx = val.toInt();
                      if (idx < 0 || idx >= data.length) return const SizedBox();
                      final d = data[idx].key;
                      return Text(
                        '${d.day}/${d.month}',
                        style: const TextStyle(color: AppTheme.textTertiary, fontSize: 10),
                      );
                    },
                  ),
                ),
                leftTitles:  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles:   const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              ),
              borderData: FlBorderData(show: false),
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  isCurved: true,
                  curveSmoothness: 0.35,
                  color: lineColor,
                  barWidth: 2,
                  dotData: const FlDotData(show: false),
                  belowBarData: BarAreaData(
                    show: true,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        lineColor.withValues(alpha: 0.18),
                        lineColor.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ],
              extraLinesData: ExtraLinesData(
                horizontalLines: [
                  HorizontalLine(
                    y: 0,
                    color: AppTheme.border,
                    strokeWidth: 1,
                    dashArray: [4, 4],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
