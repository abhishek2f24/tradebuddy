import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:tradebuddy/core/theme/app_theme.dart';
import 'package:tradebuddy/features/analytics/providers/analytics_provider.dart';

class EmotionBarChart extends StatelessWidget {
  final List<AnalyticsStat> stats;
  final String title;

  const EmotionBarChart({super.key, required this.stats, required this.title});

  Color _barColor(double winRate) {
    if (winRate >= 60) return AppTheme.profit;
    if (winRate >= 40) return const Color(0xFFFF9A3C);
    return AppTheme.loss;
  }

  @override
  Widget build(BuildContext context) {
    if (stats.isEmpty) {
      return SizedBox(
        height: 180,
        child: Center(
          child: Text('No data', style: const TextStyle(color: AppTheme.textSecondary)),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 180,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              maxY: 100,
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => AppTheme.surfaceElevated,
                  getTooltipItem: (group, _, rod, _) {
                    final stat = stats[group.x];
                    return BarTooltipItem(
                      '${stat.label}\n${stat.winRate.toStringAsFixed(0)}% WR',
                      const TextStyle(color: AppTheme.textPrimary, fontSize: 12, fontWeight: FontWeight.w600),
                    );
                  },
                ),
              ),
              titlesData: FlTitlesData(
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    getTitlesWidget: (val, _) {
                      final idx = val.toInt();
                      if (idx < 0 || idx >= stats.length) return const SizedBox();
                      final label = stats[idx].label;
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          label.length > 6 ? label.substring(0, 6) : label,
                          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 10),
                        ),
                      );
                    },
                  ),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 30,
                    interval: 25,
                    getTitlesWidget: (val, _) => Text(
                      '${val.toInt()}%',
                      style: const TextStyle(color: AppTheme.textTertiary, fontSize: 10),
                    ),
                  ),
                ),
                topTitles:   const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              ),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) =>
                    const FlLine(color: AppTheme.border, strokeWidth: 1),
              ),
              borderData: FlBorderData(show: false),
              barGroups: stats.asMap().entries.map((e) {
                final color = _barColor(e.value.winRate);
                return BarChartGroupData(
                  x: e.key,
                  barRods: [
                    BarChartRodData(
                      toY: e.value.winRate,
                      color: color,
                      width: 18,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
                      backDrawRodData: BackgroundBarChartRodData(
                        show: true,
                        toY: 100,
                        color: AppTheme.surfaceVariant,
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }
}
