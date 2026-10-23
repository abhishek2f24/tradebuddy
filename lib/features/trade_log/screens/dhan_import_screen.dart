import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tradebuddy/core/constants/emotion_constants.dart';
import 'package:tradebuddy/core/theme/app_theme.dart';
import 'package:tradebuddy/core/utils/currency_formatter.dart';
import 'package:tradebuddy/data/models/trade_model.dart';
import 'package:tradebuddy/data/repositories/trade_repository.dart';
import 'package:tradebuddy/data/repositories/user_repository.dart';
import 'package:tradebuddy/data/services/csv_parser_service.dart';
import 'package:tradebuddy/data/services/dhan_api_service.dart';
import 'package:tradebuddy/data/services/dhan_auth_service.dart';
import 'package:tradebuddy/features/auth/providers/auth_provider.dart';
import 'package:tradebuddy/features/trade_log/widgets/emotional_tag_sheet.dart';
import 'package:uuid/uuid.dart';

enum _Stage { fetching, preview, importing }

class DhanImportScreen extends ConsumerStatefulWidget {
  const DhanImportScreen({super.key});

  @override
  ConsumerState<DhanImportScreen> createState() => _DhanImportScreenState();
}

class _DhanImportScreenState extends ConsumerState<DhanImportScreen> {
  _Stage _stage = _Stage.fetching;
  DateTime _date = DateTime.now();
  List<ParsedTrade> _trades = [];
  Set<int> _selected = {};
  String? _error;
  String? _userName;

  @override
  void initState() {
    super.initState();
    _loadUser();
    _fetchTrades();
  }

  Future<void> _loadUser() async {
    final name = await DhanAuthService.getUserName();
    if (mounted && name != null) setState(() => _userName = name);
  }

  Future<void> _fetchTrades() async {
    setState(() { _stage = _Stage.fetching; _error = null; });

    try {
      final today = DateTime.now();
      final isToday = _date.year == today.year &&
          _date.month == today.month &&
          _date.day == today.day;

      final trades = isToday
          ? await DhanApiService.fetchTodayTrades()
          : await DhanApiService.fetchTradesForDate(_date);

      if (!mounted) return;

      if (trades.isEmpty) {
        setState(() {
          _stage = _Stage.preview; // stay on preview so they can pick a different date
          _trades = [];
          _selected = {};
          _error = 'No closed trades found for ${_fmtDate(_date)}. '
              'If markets were open, try a different date or check after 3:30 PM.';
        });
        return;
      }

      setState(() {
        _trades = trades;
        _selected = Set.from(List.generate(trades.length, (i) => i));
        _stage = _Stage.preview;
      });
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceAll('Exception: ', '');
      final isAuthError = msg.contains('expired') || msg.contains('session');

      setState(() { _stage = _Stage.preview; _trades = []; _error = msg; });

      if (isAuthError && mounted) {
        // Token expired — send them back to reconnect
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Dhan session expired. Please reconnect.'),
            action: SnackBarAction(
              label: 'Reconnect',
              onPressed: () => context.pushReplacement('/dhan-connect'),
            ),
          ),
        );
      }
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now().subtract(const Duration(days: 90)),
      lastDate: DateTime.now(),
      helpText: 'Select trade date',
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: ColorScheme.dark(
            primary: AppTheme.primary,
            surface: AppTheme.surface,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _date = picked);
    _fetchTrades();
  }

  Future<void> _importSelected() async {
    if (_trades.isEmpty || _selected.isEmpty) return;

    final selectedTrades = _selected.map((i) => _trades[i]).toList();
    final uid = ref.read(currentUserProvider)!.uid;

    final user = ref.read(currentUserModelProvider).valueOrNull;
    if (user != null && !user.isPremium) {
      final remaining = 20 - user.tradesThisMonth;
      if (selectedTrades.length > remaining) {
        _showLimitDialog(remaining);
        return;
      }
    }

    setState(() => _stage = _Stage.importing);

    final savedTrades = <TradeModel>[];
    for (int i = 0; i < selectedTrades.length; i++) {
      final parsed = selectedTrades[i];
      if (!mounted) break;

      final tag = await showEmotionalTagSheet(
          context, parsed, i + 1, selectedTrades.length);

      savedTrades.add(TradeModel(
        id: const Uuid().v4(),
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

    final repo = ref.read(tradeRepositoryProvider);
    final userRepo = ref.read(userRepositoryProvider);
    for (final trade in savedTrades) {
      await repo.addTrade(trade);
      await userRepo.incrementTradeCount();
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
            '${savedTrades.length} trade${savedTrades.length == 1 ? '' : 's'} imported!'),
        backgroundColor: AppTheme.profit,
      ),
    );
    context.pop();
  }

  Future<void> _disconnect() async {
    await DhanAuthService.clearSession();
    if (!mounted) return;
    context.pushReplacement('/dhan-connect');
  }

  void _showLimitDialog(int remaining) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Free limit reached'),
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
        title: const Text('Import from Dhan'),
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => context.pop()),
        actions: [
          if (_stage == _Stage.preview)
            IconButton(
              icon: const Icon(Icons.calendar_today_rounded, size: 20),
              tooltip: 'Change date',
              onPressed: _pickDate,
            ),
          if (_stage == _Stage.preview && _selected.isNotEmpty)
            TextButton(
              onPressed: _importSelected,
              child: Text(
                'Import ${_selected.length}',
                style: const TextStyle(
                    color: AppTheme.primary, fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
      body: switch (_stage) {
        _Stage.fetching => _FetchingView(date: _date),
        _Stage.preview => _PreviewView(
            trades: _trades,
            selected: _selected,
            date: _date,
            userName: _userName,
            error: _error,
            onToggle: (i) => setState(() {
              _selected.contains(i)
                  ? _selected.remove(i)
                  : _selected.add(i);
            }),
            onSelectAll: () => setState(() =>
                _selected = Set.from(List.generate(_trades.length, (i) => i))),
            onClear: () => setState(() => _selected.clear()),
            onRefresh: _fetchTrades,
            onPickDate: _pickDate,
            onDisconnect: _disconnect,
            onImport: _importSelected,
          ),
        _Stage.importing => const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Saving trades…',
                    style: TextStyle(color: AppTheme.textSecondary)),
              ],
            ),
          ),
      },
    );
  }

  String _fmtDate(DateTime d) {
    const m = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }
}

// ── Fetching ──────────────────────────────────────────────────────────────────

class _FetchingView extends StatelessWidget {
  final DateTime date;
  const _FetchingView({required this.date});

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final isToday = date.year == today.year &&
        date.month == today.month &&
        date.day == today.day;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72, height: 72,
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(Ds.rXl),
              ),
              child: const Padding(
                padding: EdgeInsets.all(18),
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
            ),
            const SizedBox(height: 24),
            const Text('Fetching trades',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
            const SizedBox(height: 8),
            Text(
              isToday ? 'Loading today\'s closed positions…' : 'Loading trade history…',
              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Preview ───────────────────────────────────────────────────────────────────

class _PreviewView extends StatelessWidget {
  final List<ParsedTrade> trades;
  final Set<int> selected;
  final DateTime date;
  final String? userName;
  final String? error;
  final ValueChanged<int> onToggle;
  final VoidCallback onSelectAll;
  final VoidCallback onClear;
  final VoidCallback onRefresh;
  final VoidCallback onPickDate;
  final VoidCallback onDisconnect;
  final VoidCallback onImport;

  const _PreviewView({
    required this.trades,
    required this.selected,
    required this.date,
    this.userName,
    this.error,
    required this.onToggle,
    required this.onSelectAll,
    required this.onClear,
    required this.onRefresh,
    required this.onPickDate,
    required this.onDisconnect,
    required this.onImport,
  });

  @override
  Widget build(BuildContext context) {
    final totalPnl =
        selected.map((i) => trades[i].pnl).fold(0.0, (a, b) => a + b);

    return Column(
      children: [
        // Header bar
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          decoration: const BoxDecoration(
            color: AppTheme.surface,
            border: Border(bottom: BorderSide(color: AppTheme.border)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(Ds.rSm),
                  ),
                  child: const Icon(Icons.account_balance_rounded,
                      size: 14, color: AppTheme.primary),
                ),
                const SizedBox(width: 8),
                Text(
                  userName != null ? 'Dhan · $userName' : 'Dhan',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: onPickDate,
                  icon: const Icon(Icons.calendar_today_rounded, size: 14),
                  label: Text(_fmtDate(date),
                      style: const TextStyle(fontSize: 12)),
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.textSecondary,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  tooltip: 'Refresh',
                  onPressed: onRefresh,
                  color: AppTheme.textSecondary,
                  visualDensity: VisualDensity.compact,
                ),
              ]),
              if (trades.isNotEmpty)
                Row(children: [
                  TextButton(
                      onPressed: onSelectAll,
                      child: const Text('All',
                          style: TextStyle(fontSize: 12))),
                  TextButton(
                      onPressed: onClear,
                      child: const Text('None',
                          style: TextStyle(fontSize: 12))),
                  const Spacer(),
                  if (selected.isNotEmpty)
                    Text(
                      '${selected.length} selected · ${formatPnl(totalPnl)}',
                      style: TextStyle(
                        color: totalPnl >= 0 ? AppTheme.profit : AppTheme.loss,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                ]),
            ],
          ),
        ),

        // Error banner
        if (error != null)
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.loss.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(Ds.rMd),
              border: Border.all(color: AppTheme.loss.withValues(alpha: 0.25)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.error_outline, color: AppTheme.loss, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(error!,
                      style: const TextStyle(
                          color: AppTheme.loss, fontSize: 12, height: 1.4)),
                ),
              ],
            ),
          ),

        // Empty state
        if (trades.isEmpty && error == null)
          const Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.inbox_rounded,
                      color: AppTheme.textSecondary, size: 48),
                  SizedBox(height: 12),
                  Text('No closed trades',
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textSecondary)),
                  SizedBox(height: 6),
                  Text(
                    'Trades appear here once positions\nare squared off.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: AppTheme.textSecondary, fontSize: 12, height: 1.5),
                  ),
                ],
              ),
            ),
          ),

        // Trade list
        if (trades.isNotEmpty)
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: trades.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (_, i) {
                final t = trades[i];
                final isSel = selected.contains(i);
                final pnlColor = t.pnl >= 0 ? AppTheme.profit : AppTheme.loss;

                return GestureDetector(
                  onTap: () => onToggle(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isSel
                          ? AppTheme.primary.withValues(alpha: 0.06)
                          : AppTheme.surface,
                      borderRadius: BorderRadius.circular(Ds.rLg),
                      border: Border.all(
                        color: isSel ? AppTheme.primary : AppTheme.border,
                        width: isSel ? 1.5 : 1,
                      ),
                    ),
                    child: Row(children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        width: 20, height: 20,
                        decoration: BoxDecoration(
                          color: isSel ? AppTheme.primary : Colors.transparent,
                          borderRadius: BorderRadius.circular(Ds.rSm),
                          border: Border.all(
                            color: isSel ? AppTheme.primary : AppTheme.border,
                          ),
                        ),
                        child: isSel
                            ? const Icon(Icons.check, size: 13, color: Colors.white)
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Flexible(
                                child: Text(t.symbol,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold, fontSize: 13),
                                    overflow: TextOverflow.ellipsis),
                              ),
                              const SizedBox(width: 6),
                              Text(t.tradeType,
                                  style: const TextStyle(
                                      color: AppTheme.textSecondary, fontSize: 11)),
                            ]),
                            Text(
                              '${t.entryPrice} → ${t.exitPrice}  ×${t.quantity.toInt()}',
                              style: const TextStyle(
                                  color: AppTheme.textSecondary, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      Text(formatPnl(t.pnl),
                          style: TextStyle(
                              color: pnlColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 14)),
                    ]),
                  ),
                );
              },
            ),
          ),

        // Bottom import bar (visible when trades exist)
        if (trades.isNotEmpty && selected.isNotEmpty)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: ElevatedButton.icon(
                onPressed: onImport,
                icon: const Icon(Icons.download_rounded, size: 20),
                label: Text('Import ${selected.length} trade${selected.length == 1 ? '' : 's'}'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 52),
                ),
              ),
            ),
          ),

        // Disconnect link
        if (trades.isEmpty || error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: TextButton(
              onPressed: onDisconnect,
              child: const Text('Disconnect Dhan account',
                  style: TextStyle(
                      color: AppTheme.textSecondary, fontSize: 12)),
            ),
          ),
      ],
    );
  }

  String _fmtDate(DateTime d) {
    const m = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${d.day} ${m[d.month - 1]}';
  }
}
