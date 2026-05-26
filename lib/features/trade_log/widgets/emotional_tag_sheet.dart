import 'package:flutter/material.dart';
import 'package:tradebuddy/core/constants/emotion_constants.dart';
import 'package:tradebuddy/core/theme/app_theme.dart';
import 'package:tradebuddy/core/utils/currency_formatter.dart';
import 'package:tradebuddy/data/services/csv_parser_service.dart';
import 'package:tradebuddy/features/trade_log/widgets/confidence_slider.dart';
import 'package:tradebuddy/features/trade_log/widgets/emotion_chip_selector.dart';

class EmotionalTagResult {
  final int confidenceLevel;
  final bool followedPlan;
  final String rulingEmotion;
  final String mistakeType;

  const EmotionalTagResult({
    required this.confidenceLevel,
    required this.followedPlan,
    required this.rulingEmotion,
    required this.mistakeType,
  });
}

Future<EmotionalTagResult?> showEmotionalTagSheet(
  BuildContext context,
  ParsedTrade trade,
  int current,
  int total,
) {
  return showModalBottomSheet<EmotionalTagResult>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _EmotionalTagSheet(trade: trade, current: current, total: total),
  );
}

class _EmotionalTagSheet extends StatefulWidget {
  final ParsedTrade trade;
  final int current;
  final int total;

  const _EmotionalTagSheet({
    required this.trade,
    required this.current,
    required this.total,
  });

  @override
  State<_EmotionalTagSheet> createState() => _EmotionalTagSheetState();
}

class _EmotionalTagSheetState extends State<_EmotionalTagSheet> {
  int    _confidence   = 7;
  bool   _followedPlan = true;
  String _emotion      = RulingEmotion.calm;
  String _mistake      = MistakeType.none;

  @override
  Widget build(BuildContext context) {
    final pnl      = widget.trade.pnl;
    final pnlColor = pnl >= 0 ? AppTheme.profit : AppTheme.loss;

    return Padding(
      padding: EdgeInsets.only(
        left: Ds.page, right: Ds.page, top: Ds.lg,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Progress
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Tag trade ${widget.current} of ${widget.total}',
                  style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, null),
                  child: const Text('Skip'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(Ds.rFull),
              child: LinearProgressIndicator(
                value: widget.current / widget.total,
                minHeight: 3,
                backgroundColor: AppTheme.surfaceVariant,
              ),
            ),
            const SizedBox(height: 20),

            // Trade card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.surfaceVariant,
                borderRadius: BorderRadius.circular(Ds.rLg),
              ),
              child: Row(
                children: [
                  Container(
                    width: 3, height: 44,
                    decoration: BoxDecoration(
                      color: pnlColor,
                      borderRadius: BorderRadius.circular(Ds.rFull),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Text(
                            widget.trade.symbol,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            widget.trade.tradeType,
                            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                          ),
                        ]),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.trade.entryPrice} → ${widget.trade.exitPrice}  ×  ${widget.trade.quantity}',
                          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    formatPnl(pnl),
                    style: TextStyle(color: pnlColor, fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Psychology fields
            ConfidenceSlider(
              value: _confidence,
              onChanged: (v) => setState(() => _confidence = v),
            ),
            const SizedBox(height: 20),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'FOLLOWED PLAN',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.8,
                  ),
                ),
                Row(children: [
                  _PlanBtn('Yes', true, _followedPlan, () => setState(() => _followedPlan = true)),
                  const SizedBox(width: 8),
                  _PlanBtn('No', false, _followedPlan, () => setState(() => _followedPlan = false)),
                ]),
              ],
            ),
            const SizedBox(height: 20),

            EmotionChipSelector(
              label: 'RULING EMOTION',
              options: RulingEmotion.values,
              selected: _emotion,
              onSelected: (v) => setState(() => _emotion = v),
            ),
            const SizedBox(height: 20),

            EmotionChipSelector(
              label: 'MISTAKE MADE',
              options: MistakeType.values,
              selected: _mistake,
              onSelected: (v) => setState(() => _mistake = v),
            ),
            const SizedBox(height: 24),

            ElevatedButton(
              onPressed: () => Navigator.pop(
                context,
                EmotionalTagResult(
                  confidenceLevel: _confidence,
                  followedPlan: _followedPlan,
                  rulingEmotion: _emotion,
                  mistakeType: _mistake,
                ),
              ),
              child: Text(widget.current == widget.total ? 'Done' : 'Next →'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanBtn extends StatelessWidget {
  final String label;
  final bool value;
  final bool selected;
  final VoidCallback onTap;

  const _PlanBtn(this.label, this.value, this.selected, this.onTap);

  @override
  Widget build(BuildContext context) {
    final isActive = value == selected;
    final color = value ? AppTheme.profit : AppTheme.loss;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? color.withValues(alpha: 0.13) : AppTheme.surfaceVariant,
          borderRadius: BorderRadius.circular(Ds.rFull),
          border: Border.all(color: isActive ? color : Colors.transparent, width: 1.5),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? color : AppTheme.textSecondary,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w400,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}
