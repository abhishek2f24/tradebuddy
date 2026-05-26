import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tradebuddy/data/models/trade_model.dart';
import 'package:tradebuddy/data/repositories/trade_repository.dart';

final allTradesProvider = StreamProvider<List<TradeModel>>((ref) {
  return ref.watch(tradeRepositoryProvider).watchUserTrades();
});

final todayTradesProvider = StreamProvider<List<TradeModel>>((ref) {
  return ref.watch(tradeRepositoryProvider).watchTodayTrades();
});

class DashboardStats {
  final double todayPnl;
  final int todayTrades;
  final int todayWins;
  final double winRate;
  final double avgWin;
  final double avgLoss;
  final TradeModel? bestTrade;
  final TradeModel? worstTrade;

  const DashboardStats({
    required this.todayPnl,
    required this.todayTrades,
    required this.todayWins,
    required this.winRate,
    required this.avgWin,
    required this.avgLoss,
    this.bestTrade,
    this.worstTrade,
  });

  factory DashboardStats.from(List<TradeModel> trades) {
    if (trades.isEmpty) {
      return const DashboardStats(
          todayPnl: 0,
          todayTrades: 0,
          todayWins: 0,
          winRate: 0,
          avgWin: 0,
          avgLoss: 0);
    }
    final wins = trades.where((t) => t.isWin).toList();
    final losses = trades.where((t) => !t.isWin).toList();
    final totalPnl = trades.fold(0.0, (s, t) => s + t.pnl);
    final winRate = trades.isEmpty ? 0.0 : wins.length / trades.length * 100;
    final avgWin = wins.isEmpty
        ? 0.0
        : wins.fold(0.0, (s, t) => s + t.pnl) / wins.length;
    final avgLoss = losses.isEmpty
        ? 0.0
        : losses.fold(0.0, (s, t) => s + t.pnl) / losses.length;

    TradeModel? best, worst;
    for (final t in trades) {
      if (best == null || t.pnl > best.pnl) best = t;
      if (worst == null || t.pnl < worst.pnl) worst = t;
    }

    return DashboardStats(
      todayPnl: totalPnl,
      todayTrades: trades.length,
      todayWins: wins.length,
      winRate: winRate,
      avgWin: avgWin,
      avgLoss: avgLoss,
      bestTrade: best,
      worstTrade: worst,
    );
  }
}

final todayStatsProvider = Provider<DashboardStats>((ref) {
  final trades = ref.watch(todayTradesProvider).valueOrNull ?? [];
  return DashboardStats.from(trades);
});

// Win rate by emotion (all-time)
final winRateByEmotionProvider = Provider<Map<String, double>>((ref) {
  final trades = ref.watch(allTradesProvider).valueOrNull ?? [];
  final map = <String, List<TradeModel>>{};
  for (final t in trades) {
    map.putIfAbsent(t.rulingEmotion, () => []).add(t);
  }
  return {
    for (final e in map.entries)
      e.key: e.value.where((t) => t.isWin).length / e.value.length * 100,
  };
});
