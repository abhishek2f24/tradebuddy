import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:tradebuddy/core/constants/emotion_constants.dart';
import 'package:tradebuddy/core/theme/app_theme.dart';
import 'package:tradebuddy/core/utils/currency_formatter.dart';
import 'package:tradebuddy/data/models/trade_model.dart';
import 'package:tradebuddy/data/repositories/trade_repository.dart';
import 'package:tradebuddy/data/repositories/user_repository.dart';
import 'package:tradebuddy/data/services/csv_parser_service.dart';
import 'package:tradebuddy/features/auth/providers/auth_provider.dart';
import 'package:tradebuddy/features/trade_log/widgets/emotional_tag_sheet.dart';
import 'package:uuid/uuid.dart';

class CsvImportScreen extends ConsumerStatefulWidget {
  const CsvImportScreen({super.key});

  @override
  ConsumerState<CsvImportScreen> createState() => _CsvImportScreenState();
}

class _CsvImportScreenState extends ConsumerState<CsvImportScreen> {
  List<ParsedTrade>? _parsedTrades;
  Set<int> _selected = {};
  bool _loading = false;
  String? _error;
  String? _fileName;

  Future<void> _pickFile() async {
    setState(() { _error = null; _parsedTrades = null; });
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
        allowMultiple: false,
      );
      if (result == null || result.files.isEmpty) return;

      final path = result.files.first.path;
      if (path == null) return;

      setState(() { _loading = true; _fileName = result.files.first.name; });

      final trades = await CsvParserService.parse(File(path));
      if (trades.isEmpty) {
        setState(() {
          _error = 'No valid trades found in this file. '
              'Check the format matches TraderMind, Zerodha, or Upstox trade book.';
          _loading = false;
        });
        return;
      }

      setState(() {
        _parsedTrades = trades;
        _selected = Set.from(List.generate(trades.length, (i) => i));
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _downloadTemplate() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/traderMind_template.csv');
      await file.writeAsString(CsvParserService.templateCsv);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Template saved to: ${file.path}'),
          backgroundColor: AppTheme.primary,
          duration: const Duration(seconds: 4),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.loss),
      );
    }
  }

  Future<void> _importSelected() async {
    if (_parsedTrades == null || _selected.isEmpty) return;

    final selectedTrades = _selected.map((i) => _parsedTrades![i]).toList();
    final uid = ref.read(currentUserProvider)!.uid;

    // Check free tier limit
    final user = ref.read(currentUserModelProvider).valueOrNull;
    if (user != null && !user.isPremium) {
      final remaining = 20 - user.tradesThisMonth;
      if (selectedTrades.length > remaining) {
        _showLimitDialog(remaining);
        return;
      }
    }

    setState(() { _loading = true; _error = null; });

    final savedTrades = <TradeModel>[];

    for (int i = 0; i < selectedTrades.length; i++) {
      final parsed = selectedTrades[i];

      if (!mounted) break;

      // Show emotional tagging sheet for each trade
      final tag = await showEmotionalTagSheet(context, parsed, i + 1, selectedTrades.length);

      // null means skipped — still import with defaults
      final tradeId = const Uuid().v4();
      savedTrades.add(TradeModel(
        id: tradeId,
        userId: uid,
        symbol: parsed.symbol,
        tradeType: parsed.tradeType,
        entryPrice: parsed.entryPrice,
        exitPrice: parsed.exitPrice,
        quantity: parsed.quantity,
        entryTime: parsed.entryTime,
        exitTime: parsed.exitTime,
        notes: parsed.notes,
        confidenceLevel: tag?.confidenceLevel ?? 5,
        followedPlan: tag?.followedPlan ?? true,
        rulingEmotion: tag?.rulingEmotion ?? RulingEmotion.calm,
        mistakeType: tag?.mistakeType ?? MistakeType.none,
        createdAt: DateTime.now(),
      ));
    }

    // Save all to Firestore
    final repo = ref.read(tradeRepositoryProvider);
    final userRepo = ref.read(userRepositoryProvider);
    for (final trade in savedTrades) {
      await repo.addTrade(trade);
      await userRepo.incrementTradeCount();
    }

    if (!mounted) return;
    setState(() => _loading = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${savedTrades.length} trades imported successfully!'),
        backgroundColor: AppTheme.profit,
      ),
    );
    context.pop();
  }

  void _showLimitDialog(int remaining) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Free limit'),
        content: Text(
          'You can import $remaining more trade${remaining == 1 ? "" : "s"} this month. '
          'Upgrade to Premium for unlimited imports.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
          ElevatedButton(
            onPressed: () { Navigator.pop(context); context.push('/premium'); },
            child: const Text('Upgrade'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Import Trades'),
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => context.pop()),
        actions: [
          if (_parsedTrades != null && _selected.isNotEmpty)
            TextButton(
              onPressed: _loading ? null : _importSelected,
              child: Text(
                'Import ${_selected.length}',
                style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Processing...', style: TextStyle(color: AppTheme.textSecondary)),
                ],
              ),
            )
          : _parsedTrades == null
              ? _UploadPrompt(
                  error: _error,
                  onPick: _pickFile,
                  onDownloadTemplate: _downloadTemplate,
                )
              : _TradePreview(
                  trades: _parsedTrades!,
                  fileName: _fileName ?? 'trades.csv',
                  selected: _selected,
                  onToggle: (i) => setState(() {
                    _selected.contains(i) ? _selected.remove(i) : _selected.add(i);
                  }),
                  onSelectAll: () => setState(() {
                    _selected = Set.from(List.generate(_parsedTrades!.length, (i) => i));
                  }),
                  onClear: () => setState(() => _selected.clear()),
                  onReupload: _pickFile,
                ),
    );
  }
}

// ─── Upload prompt ────────────────────────────────────────────────────────────

class _UploadPrompt extends StatelessWidget {
  final String? error;
  final VoidCallback onPick;
  final VoidCallback onDownloadTemplate;

  const _UploadPrompt({this.error, required this.onPick, required this.onDownloadTemplate});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Supported formats
          const Text('Supported formats',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 12),
          _FormatCard(
            icon: Icons.table_chart_outlined,
            title: 'TraderMind Template',
            subtitle: 'Download our template, fill it in Excel/Sheets, upload',
            badge: 'RECOMMENDED',
          ),
          const SizedBox(height: 8),
          _FormatCard(
            icon: Icons.account_balance_outlined,
            title: 'Zerodha Trade Book',
            subtitle: 'Console → Reports → Trade Book → Download CSV',
          ),
          const SizedBox(height: 8),
          _FormatCard(
            icon: Icons.account_balance_outlined,
            title: 'Upstox Trade Book',
            subtitle: 'Reports → Trade Book → Export CSV',
          ),
          const SizedBox(height: 32),

          if (error != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.loss.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.loss.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: AppTheme.loss, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text(error!, style: const TextStyle(color: AppTheme.loss))),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          ElevatedButton.icon(
            onPressed: onPick,
            icon: const Icon(Icons.upload_file),
            label: const Text('Upload CSV'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onDownloadTemplate,
            icon: const Icon(Icons.download_outlined),
            label: const Text('Download Template'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 50),
              foregroundColor: AppTheme.primary,
              side: const BorderSide(color: AppTheme.primary),
            ),
          ),
          const SizedBox(height: 24),
          const _HowToSection(),
        ],
      ),
    );
  }
}

class _FormatCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? badge;

  const _FormatCard({required this.icon, required this.title, required this.subtitle, this.badge});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppTheme.primary, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                  if (badge != null) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppTheme.primary,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(badge!,
                          style: const TextStyle(
                              color: Colors.black, fontSize: 9, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ]),
                Text(subtitle,
                    style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HowToSection extends StatelessWidget {
  const _HowToSection();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('How to export from Zerodha',
            style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        _Step('1', 'Open Zerodha Console → Reports → Trade Book'),
        _Step('2', 'Select date range → Click "Download"'),
        _Step('3', 'Upload the downloaded CSV here'),
        const SizedBox(height: 16),
        const Text('How to export from Upstox',
            style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        _Step('1', 'Open Upstox App → Reports → Trade History'),
        _Step('2', 'Select date range → Export → CSV'),
        _Step('3', 'Upload the downloaded CSV here'),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  final String number;
  final String text;
  const _Step(this.number, this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 20, height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Text(number,
                style: const TextStyle(color: AppTheme.primary, fontSize: 11, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13))),
        ],
      ),
    );
  }
}

// ─── Trade preview list ───────────────────────────────────────────────────────

class _TradePreview extends StatelessWidget {
  final List<ParsedTrade> trades;
  final String fileName;
  final Set<int> selected;
  final ValueChanged<int> onToggle;
  final VoidCallback onSelectAll;
  final VoidCallback onClear;
  final VoidCallback onReupload;

  const _TradePreview({
    required this.trades,
    required this.fileName,
    required this.selected,
    required this.onToggle,
    required this.onSelectAll,
    required this.onClear,
    required this.onReupload,
  });

  @override
  Widget build(BuildContext context) {
    final totalPnl = selected
        .map((i) => trades[i].pnl)
        .fold(0.0, (a, b) => a + b);

    return Column(
      children: [
        // Summary bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: const BoxDecoration(
            color: AppTheme.surface,
            border: Border(bottom: BorderSide(color: AppTheme.border)),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(fileName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis),
                        Text('${trades.length} trades found',
                            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                      ],
                    ),
                  ),
                  TextButton(onPressed: onReupload, child: const Text('Change file')),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  TextButton(onPressed: onSelectAll, child: const Text('Select all')),
                  TextButton(onPressed: onClear, child: const Text('Clear')),
                  const Spacer(),
                  if (selected.isNotEmpty)
                    Text(
                      '${selected.length} selected · ${formatPnl(totalPnl)}',
                      style: TextStyle(
                        color: totalPnl >= 0 ? AppTheme.profit : AppTheme.loss,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),

        // Trade list
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: trades.length,
            separatorBuilder: (_, _) => const SizedBox(height: 6),
            itemBuilder: (ctx, i) {
              final t = trades[i];
              final isSelected = selected.contains(i);
              final pnlColor = t.pnl >= 0 ? AppTheme.profit : AppTheme.loss;

              return GestureDetector(
                onTap: () => onToggle(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppTheme.primary.withValues(alpha: 0.06)
                        : AppTheme.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected ? AppTheme.primary : AppTheme.border,
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      // Checkbox
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: 20, height: 20,
                        decoration: BoxDecoration(
                          color: isSelected ? AppTheme.primary : Colors.transparent,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: isSelected ? AppTheme.primary : AppTheme.border,
                          ),
                        ),
                        child: isSelected
                            ? const Icon(Icons.check, size: 14, color: Colors.black)
                            : null,
                      ),
                      const SizedBox(width: 12),
                      // Trade info
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Text(t.symbol,
                                  style: const TextStyle(fontWeight: FontWeight.bold)),
                              const SizedBox(width: 6),
                              Text(t.tradeType,
                                  style: const TextStyle(
                                      color: AppTheme.textSecondary, fontSize: 11)),
                            ]),
                            Text(
                              '${t.entryTime.day}/${t.entryTime.month}  '
                              '${t.entryTime.hour.toString().padLeft(2, "0")}:'
                              '${t.entryTime.minute.toString().padLeft(2, "0")}',
                              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      // P&L
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(formatPnl(t.pnl),
                              style: TextStyle(
                                  color: pnlColor, fontWeight: FontWeight.bold)),
                          Text('${t.entryPrice} → ${t.exitPrice}',
                              style: const TextStyle(
                                  color: AppTheme.textSecondary, fontSize: 11)),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
