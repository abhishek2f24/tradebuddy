import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tradebuddy/core/extensions/date_extensions.dart';
import 'package:tradebuddy/core/theme/app_theme.dart';
import 'package:tradebuddy/core/utils/currency_formatter.dart';
import 'package:tradebuddy/data/models/trade_model.dart';
import 'package:tradebuddy/data/repositories/trade_repository.dart';

final _tradeDetailProvider =
    FutureProvider.autoDispose.family<TradeModel?, String>((ref, id) {
  return ref.watch(tradeRepositoryProvider).getTrade(id);
});

class TradeDetailScreen extends ConsumerWidget {
  final String tradeId;
  const TradeDetailScreen({super.key, required this.tradeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tradeAsync = ref.watch(_tradeDetailProvider(tradeId));

    return Scaffold(
      appBar: AppBar(title: const Text('Trade Detail')),
      body: tradeAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error:   (e, _) => Center(child: Text('Error: $e')),
        data:    (trade) {
          if (trade == null) return const Center(child: Text('Trade not found'));
          return _TradeDetail(trade: trade);
        },
      ),
    );
  }
}

class _TradeDetail extends StatelessWidget {
  final TradeModel trade;
  const _TradeDetail({required this.trade});

  @override
  Widget build(BuildContext context) {
    final pnlColor = trade.isWin ? AppTheme.profit : AppTheme.loss;
    final duration = trade.tradeDuration;
    final durationStr = duration.inHours > 0
        ? '${duration.inHours}h ${duration.inMinutes.remainder(60)}m'
        : '${duration.inMinutes}m';

    return ListView(
      padding: const EdgeInsets.fromLTRB(Ds.page, Ds.lg, Ds.page, Ds.lg),
      children: [
        // ── Hero header ───────────────────────────────────────────────────
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trade.symbol,
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceVariant,
                      borderRadius: BorderRadius.circular(Ds.rFull),
                    ),
                    child: Text(
                      trade.tradeType,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatPnl(trade.pnl),
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: pnlColor,
                    letterSpacing: -0.8,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: pnlColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(Ds.rFull),
                  ),
                  child: Text(
                    trade.isWin ? 'WIN' : 'LOSS',
                    style: TextStyle(
                      color: pnlColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 28),

        // ── Trade info ────────────────────────────────────────────────────
        _SectionLabel('TRADE DETAILS'),
        const SizedBox(height: 10),
        _InfoGroup(children: [
          _InfoRow('Entry Price', '₹${trade.entryPrice}'),
          _InfoRow('Exit Price',  '₹${trade.exitPrice}'),
          _InfoRow('Quantity',    '${trade.quantity}'),
          _InfoRow('Duration',    durationStr),
          _InfoRow('Entry Time',  trade.entryTime.displayDateTime),
          _InfoRow('Exit Time',   trade.exitTime.displayDateTime),
        ]),
        const SizedBox(height: 24),

        // ── Psychology ────────────────────────────────────────────────────
        _SectionLabel('PSYCHOLOGY'),
        const SizedBox(height: 10),
        _InfoGroup(children: [
          _InfoRow('Confidence', '${trade.confidenceLevel} / 10'),
          _InfoRow('Followed Plan', trade.followedPlan ? '✓ Yes' : '✗ No',
              valueColor: trade.followedPlan ? AppTheme.profit : AppTheme.loss),
          _InfoRow('Ruling Emotion', trade.rulingEmotion),
          _InfoRow('Mistake', trade.mistakeType),
        ]),

        // ── Screenshot ────────────────────────────────────────────────────
        if (trade.screenshotPath != null) ...[
          const SizedBox(height: 24),
          _SectionLabel('SCREENSHOT'),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(Ds.rLg),
            child: Image.file(
              File(trade.screenshotPath!),
              fit: BoxFit.cover,
              width: double.infinity,
              errorBuilder: (_, _, _) => Container(
                height: 80,
                color: AppTheme.surfaceVariant,
                child: const Center(child: Icon(Icons.broken_image_outlined,
                    color: AppTheme.textSecondary)),
              ),
            ),
          ),
        ],

        // ── Notes ─────────────────────────────────────────────────────────
        if (trade.notes != null && trade.notes!.isNotEmpty) ...[
          const SizedBox(height: 24),
          _SectionLabel('NOTES'),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(Ds.md),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(Ds.rLg),
              border: Border.all(color: AppTheme.border),
              boxShadow: Ds.shadowSm,
            ),
            child: Text(
              trade.notes!,
              style: const TextStyle(height: 1.6, fontSize: 14),
            ),
          ),
        ],
        const SizedBox(height: 40),
      ],
    );
  }
}

// ── Local widgets ─────────────────────────────────────────────────────────────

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

class _InfoGroup extends StatelessWidget {
  final List<Widget> children;
  const _InfoGroup({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(Ds.rLg),
        border: Border.all(color: AppTheme.border),
        boxShadow: Ds.shadowSm,
      ),
      child: Column(
        children: List.generate(children.length, (i) {
          return Column(
            children: [
              children[i],
              if (i < children.length - 1)
                const Divider(
                  height: 1,
                  indent: Ds.md,
                  endIndent: Ds.md,
                ),
            ],
          );
        }),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _InfoRow(this.label, this.value, {this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Ds.md, vertical: 13),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 14)),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: valueColor ?? AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
