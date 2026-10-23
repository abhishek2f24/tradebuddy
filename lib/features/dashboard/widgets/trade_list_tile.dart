import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:tradebuddy/core/theme/app_theme.dart';
import 'package:tradebuddy/core/utils/currency_formatter.dart';
import 'package:tradebuddy/data/models/trade_model.dart';

class TradeListTile extends StatefulWidget {
  final TradeModel trade;

  const TradeListTile({super.key, required this.trade});

  @override
  State<TradeListTile> createState() => _TradeListTileState();
}

class _TradeListTileState extends State<TradeListTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final pnlColor = widget.trade.isWin ? AppTheme.profit : AppTheme.loss;
    final duration = widget.trade.tradeDuration;
    final durationStr = duration.inHours > 0
        ? '${duration.inHours}h ${duration.inMinutes.remainder(60)}m'
        : '${duration.inMinutes}m';

    return GestureDetector(
      onTap: () => context.push('/trade/${widget.trade.id}'),
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Ds.page, vertical: 6),
          child: Row(
            children: [
              // Left accent bar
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
                          widget.trade.symbol,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _TypeBadge(widget.trade.tradeType),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${widget.trade.rulingEmotion} · $durationStr',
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
                    formatPnl(widget.trade.pnl),
                    style: TextStyle(
                      color: pnlColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${widget.trade.quantity.toStringAsFixed(0)} qty',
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
        borderRadius: BorderRadius.circular(Ds.rSm),
        border: Border.all(color: AppTheme.border, width: 0.5),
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
