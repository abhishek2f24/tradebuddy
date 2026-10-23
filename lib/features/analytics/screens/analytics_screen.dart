import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tradebuddy/core/theme/app_theme.dart';
import 'package:tradebuddy/core/utils/currency_formatter.dart';
import 'package:tradebuddy/data/models/trade_model.dart';
import 'package:tradebuddy/data/repositories/user_repository.dart';
import 'package:tradebuddy/features/analytics/providers/analytics_provider.dart';
import 'package:tradebuddy/features/analytics/widgets/emotion_bar_chart.dart';
import 'package:tradebuddy/features/analytics/widgets/pnl_line_chart.dart';
import 'package:tradebuddy/features/dashboard/providers/dashboard_provider.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user          = ref.watch(currentUserModelProvider).valueOrNull;
    final overallStats  = ref.watch(overallStatsProvider);
    final statsByEmotion= ref.watch(statsByEmotionProvider);
    final statsByMistake= ref.watch(statsByMistakeProvider);
    final statsByType   = ref.watch(statsByTradeTypeProvider);
    final pnlByDay      = ref.watch(pnlByDayProvider);
    final allTrades     = ref.watch(allTradesProvider);
    final isPremium     = user?.isPremium ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Analytics')),
      body: allTrades.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error:   (e, _) => Center(child: Text('Error: $e')),
        data:    (trades) {
          if (trades.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceVariant,
                      borderRadius: BorderRadius.circular(Ds.rXl),
                    ),
                    child: const Icon(Icons.bar_chart_rounded,
                        color: AppTheme.textSecondary, size: 40),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Log trades to see analytics',
                    style: TextStyle(color: AppTheme.textSecondary, fontSize: 15),
                  ),
                ],
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(Ds.page, Ds.md, Ds.page, Ds.lg),
            children: [
              // Discipline score
              if (overallStats.isNotEmpty) ...[
                _DisciplineCard(score: overallStats['disciplineScore'] as int),
                const SizedBox(height: 20),
              ],

              // Overall stats
              if (overallStats.isNotEmpty) _OverallStats(stats: overallStats),
              const SizedBox(height: 24),

              // Cumulative P&L
              _ChartCard(child: PnlLineChart(data: pnlByDay)),
              const SizedBox(height: 20),

              // Win rate by emotion
              _ChartCard(
                child: EmotionBarChart(stats: statsByEmotion, title: 'Win Rate by Emotion'),
              ),
              const SizedBox(height: 20),

              // Win rate by mistake
              _ChartCard(
                child: EmotionBarChart(stats: statsByMistake, title: 'Win Rate by Mistake'),
              ),
              const SizedBox(height: 20),

              // Premium section
              if (!isPremium)
                _PremiumGate(onUpgrade: () => context.push('/premium'))
              else ...[
                _ChartCard(
                  child: EmotionBarChart(stats: statsByType, title: 'Win Rate by Trade Type'),
                ),
                const SizedBox(height: 20),
                _BestWorstRow(
                  best:  overallStats['bestTrade']  as TradeModel?,
                  worst: overallStats['worstTrade'] as TradeModel?,
                ),
              ],

              const SizedBox(height: 80),
            ],
          );
        },
      ),
    );
  }
}

// ── Discipline score ──────────────────────────────────────────────────────────

class _DisciplineCard extends StatelessWidget {
  final int score;
  const _DisciplineCard({required this.score});

  Color get _color {
    if (score >= 70) return AppTheme.profit;
    if (score >= 40) return const Color(0xFFFF9A3C);
    return AppTheme.loss;
  }

  String get _message {
    if (score >= 70) return 'Great discipline — keep going.';
    if (score >= 40) return 'Room to improve. Follow your plan.';
    return 'Focus on discipline. Fewer mistakes.';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Ds.md),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(Ds.rLg),
        border: Border.all(color: AppTheme.border),
        boxShadow: Ds.shadowSm,
      ),
      child: Row(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: score / 100),
            duration: const Duration(milliseconds: 1100),
            curve: Curves.easeOutCubic,
            builder: (_, value, child) => SizedBox(
              width: 60,
              height: 60,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: value,
                    strokeWidth: 5,
                    backgroundColor: AppTheme.surfaceVariant,
                    valueColor: AlwaysStoppedAnimation(_color),
                    strokeCap: StrokeCap.round,
                  ),
                  child!,
                ],
              ),
            ),
            child: Text(
              '$score',
              style: TextStyle(
                color: _color,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Discipline Score',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const SizedBox(height: 3),
                Text(
                  _message,
                  style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Overall stats ─────────────────────────────────────────────────────────────

class _OverallStats extends StatelessWidget {
  final Map<String, dynamic> stats;
  const _OverallStats({required this.stats});

  @override
  Widget build(BuildContext context) {
    final winRate  = stats['winRate'] as double;
    final totalPnl = stats['totalPnl'] as double;
    final avgWin   = stats['avgWin'] as double;
    final avgLoss  = stats['avgLoss'] as double;
    final total    = stats['total'] as int;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(Ds.rLg),
        border: Border.all(color: AppTheme.border),
        boxShadow: Ds.shadowSm,
      ),
      child: Column(
        children: [
          // Top row: 3 stats
          Padding(
            padding: const EdgeInsets.fromLTRB(0, Ds.md, 0, Ds.sm),
            child: Row(
              children: [
                _StatCell('Trades', '$total'),
                _vDivider(),
                _StatCell('Win Rate', '${winRate.toStringAsFixed(1)}%',
                    color: winRate >= 50 ? AppTheme.profit : AppTheme.loss),
                _vDivider(),
                _StatCell('Total P&L', formatPnl(totalPnl),
                    color: totalPnl >= 0 ? AppTheme.profit : AppTheme.loss),
              ],
            ),
          ),
          const Divider(height: 1, indent: Ds.md, endIndent: Ds.md),
          // Bottom row: 2 stats
          Padding(
            padding: const EdgeInsets.fromLTRB(0, Ds.sm, 0, Ds.md),
            child: Row(
              children: [
                _StatCell('Avg Win', formatInr(avgWin), color: AppTheme.profit),
                _vDivider(),
                _StatCell('Avg Loss', formatInr(avgLoss), color: AppTheme.loss),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _vDivider() => Container(width: 1, height: 32, color: AppTheme.border);
}

class _StatCell extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;

  const _StatCell(this.label, this.value, {this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: color ?? AppTheme.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Chart card ────────────────────────────────────────────────────────────────

class _ChartCard extends StatelessWidget {
  final Widget child;
  const _ChartCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Ds.md),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(Ds.rLg),
        border: Border.all(color: AppTheme.border),
        boxShadow: Ds.shadowSm,
      ),
      child: child,
    );
  }
}

// ── Premium gate ──────────────────────────────────────────────────────────────

class _PremiumGate extends StatelessWidget {
  final VoidCallback onUpgrade;
  const _PremiumGate({required this.onUpgrade});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Ds.lg),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(Ds.rLg),
        border: Border.all(color: AppTheme.amber.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.amber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(Ds.rLg),
            ),
            child: const Icon(Icons.lock_outline_rounded, color: AppTheme.amber, size: 28),
          ),
          const SizedBox(height: 14),
          const Text(
            'Unlock Advanced Analytics',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          const SizedBox(height: 8),
          const Text(
            'P&L by trade type, best/worst trade cards, weekly psychology report.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 13, height: 1.5),
          ),
          const SizedBox(height: 18),
          ElevatedButton(
            onPressed: onUpgrade,
            child: const Text('Upgrade to Premium'),
          ),
        ],
      ),
    );
  }
}

// ── Best / Worst row ──────────────────────────────────────────────────────────

class _BestWorstRow extends StatelessWidget {
  final TradeModel? best;
  final TradeModel? worst;
  const _BestWorstRow({this.best, this.worst});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (best != null) Expanded(child: _BwCard(label: 'Best Trade', trade: best!, color: AppTheme.profit)),
        if (best != null && worst != null) const SizedBox(width: 12),
        if (worst != null) Expanded(child: _BwCard(label: 'Worst Trade', trade: worst!, color: AppTheme.loss)),
      ],
    );
  }
}

class _BwCard extends StatelessWidget {
  final String label;
  final TradeModel trade;
  final Color color;
  const _BwCard({required this.label, required this.trade, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Ds.md),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(Ds.rLg),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 8),
          Text(trade.symbol, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 2),
          Text(
            formatPnl(trade.pnl),
            style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 14),
          ),
        ],
      ),
    );
  }
}
