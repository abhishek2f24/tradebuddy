import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tradebuddy/core/theme/app_theme.dart';
import 'package:tradebuddy/data/repositories/user_repository.dart';
import 'package:tradebuddy/features/insights/providers/insights_provider.dart';

class InsightsScreen extends ConsumerWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user       = ref.watch(currentUserModelProvider).valueOrNull;
    final heuristics = ref.watch(heuristicInsightsProvider);
    final weekTrades = ref.watch(weekTradesProvider);
    final aiReport   = ref.watch(aiReportProvider);
    final isPremium  = user?.isPremium ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Insights')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Ds.page, Ds.sm, Ds.page, Ds.lg),
        children: [
          // Week summary
          _WeekSummary(tradeCount: weekTrades.length),
          const SizedBox(height: 28),

          // Pattern analysis
          _SectionLabel('PATTERN ANALYSIS'),
          const SizedBox(height: 12),
          if (heuristics.isEmpty)
            _EmptyInsights()
          else
            ...heuristics.map((text) => _InsightTile(text: text)),

          const SizedBox(height: 28),

          // AI weekly report
          _SectionLabel('WEEKLY AI REPORT'),
          const SizedBox(height: 12),
          if (!isPremium)
            _PremiumUpsell(onUpgrade: () => context.push('/premium'))
          else
            _AiReportSection(
              state: aiReport,
              onGenerate: () {
                const openAiKey = String.fromEnvironment('OPENAI_API_KEY');
                ref.read(aiReportProvider.notifier).generate(openAiKey);
              },
            ),

          const SizedBox(height: 80),
        ],
      ),
    );
  }
}

// ── Week summary ──────────────────────────────────────────────────────────────

class _WeekSummary extends StatelessWidget {
  final int tradeCount;
  const _WeekSummary({required this.tradeCount});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Ds.md),
      decoration: BoxDecoration(
        color: AppTheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(Ds.rLg),
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(Ds.rMd),
            ),
            child: const Icon(Icons.insights_rounded, color: AppTheme.primary, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'This week',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const SizedBox(height: 2),
                Text(
                  tradeCount == 0 ? 'No trades logged yet' : '$tradeCount trades analysed',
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

// ── Section label ─────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
          color: AppTheme.textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      );
}

// ── Insight tile ──────────────────────────────────────────────────────────────

class _InsightTile extends StatelessWidget {
  final String text;
  const _InsightTile({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 2),
            width: 3,
            height: 44,
            decoration: BoxDecoration(
              color: AppTheme.amber,
              borderRadius: BorderRadius.circular(Ds.rFull),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(Ds.rMd),
                border: Border.all(color: AppTheme.border),
                boxShadow: Ds.shadowSm,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.lightbulb_outline_rounded, color: AppTheme.amber, size: 16),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(text, style: const TextStyle(fontSize: 13, height: 1.55)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyInsights extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Ds.lg),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(Ds.rLg),
      ),
      child: const Text(
        'Log more trades this week to see pattern insights.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppTheme.textSecondary, height: 1.5),
      ),
    );
  }
}

// ── Premium upsell ────────────────────────────────────────────────────────────

class _PremiumUpsell extends StatelessWidget {
  final VoidCallback onUpgrade;
  const _PremiumUpsell({required this.onUpgrade});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Ds.lg),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(Ds.rLg),
        border: Border.all(color: AppTheme.amber.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.amber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(Ds.rLg),
            ),
            child: const Icon(Icons.auto_awesome_rounded, color: AppTheme.amber, size: 28),
          ),
          const SizedBox(height: 14),
          const Text(
            'Weekly AI Psychology Report',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(height: 8),
          const Text(
            '"You revenge traded 5 times. 80% were losses. Your best trades came when confidence > 7."',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontStyle: FontStyle.italic,
              fontSize: 13,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 18),
          ElevatedButton(
            onPressed: onUpgrade,
            child: const Text('Unlock with Premium'),
          ),
        ],
      ),
    );
  }
}

// ── AI report section ─────────────────────────────────────────────────────────

class _AiReportSection extends StatelessWidget {
  final AiReportState state;
  final VoidCallback onGenerate;

  const _AiReportSection({required this.state, required this.onGenerate});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Ds.md),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(Ds.rLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (state.error != null) ...[
            Text(state.error!, style: const TextStyle(color: AppTheme.loss, fontSize: 13)),
            const SizedBox(height: 12),
          ],
          if (state.report != null) ...[
            const Text(
              'AI Analysis',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            const SizedBox(height: 10),
            Text(state.report!, style: const TextStyle(height: 1.65, fontSize: 14)),
            const SizedBox(height: 16),
          ],
          OutlinedButton.icon(
            onPressed: state.loading ? null : onGenerate,
            icon: state.loading
                ? const SizedBox(
                    height: 14, width: 14,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.auto_awesome_rounded, size: 18),
            label: Text(state.report == null ? 'Generate this week\'s report' : 'Refresh report'),
          ),
        ],
      ),
    );
  }
}
