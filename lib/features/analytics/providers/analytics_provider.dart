import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tradebuddy/data/models/trade_model.dart';
import 'package:tradebuddy/features/dashboard/providers/dashboard_provider.dart';

class AnalyticsStat {
  final String label;
  final int total;
  final int wins;
  final double totalPnl;

  AnalyticsStat({
    required this.label,
    required this.total,
    required this.wins,
    required this.totalPnl,
  });

  double get winRate => total == 0 ? 0 : wins / total * 100;
  double get avgPnl => total == 0 ? 0 : totalPnl / total;
}

List<AnalyticsStat> _groupBy(List<TradeModel> trades, String Function(TradeModel) key) {
  final map = <String, List<TradeModel>>{};
  for (final t in trades) {
    map.putIfAbsent(key(t), () => []).add(t);
  }
  return map.entries.map((e) {
    final wins = e.value.where((t) => t.isWin).length;
    final pnl = e.value.fold(0.0, (s, t) => s + t.pnl);
    return AnalyticsStat(
        label: e.key, total: e.value.length, wins: wins, totalPnl: pnl);
  }).toList()
    ..sort((a, b) => b.total.compareTo(a.total));
}

final statsByEmotionProvider = Provider<List<AnalyticsStat>>((ref) {
  final trades = ref.watch(allTradesProvider).valueOrNull ?? [];
  return _groupBy(trades, (t) => t.rulingEmotion);
});

final statsByMistakeProvider = Provider<List<AnalyticsStat>>((ref) {
  final trades = ref.watch(allTradesProvider).valueOrNull ?? [];
  return _groupBy(trades, (t) => t.mistakeType);
});

final statsByTradeTypeProvider = Provider<List<AnalyticsStat>>((ref) {
  final trades = ref.watch(allTradesProvider).valueOrNull ?? [];
  return _groupBy(trades, (t) => t.tradeType);
});

// P&L by day for the last 30 days
final pnlByDayProvider = Provider<List<MapEntry<DateTime, double>>>((ref) {
  final trades = ref.watch(allTradesProvider).valueOrNull ?? [];
  final map = <String, double>{};
  final dateMap = <String, DateTime>{};

  for (final t in trades) {
    final key = '${t.createdAt.year}-${t.createdAt.month}-${t.createdAt.day}';
    map[key] = (map[key] ?? 0) + t.pnl;
    dateMap[key] = DateTime(t.createdAt.year, t.createdAt.month, t.createdAt.day);
  }

  final entries = map.entries
      .map((e) => MapEntry(dateMap[e.key]!, e.value))
      .toList()
    ..sort((a, b) => a.key.compareTo(b.key));

  return entries.take(30).toList();
});

// Overall stats
final overallStatsProvider = Provider<Map<String, dynamic>>((ref) {
  final trades = ref.watch(allTradesProvider).valueOrNull ?? [];
  if (trades.isEmpty) return {};

  final wins = trades.where((t) => t.isWin).toList();
  final losses = trades.where((t) => !t.isWin).toList();
  final totalPnl = trades.fold(0.0, (s, t) => s + t.pnl);

  TradeModel? best, worst;
  for (final t in trades) {
    if (best == null || t.pnl > best.pnl) best = t;
    if (worst == null || t.pnl < worst.pnl) worst = t;
  }

  return {
    'total': trades.length,
    'wins': wins.length,
    'losses': losses.length,
    'winRate': wins.length / trades.length * 100,
    'totalPnl': totalPnl,
    'avgWin': wins.isEmpty ? 0.0 : wins.fold(0.0, (s, t) => s + t.pnl) / wins.length,
    'avgLoss': losses.isEmpty ? 0.0 : losses.fold(0.0, (s, t) => s + t.pnl) / losses.length,
    'bestTrade': best,
    'worstTrade': worst,
    'disciplineScore': _calcDisciplineScore(trades),
  };
});

int _calcDisciplineScore(List<TradeModel> trades) {
  if (trades.isEmpty) return 0;
  double score = 100;
  final total = trades.length.toDouble();

  final followedPlanPct = trades.where((t) => t.followedPlan).length / total;
  final noMistakePct = trades.where((t) => t.mistakeType == 'None').length / total;
  final revengePct = trades.where((t) => t.mistakeType == 'Revenge Trade').length / total;
  final highConfPct = trades.where((t) => t.confidenceLevel >= 7).length / total;

  score = (followedPlanPct * 40) + (noMistakePct * 30) + (highConfPct * 20) + ((1 - revengePct) * 10);
  return score.round().clamp(0, 100);
}
