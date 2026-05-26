import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tradebuddy/core/constants/emotion_constants.dart';
import 'package:tradebuddy/core/theme/app_theme.dart';
import 'package:tradebuddy/data/repositories/user_repository.dart';
import 'package:tradebuddy/features/trade_log/providers/add_trade_provider.dart';
import 'package:tradebuddy/features/trade_log/widgets/confidence_slider.dart';
import 'package:tradebuddy/features/trade_log/widgets/emotion_chip_selector.dart';
import 'package:tradebuddy/shared/widgets/tm_text_field.dart';

class AddTradeScreen extends ConsumerStatefulWidget {
  const AddTradeScreen({super.key});

  @override
  ConsumerState<AddTradeScreen> createState() => _AddTradeScreenState();
}

class _AddTradeScreenState extends ConsumerState<AddTradeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _symbolCtrl = TextEditingController();
  final _entryCtrl  = TextEditingController();
  final _exitCtrl   = TextEditingController();
  final _qtyCtrl    = TextEditingController();
  final _notesCtrl  = TextEditingController();

  String   _tradeType    = TradeType.values.first;
  DateTime _entryTime    = DateTime.now().subtract(const Duration(minutes: 15));
  DateTime _exitTime     = DateTime.now();
  int      _confidence   = 7;
  bool     _followedPlan = true;
  String   _emotion      = RulingEmotion.calm;
  String   _mistake      = MistakeType.none;
  File?    _screenshot;

  @override
  void dispose() {
    _symbolCtrl.dispose();
    _entryCtrl.dispose();
    _exitCtrl.dispose();
    _qtyCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickScreenshot() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 1920,
    );
    if (picked != null) setState(() => _screenshot = File(picked.path));
  }

  Future<void> _pickTime(bool isEntry) async {
    final initial = isEntry ? _entryTime : _exitTime;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.dark(primary: AppTheme.primary),
        ),
        child: child!,
      ),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.dark(primary: AppTheme.primary),
        ),
        child: child!,
      ),
    );
    if (time == null) return;
    final result = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    setState(() => isEntry ? _entryTime = result : _exitTime = result);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final userAsync = ref.read(currentUserModelProvider);
    final user = userAsync.valueOrNull;
    if (user != null && !user.canLogTrade) {
      _showUpgradeDialog();
      return;
    }

    await ref.read(addTradeProvider.notifier).submitTrade(
          symbol:         _symbolCtrl.text,
          tradeType:      _tradeType,
          entryPrice:     double.parse(_entryCtrl.text),
          exitPrice:      double.parse(_exitCtrl.text),
          quantity:       double.parse(_qtyCtrl.text),
          entryTime:      _entryTime,
          exitTime:       _exitTime,
          confidenceLevel: _confidence,
          followedPlan:   _followedPlan,
          rulingEmotion:  _emotion,
          mistakeType:    _mistake,
          notes:          _notesCtrl.text,
          screenshot:     _screenshot,
        );
  }

  void _showUpgradeDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Free limit reached'),
        content: const Text(
            'You\'ve used all 20 free trades this month. Upgrade to Premium for unlimited logging.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Later')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              context.push('/premium');
            },
            style: ElevatedButton.styleFrom(minimumSize: const Size(0, 44)),
            child: const Text('Upgrade'),
          ),
        ],
      ),
    );
  }

  // ── Live P&L preview ──────────────────────────────────────────────────────
  double get _livePnl {
    final entry = double.tryParse(_entryCtrl.text) ?? 0;
    final exit  = double.tryParse(_exitCtrl.text) ?? 0;
    final qty   = double.tryParse(_qtyCtrl.text)  ?? 0;
    return (exit - entry) * qty;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(addTradeProvider);

    ref.listen(addTradeProvider, (_, next) {
      if (next.success) context.pop();
      if (next.error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(next.error!), backgroundColor: AppTheme.loss),
        );
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Log Trade'),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.pop(),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton(
              onPressed: state.loading ? null : _submit,
              child: state.loading
                  ? const SizedBox(
                      height: 16, width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text(
                      'Save',
                      style: TextStyle(
                        color: AppTheme.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: Ds.page),
          children: [
            const SizedBox(height: 8),

            // ── Trade details ──────────────────────────────────────────────
            _SectionLabel('TRADE DETAILS'),
            const SizedBox(height: 12),
            TmTextField(
              controller: _symbolCtrl,
              label: 'Symbol',
              hint: 'NIFTY, BANKNIFTY, RELIANCE…',
              validator: (v) => v?.trim().isEmpty ?? true ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            EmotionChipSelector(
              label: 'TRADE TYPE',
              options: TradeType.values,
              selected: _tradeType,
              onSelected: (v) => setState(() => _tradeType = v),
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: TmTextField(
                  controller: _entryCtrl,
                  label: 'Entry',
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))],
                  validator: (v) => double.tryParse(v ?? '') == null ? 'Invalid' : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TmTextField(
                  controller: _exitCtrl,
                  label: 'Exit',
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))],
                  validator: (v) => double.tryParse(v ?? '') == null ? 'Invalid' : null,
                ),
              ),
            ]),
            const SizedBox(height: 12),
            TmTextField(
              controller: _qtyCtrl,
              label: 'Quantity / Lots',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))],
              validator: (v) => double.tryParse(v ?? '') == null ? 'Invalid' : null,
            ),

            // Live P&L
            if (_entryCtrl.text.isNotEmpty && _exitCtrl.text.isNotEmpty && _qtyCtrl.text.isNotEmpty)
              _PnlPreview(pnl: _livePnl),

            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: _TimeButton('Entry', _entryTime, () => _pickTime(true))),
              const SizedBox(width: 12),
              Expanded(child: _TimeButton('Exit', _exitTime, () => _pickTime(false))),
            ]),

            // ── Psychology ────────────────────────────────────────────────
            const SizedBox(height: 32),
            _SectionLabel('PSYCHOLOGY'),
            const SizedBox(height: 16),
            ConfidenceSlider(
              value: _confidence,
              onChanged: (v) => setState(() => _confidence = v),
            ),
            const SizedBox(height: 20),

            // Followed plan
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
                  _PlanButton('Yes', true, _followedPlan,
                      () => setState(() => _followedPlan = true)),
                  const SizedBox(width: 8),
                  _PlanButton('No', false, _followedPlan,
                      () => setState(() => _followedPlan = false)),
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

            // ── Screenshot & Notes ────────────────────────────────────────
            const SizedBox(height: 32),
            _SectionLabel('SCREENSHOT & NOTES'),
            const SizedBox(height: 12),
            _ScreenshotPicker(screenshot: _screenshot, onTap: _pickScreenshot),
            const SizedBox(height: 12),
            TmTextField(
              controller: _notesCtrl,
              label: 'Notes (optional)',
              hint: 'What happened? What did you learn?',
              maxLines: 3,
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

// ── Local widgets ──────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String title;
  const _SectionLabel(this.title);

  @override
  Widget build(BuildContext context) => Text(
        title,
        style: const TextStyle(
          color: AppTheme.textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      );
}

class _PnlPreview extends StatelessWidget {
  final double pnl;
  const _PnlPreview({required this.pnl});

  @override
  Widget build(BuildContext context) {
    final color = pnl > 0 ? AppTheme.profit : pnl < 0 ? AppTheme.loss : AppTheme.textSecondary;
    final sign = pnl >= 0 ? '+' : '';
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 28,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(Ds.rFull),
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ESTIMATED P&L',
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                ),
              ),
              Text(
                '$sign₹${pnl.toStringAsFixed(2)}',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimeButton extends StatelessWidget {
  final String label;
  final DateTime time;
  final VoidCallback onTap;

  const _TimeButton(this.label, this.time, this.onTap);

  @override
  Widget build(BuildContext context) {
    final timeStr =
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    final dateStr = '${time.day}/${time.month}/${time.year}';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.surfaceVariant,
          borderRadius: BorderRadius.circular(Ds.rMd),
        ),
        child: Row(
          children: [
            const Icon(Icons.access_time_rounded, color: AppTheme.textSecondary, size: 16),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  timeStr,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    letterSpacing: -0.2,
                  ),
                ),
                Text(dateStr, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanButton extends StatelessWidget {
  final String label;
  final bool value;
  final bool selected;
  final VoidCallback onTap;

  const _PlanButton(this.label, this.value, this.selected, this.onTap);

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
          border: Border.all(
            color: isActive ? color : Colors.transparent,
            width: 1.5,
          ),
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

class _ScreenshotPicker extends StatelessWidget {
  final File? screenshot;
  final VoidCallback onTap;

  const _ScreenshotPicker({required this.screenshot, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Ds.rLg),
        child: screenshot != null
            ? Image.file(screenshot!, height: 160, width: double.infinity, fit: BoxFit.cover)
            : Container(
                height: 120,
                decoration: BoxDecoration(
                  color: AppTheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(Ds.rLg),
                  border: Border.all(
                    color: AppTheme.border,
                    style: BorderStyle.solid,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(Ds.rMd),
                      ),
                      child: const Icon(Icons.add_photo_alternate_outlined,
                          color: AppTheme.textSecondary, size: 24),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Add screenshot',
                      style: TextStyle(color: AppTheme.textSecondary, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                    const Text(
                      'Tap to select from gallery',
                      style: TextStyle(color: AppTheme.textTertiary, fontSize: 11),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
