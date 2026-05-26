import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tradebuddy/data/models/trade_model.dart';
import 'package:tradebuddy/data/services/insight_service.dart';
import 'package:tradebuddy/features/dashboard/providers/dashboard_provider.dart';

final heuristicInsightsProvider = Provider<List<String>>((ref) {
  final trades = ref.watch(allTradesProvider).valueOrNull ?? [];
  return InsightService.generateHeuristics(trades);
});

// Last 7 days of trades for weekly report
final weekTradesProvider = Provider<List<TradeModel>>((ref) {
  final trades = ref.watch(allTradesProvider).valueOrNull ?? [];
  final cutoff = DateTime.now().subtract(const Duration(days: 7));
  return trades.where((t) => t.createdAt.isAfter(cutoff)).toList();
});

class AiReportState {
  final bool loading;
  final String? report;
  final String? error;

  const AiReportState({this.loading = false, this.report, this.error});

  AiReportState copyWith({bool? loading, String? report, String? error}) =>
      AiReportState(
        loading: loading ?? this.loading,
        report: report ?? this.report,
        error: error,
      );
}

class AiReportNotifier extends StateNotifier<AiReportState> {
  final Ref _ref;

  AiReportNotifier(this._ref) : super(const AiReportState()) {
    _loadCached();
  }

  Future<void> _loadCached() async {
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString('ai_report_cache');
    if (cached != null) state = state.copyWith(report: cached);
  }

  Future<void> generate(String openAiKey) async {
    final trades = _ref.read(weekTradesProvider);
    if (trades.isEmpty) {
      state = state.copyWith(error: 'No trades this week to analyze.');
      return;
    }

    state = state.copyWith(loading: true, error: null);
    try {
      final report = await InsightService.generateAiReport(
        trades: trades,
        openAiKey: openAiKey,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ai_report_cache', report);
      state = state.copyWith(loading: false, report: report);
    } catch (e) {
      state = state.copyWith(loading: false, error: e.toString());
    }
  }
}

final aiReportProvider =
    StateNotifierProvider.autoDispose<AiReportNotifier, AiReportState>((ref) {
  return AiReportNotifier(ref);
});
