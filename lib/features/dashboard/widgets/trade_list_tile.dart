import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:tradebuddy/core/theme/app_theme.dart';
import 'package:tradebuddy/core/utils/currency_formatter.dart';
import 'package:tradebuddy/data/models/trade_model.dart';

class TradeListTile extends StatelessWidget {
  final TradeModel trade;

  const TradeListTile({super.key, required this.trade});

  @override
  Widget build(BuildContext context) {
    final pnlColor = trade.isWin ? AppTheme.profit : AppTheme.loss;
    final duration = trade.tradeDuration;
    final durationStr = duration.inHours > 0
        ? '${duration.inHours}h ${duration.inMinutes.remainder(60)}m'
        : '${duration.inMinutes}m';

    return GestureDetector(
      onTap: () => context.push('/trade/${trade.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Ds.page, vertical: 6),
        child: Row(
          children: [
            // Left accent
            Container(
              width: 3,
              height: 42,
              decoration: BoxDecoration(
                color: pnlColor,
                borderRadius: BorderRadius.circular(Ds.rFull),
              ),
            ),
            const SizedBox(width: 14),

            // Symbol + meta
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        trade.symbol,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _TypeBadge(trade.tradeType),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${trade.rulingEmotion} · $durationStr',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

            // P&L
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatPnl(trade.pnl),
                  style: TextStyle(
                    color: pnlColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${trade.quantity.toStringAsFixed(0)} qty',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),

            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded,
                color: AppTheme.textTertiary, size: 18),
          ],
        ),
      ),
    );
  }
}

class _TypeBadge extends StatelessWidget {
  final String label;
  const _TypeBadge(this.label);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: AppTheme.surfaceVariant,
        borderRadius: BorderRadius.circular(Ds.rFull),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 10,
          color: AppTheme.textSecondary,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}
