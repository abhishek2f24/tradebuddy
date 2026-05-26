import 'package:flutter/material.dart';
import 'package:tradebuddy/core/theme/app_theme.dart';

class ConfidenceSlider extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;

  const ConfidenceSlider({super.key, required this.value, required this.onChanged});

  Color _color(int v) {
    if (v <= 3) return AppTheme.loss;
    if (v <= 6) return const Color(0xFFFF9A3C);
    return AppTheme.profit;
  }

  String _label(int v) {
    if (v <= 3) return 'Low';
    if (v <= 6) return 'Medium';
    return 'High';
  }

  @override
  Widget build(BuildContext context) {
    final color = _color(value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Confidence Level',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.8,
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(Ds.rFull),
              ),
              child: Text(
                '$value · ${_label(value)}',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: color,
            thumbColor: color,
            overlayColor: color.withValues(alpha: 0.12),
          ),
          child: Slider(
            value: value.toDouble(),
            min: 1,
            max: 10,
            divisions: 9,
            onChanged: (v) => onChanged(v.round()),
          ),
        ),
      ],
    );
  }
}
