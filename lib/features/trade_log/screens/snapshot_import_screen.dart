import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:tradebuddy/core/constants/emotion_constants.dart';
import 'package:tradebuddy/core/theme/app_theme.dart';
import 'package:tradebuddy/core/utils/currency_formatter.dart';
import 'package:tradebuddy/data/models/trade_model.dart';
import 'package:tradebuddy/data/repositories/trade_repository.dart';
import 'package:tradebuddy/data/repositories/user_repository.dart';
import 'package:tradebuddy/data/services/broker_snapshot_service.dart';
import 'package:tradebuddy/features/auth/providers/auth_provider.dart';
import 'package:tradebuddy/features/trade_log/widgets/emotional_tag_sheet.dart';
import 'package:uuid/uuid.dart';

class SnapshotImportScreen extends ConsumerStatefulWidget {
  const SnapshotImportScreen({super.key});

  @override
  ConsumerState<SnapshotImportScreen> createState() => _SnapshotImportScreenState();
}

enum _Stage { input, loading, preview, importing }

class _SnapshotImportScreenState extends ConsumerState<SnapshotImportScreen> {
  final _urlCtrl = TextEditingController();
  _Stage _stage = _Stage.input;
  String? _error;
  String _loadingMsg = 'Loading page…';

  SnapshotResult? _result;
  Set<int> _selected = {};

  WebViewController? _webCtrl;
  bool _extractionStarted = false;

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  // ── Fetch ──────────────────────────────────────────────────────────────────

  Future<void> _fetch() async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) {
      setState(() => _error = 'Paste your broker\'s daily snapshot link above.');
      return;
    }
    if (!url.startsWith('http')) {
      setState(() => _error = 'Enter a valid URL starting with https://');
      return;
    }

    final broker = BrokerSnapshotService.detectBroker(url);
    if (broker == BrokerType.unknown) {
      setState(() => _error =
          'Unsupported URL. Paste a Dhan (get.dhan.co) or Zerodha/Sensibull (web.sensibull.com) share link.');
      return;
    }
    if (broker == BrokerType.angelOne) {
      setState(() => _error = 'Angel One support is coming soon.');
      return;
    }

    final brokerLabel = broker == BrokerType.zerodha ? 'Sensibull/Zerodha' : 'Dhan';
    setState(() {
      _stage = _Stage.loading;
      _error = null;
      _loadingMsg = 'Connecting to $brokerLabel…';
      _extractionStarted = false;
    });

    _webCtrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) => _scheduleExtraction(),
        onWebResourceError: (err) {
          // Only abort on the main frame failing — sub-resource errors are normal
          if ((err.isForMainFrame ?? false) && mounted && _stage == _Stage.loading) {
            setState(() {
              _stage = _Stage.input;
              _webCtrl = null;
              _extractionStarted = false;
              _error =
                  'Could not load the page (${err.description}). '
                  'Check your internet connection and try again.';
            });
          }
        },
      ))
      ..loadRequest(Uri.parse(url));

    setState(() {}); // trigger rebuild so WebView renders
  }

  // Give React time to fetch data and render, then try extraction up to 3x
  Future<void> _scheduleExtraction() async {
    if (!mounted || _stage != _Stage.loading || _extractionStarted) return;
    _extractionStarted = true;

    for (int attempt = 1; attempt <= 3; attempt++) {
      final waitSecs = attempt * 3; // 3s, 6s, 9s
      setState(() => _loadingMsg = 'Waiting for trades to render… (${waitSecs}s)');
      await Future.delayed(Duration(seconds: waitSecs ~/ attempt + 2));

      if (!mounted || _stage != _Stage.loading) return;
      setState(() => _loadingMsg = 'Extracting data… (attempt $attempt/3)');

      try {
        final raw = await _webCtrl!
            .runJavaScriptReturningResult(BrokerSnapshotService.extractJs);

        if (!mounted || _stage != _Stage.loading) return;

        // runJavaScriptReturningResult returns Object — convert safely
        final rawStr = _unwrapJsString(raw);
        final Map<String, dynamic> parsed = json.decode(rawStr);

        final result = BrokerSnapshotService.parseFromWebViewMap(
          parsed,
          _urlCtrl.text.trim(),
        );

        if (result.trades.isNotEmpty) {
          setState(() {
            _result = result;
            _selected = Set.from(List.generate(result.trades.length, (i) => i));
            _stage = _Stage.preview;
            _webCtrl = null;
          });
          return;
        }
      } catch (_) {
        // try again
      }
    }

    // All attempts exhausted
    if (mounted && _stage == _Stage.loading) {
      setState(() {
        _stage = _Stage.input;
        _webCtrl = null;
        _error =
            'Could not extract trades after waiting. '
            'The Dhan app\'s page format may have changed — '
            'please try the CSV import instead.';
      });
    }
  }

  // Unwrap the result from runJavaScriptReturningResult which varies by platform
  String _unwrapJsString(Object raw) {
    String s = raw.toString();
    // On Android the result is already a JSON string.
    // On iOS the string may be double-quoted: "\"...\""
    if (s.startsWith('"') && s.endsWith('"')) {
      try {
        final inner = json.decode(s);
        if (inner is String) return inner;
      } catch (_) {}
    }
    return s;
  }

  // ── Import ─────────────────────────────────────────────────────────────────

  Future<void> _importSelected() async {
    if (_result == null || _selected.isEmpty) return;

    final selectedTrades = _selected.map((i) => _result!.trades[i]).toList();
    final uid = ref.read(currentUserProvider)!.uid;

    final user = ref.read(currentUserModelProvider).valueOrNull;
    if (user != null && !user.isPremium) {
      final remaining = 20 - user.tradesThisMonth;
      if (selectedTrades.length > remaining) {
        _showLimitDialog(remaining);
        return;
      }
    }

    setState(() { _stage = _Stage.importing; });

    final savedTrades = <TradeModel>[];

    for (int i = 0; i < selectedTrades.length; i++) {
      final parsed = selectedTrades[i];
      if (!mounted) break;

      final tag = await showEmotionalTagSheet(context, parsed, i + 1, selectedTrades.length);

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
        content: Text('${savedTrades.length} trades imported!'),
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

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Import from Link'),
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => context.pop()),
        actions: [
          if (_stage == _Stage.preview && _selected.isNotEmpty)
            TextButton(
              onPressed: _importSelected,
              child: Text(
                'Import ${_selected.length}',
                style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
      body: switch (_stage) {
        _Stage.input => _UrlInput(
            controller: _urlCtrl,
            error: _error,
            onPaste: _paste,
            onFetch: _fetch,
          ),
        _Stage.loading => _LoadingView(message: _loadingMsg, webCtrl: _webCtrl),
        _Stage.preview => _TradePreview(
            result: _result!,
            selected: _selected,
            onToggle: (i) => setState(() {
              _selected.contains(i) ? _selected.remove(i) : _selected.add(i);
            }),
            onSelectAll: () => setState(
              () => _selected = Set.from(List.generate(_result!.trades.length, (i) => i)),
            ),
            onClear: () => setState(() => _selected.clear()),
            onRetry: () => setState(() { _stage = _Stage.input; _result = null; _error = null; }),
          ),
        _Stage.importing => const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Saving trades…', style: TextStyle(color: AppTheme.textSecondary)),
              ],
            ),
          ),
      },
    );
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && mounted) {
      setState(() { _urlCtrl.text = data!.text!.trim(); _error = null; });
    }
  }
}

// ── Loading view — WebView renders full-size behind overlay ───────────────────

class _LoadingView extends StatelessWidget {
  final String message;
  final WebViewController? webCtrl;

  const _LoadingView({required this.message, required this.webCtrl});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // WebView at full size so React renders properly
        if (webCtrl != null) WebViewWidget(controller: webCtrl!),

        // Opaque overlay so user doesn't see the half-rendered page
        Container(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: Center(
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
                  const Text(
                    'Connecting to broker',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
                  ),
                  const SizedBox(height: 8),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: Text(
                      message,
                      key: ValueKey(message),
                      style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 32),
                  const Text(
                    'This takes 5–15 seconds while the page renders.',
                    style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── URL input ─────────────────────────────────────────────────────────────────

class _UrlInput extends StatelessWidget {
  final TextEditingController controller;
  final String? error;
  final VoidCallback onPaste;
  final VoidCallback onFetch;

  const _UrlInput({
    required this.controller,
    this.error,
    required this.onPaste,
    required this.onFetch,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(Ds.md),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.06),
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
                  child: const Icon(Icons.link_rounded, color: AppTheme.primary, size: 22),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Paste your daily P&L link',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Share your daily snapshot from Dhan — trades auto-fill.',
                        style: TextStyle(color: AppTheme.textSecondary, fontSize: 12, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),
          const Text('Supported brokers',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 12),
          _BrokerRow(name: 'Dhan', available: true),
          const SizedBox(height: 8),
          _BrokerRow(name: 'Zerodha (via Sensibull)', available: true),
          const SizedBox(height: 8),
          _BrokerRow(name: 'Angel One', available: false),

          const SizedBox(height: 32),
          const Text('Snapshot link',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  decoration: InputDecoration(
                    hintText: 'https://get.dhan.co/… or https://web.sensibull.com/…',
                    hintStyle: const TextStyle(color: AppTheme.textSecondary),
                    filled: true,
                    fillColor: AppTheme.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(Ds.rLg),
                      borderSide: const BorderSide(color: AppTheme.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(Ds.rLg),
                      borderSide: const BorderSide(color: AppTheme.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(Ds.rLg),
                      borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
                    ),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  ),
                  keyboardType: TextInputType.url,
                  onSubmitted: (_) => onFetch(),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filled(
                onPressed: onPaste,
                icon: const Icon(Icons.content_paste_rounded, size: 20),
                tooltip: 'Paste from clipboard',
                style: IconButton.styleFrom(
                  backgroundColor: AppTheme.surfaceVariant,
                  foregroundColor: AppTheme.textPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(Ds.rLg),
                  ),
                  minimumSize: const Size(50, 50),
                ),
              ),
            ],
          ),

          if (error != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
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
                            color: AppTheme.loss, fontSize: 13, height: 1.4)),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: onFetch,
            icon: const Icon(Icons.download_rounded, size: 20),
            label: const Text('Fetch Trades'),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 50),
            ),
          ),

          const SizedBox(height: 36),
          _HowTo(),
        ],
      ),
    );
  }
}

class _BrokerRow extends StatelessWidget {
  final String name;
  final bool available;
  const _BrokerRow({required this.name, required this.available});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(Ds.rLg),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        children: [
          Icon(
            available ? Icons.check_circle_rounded : Icons.schedule_rounded,
            color: available ? AppTheme.profit : AppTheme.textSecondary,
            size: 20,
          ),
          const SizedBox(width: 12),
          Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          if (!available) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppTheme.surfaceVariant,
                borderRadius: BorderRadius.circular(Ds.rSm),
              ),
              child: const Text('Coming soon',
                  style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 10,
                      fontWeight: FontWeight.w600)),
            ),
          ],
        ],
      ),
    );
  }
}

class _HowTo extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('How to get your daily link',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 14),
        const Text('Dhan',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13,
                color: AppTheme.textSecondary)),
        const SizedBox(height: 8),
        _Step(1, 'Open Dhan app → tap "P&L" → "Today\'s Summary"'),
        _Step(2, 'Tap the share icon and copy the link'),
        const SizedBox(height: 12),
        const Text('Zerodha (via Sensibull)',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13,
                color: AppTheme.textSecondary)),
        const SizedBox(height: 8),
        _Step(1, 'Open Sensibull → go to "Verified P&L"'),
        _Step(2, 'Share your verified P&L link (web.sensibull.com/verified-pnl/…)'),
        const SizedBox(height: 4),
        _Step(3, 'Paste the link above and tap "Fetch Trades"'),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  final int number;
  final String text;
  const _Step(this.number, this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24, height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Text('$number',
                style: const TextStyle(
                    color: AppTheme.primary, fontSize: 12, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(text,
                  style: const TextStyle(
                      color: AppTheme.textSecondary, fontSize: 13, height: 1.4)),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Trade preview ─────────────────────────────────────────────────────────────

class _TradePreview extends StatelessWidget {
  final SnapshotResult result;
  final Set<int> selected;
  final ValueChanged<int> onToggle;
  final VoidCallback onSelectAll;
  final VoidCallback onClear;
  final VoidCallback onRetry;

  const _TradePreview({
    required this.result,
    required this.selected,
    required this.onToggle,
    required this.onSelectAll,
    required this.onClear,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final totalPnl =
        selected.map((i) => result.trades[i].pnl).fold(0.0, (a, b) => a + b);

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          decoration: const BoxDecoration(
            color: AppTheme.surface,
            border: Border(bottom: BorderSide(color: AppTheme.border)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Icon(Icons.link_rounded,
                              size: 14, color: AppTheme.textSecondary),
                          const SizedBox(width: 5),
                          Text(_brokerLabel(result.broker),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          if (result.traderName != null) ...[
                            const Text(' · ',
                                style: TextStyle(color: AppTheme.textSecondary)),
                            Flexible(
                              child: Text(result.traderName!,
                                  style: const TextStyle(
                                      color: AppTheme.textSecondary, fontSize: 13),
                                  overflow: TextOverflow.ellipsis),
                            ),
                          ],
                        ]),
                        Text(
                          '${result.trades.length} closed trades · ${_fmtDate(result.date)}',
                          style: const TextStyle(
                              color: AppTheme.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  TextButton(onPressed: onRetry, child: const Text('Change link')),
                ],
              ),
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
                        fontSize: 13,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: result.trades.length,
            separatorBuilder: (_, _) => const SizedBox(height: 6),
            itemBuilder: (ctx, i) {
              final t = result.trades[i];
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
                    borderRadius: BorderRadius.circular(Ds.rLg),
                    border: Border.all(
                      color: isSelected ? AppTheme.primary : AppTheme.border,
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: 20, height: 20,
                        decoration: BoxDecoration(
                          color: isSelected ? AppTheme.primary : Colors.transparent,
                          borderRadius: BorderRadius.circular(Ds.rSm),
                          border: Border.all(
                            color: isSelected ? AppTheme.primary : AppTheme.border,
                          ),
                        ),
                        child: isSelected
                            ? const Icon(Icons.check, size: 14, color: Colors.white)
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

  String _brokerLabel(BrokerType b) => switch (b) {
        BrokerType.dhan => 'Dhan',
        BrokerType.zerodha => 'Zerodha',
        BrokerType.angelOne => 'Angel One',
        BrokerType.unknown => 'Unknown',
      };

  String _fmtDate(DateTime d) {
    const m = [
      'Jan','Feb','Mar','Apr','May','Jun',
      'Jul','Aug','Sep','Oct','Nov','Dec'
    ];
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }
}
