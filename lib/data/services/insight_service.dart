import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:tradebuddy/data/models/trade_model.dart';

class InsightService {
  // Local heuristics — no API needed for free analysis
  static List<String> generateHeuristics(List<TradeModel> trades) {
    if (trades.length < 3) return ['Log at least 3 trades to see insights.'];

    final insights = <String>[];
    final total = trades.length;
    final wins = trades.where((t) => t.isWin).toList();
    final winRate = wins.length / total * 100;

    // Revenge trading detection
    final revengeTrades = trades.where((t) => t.mistakeType == 'Revenge Trade').toList();
    if (revengeTrades.isNotEmpty) {
      final revengeWins = revengeTrades.where((t) => t.isWin).length;
      final revengeWr = revengeWins / revengeTrades.length * 100;
      insights.add(
          'You revenge traded ${revengeTrades.length} times. Win rate: ${revengeWr.toStringAsFixed(0)}%. '
          '${revengeWr < 40 ? "Stop. These trades are costing you." : "Surprisingly okay, but still risky."}');
    }

    // High confidence trades
    final highConf = trades.where((t) => t.confidenceLevel >= 7).toList();
    if (highConf.isNotEmpty) {
      final highConfWr = highConf.where((t) => t.isWin).length / highConf.length * 100;
      insights.add(
          'Your high-confidence trades (7+/10) win ${highConfWr.toStringAsFixed(0)}% of the time '
          '(${highConf.length} trades). ${highConfWr > winRate + 10 ? "Focus your energy here." : "Similar to your overall rate."}');
    }

    // Followed plan vs not
    final followed = trades.where((t) => t.followedPlan).toList();
    final notFollowed = trades.where((t) => !t.followedPlan).toList();
    if (followed.isNotEmpty && notFollowed.isNotEmpty) {
      final followedWr = followed.where((t) => t.isWin).length / followed.length * 100;
      final notFollowedWr = notFollowed.where((t) => t.isWin).length / notFollowed.length * 100;
      final diff = (followedWr - notFollowedWr).abs();
      if (diff > 10) {
        insights.add(
            'When you follow your plan: ${followedWr.toStringAsFixed(0)}% win rate. '
            'When you don\'t: ${notFollowedWr.toStringAsFixed(0)}%. '
            '${followedWr > notFollowedWr ? "Your plan works. Trust it." : "Interesting — revisit your plan."}');
      }
    }

    // Best emotion
    final emotionMap = <String, List<TradeModel>>{};
    for (final t in trades) {
      emotionMap.putIfAbsent(t.rulingEmotion, () => []).add(t);
    }
    String? bestEmotion;
    double bestEmotionWr = 0;
    for (final e in emotionMap.entries) {
      if (e.value.length >= 2) {
        final wr = e.value.where((t) => t.isWin).length / e.value.length * 100;
        if (wr > bestEmotionWr) {
          bestEmotionWr = wr;
          bestEmotion = e.key;
        }
      }
    }
    if (bestEmotion != null) {
      insights.add(
          'Your best emotion to trade in is "$bestEmotion" with ${bestEmotionWr.toStringAsFixed(0)}% win rate. '
          'More of this.');
    }

    // Worst mistake
    final mistakeMap = <String, List<TradeModel>>{};
    for (final t in trades) {
      if (t.mistakeType != 'None') {
        mistakeMap.putIfAbsent(t.mistakeType, () => []).add(t);
      }
    }
    if (mistakeMap.isNotEmpty) {
      final worst = mistakeMap.entries
          .reduce((a, b) => a.value.length > b.value.length ? a : b);
      insights.add(
          'Most frequent mistake: "${worst.key}" (${worst.value.length} times). '
          'Address this first.');
    }

    // Overall win rate comment
    insights.add(
        'Overall win rate: ${winRate.toStringAsFixed(1)}% across $total trades. '
        '${winRate >= 60 ? "Strong. Protect your edge." : winRate >= 45 ? "Developing. Keep logging." : "Below breakeven. Focus on discipline."}');

    return insights;
  }

  // OpenAI-powered weekly psychology report (Premium)
  static Future<String> generateAiReport({
    required List<TradeModel> trades,
    required String openAiKey,
  }) async {
    final summary = _buildTradeSummary(trades);

    final response = await http.post(
      Uri.parse('https://api.openai.com/v1/chat/completions'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $openAiKey',
      },
      body: jsonEncode({
        'model': 'gpt-4o-mini',
        'max_tokens': 600,
        'messages': [
          {
            'role': 'system',
            'content':
                'You are a trading psychology coach. Analyze the trader\'s data and give a concise, actionable weekly report. '
                'Be specific, data-driven, and supportive but honest. Write in 3 sections: '
                '1. What\'s working, 2. What needs attention, 3. This week\'s focus. '
                'Keep it under 250 words. Use plain text, no markdown headers.',
          },
          {
            'role': 'user',
            'content':
                'Here is my trading data from this week:\n\n$summary\n\nGive me my weekly psychology report.',
          },
        ],
      }),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['choices'][0]['message']['content'] as String;
    }
    throw Exception('OpenAI request failed: ${response.statusCode}');
  }

  static String _buildTradeSummary(List<TradeModel> trades) {
    final total = trades.length;
    final wins = trades.where((t) => t.isWin).length;
    final totalPnl = trades.fold(0.0, (s, t) => s + t.pnl);

    final emotionCounts = <String, int>{};
    final mistakeCounts = <String, int>{};
    int followedPlan = 0;
    double totalConfidence = 0;

    for (final t in trades) {
      emotionCounts[t.rulingEmotion] = (emotionCounts[t.rulingEmotion] ?? 0) + 1;
      mistakeCounts[t.mistakeType] = (mistakeCounts[t.mistakeType] ?? 0) + 1;
      if (t.followedPlan) followedPlan++;
      totalConfidence += t.confidenceLevel;
    }

    final emotions = emotionCounts.entries.map((e) => '${e.key}: ${e.value}').join(', ');
    final mistakes = mistakeCounts.entries.map((e) => '${e.key}: ${e.value}').join(', ');

    return '''
Total trades: $total
Wins: $wins, Losses: ${total - wins}
Win rate: ${(wins / total * 100).toStringAsFixed(1)}%
Total P&L: ₹${totalPnl.toStringAsFixed(2)}
Avg confidence: ${(totalConfidence / total).toStringAsFixed(1)}/10
Followed plan: $followedPlan/$total trades
Emotions: $emotions
Mistakes: $mistakes
''';
  }
}
