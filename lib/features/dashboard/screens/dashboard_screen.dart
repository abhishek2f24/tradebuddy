import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tradebuddy/core/theme/app_theme.dart';
import 'package:tradebuddy/core/utils/currency_formatter.dart';
import 'package:tradebuddy/data/repositories/user_repository.dart';
import 'package:tradebuddy/data/services/dhan_auth_service.dart';
import 'package:tradebuddy/features/dashboard/providers/dashboard_provider.dart';
import 'package:tradebuddy/features/dashboard/widgets/trade_list_tile.dart';
import 'package:tradebuddy/shared/widgets/staggered_item.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserModelProvider).valueOrNull;
    final stats = ref.watch(todayStatsProvider);
    final allTrades = ref.watch(allTradesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('TraderMind'),
        actions: [
          if (user != null && !user.isPremium)
            IconButton(
              onPressed: () => context.push('/premium'),
              icon: const Icon(Icons.workspace_premium_rounded, color: AppTheme.amber, size: 22),
              tooltip: 'Go Premium',
            ),
          _DhanImportButton(),
          IconButton(
            icon: const Icon(Icons.upload_file_outlined, size: 22),
            tooltip: 'Import CSV',
            onPressed: () => context.push('/csv-import'),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined, size: 22),
            onPressed: () => context.go('/settings'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        color: AppTheme.primary,
        onRefresh: () async => ref.invalidate(allTradesProvider),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Ds.page, 8, Ds.page, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Streak + usage chips
                    if (user != null)
                      _StatusRow(
                        streak: user.currentStreak,
                        tradesUsed: user.tradesThisMonth,
                        isPremium: user.isPremium,
                      ),

                    const SizedBox(height: 28),

                    // P&L hero — entrance + counter
                    _EntranceSlide(
                      delay: 60,
                      child: _PnlHero(stats: stats),
                    ),

                    const SizedBox(height: 28),

                    // Stats row
                    _EntranceSlide(
                      delay: 140,
                      child: _StatsRow(stats: stats),
                    ),

                    const SizedBox(height: 32),

                    // Section header
                    _EntranceSlide(
                      delay: 200,
                      child: const Text(
                        'Recent trades',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            ),

            // Trade list
            allTrades.when(
              loading: () => const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(top: 48),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
              error: (e, _) => SliverToBoxAdapter(
                child: Center(child: Text('Error: $e')),
              ),
              data: (trades) {
                if (trades.isEmpty) {
                  return const SliverToBoxAdapter(child: _EmptyState());
                }
                return SliverPadding(
                  padding: const EdgeInsets.only(top: 8),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => StaggeredItem(
                        index: i,
                        baseDelayMs: 220,
                        child: TradeListTile(trade: trades[i]),
                      ),
                      childCount: trades.length,
                    ),
                  ),
                );
              },
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 110)),
          ],
        ),
      ),
    );
  }
}

// ── Entrance animation wrapper ─────────────────────────────────────────────────

class _EntranceSlide extends StatelessWidget {
  final int delay;
  final Widget child;
  const _EntranceSlide({required this.delay, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 400 + delay),
      curve: Interval(delay / (400.0 + delay), 1.0, curve: Curves.easeOutCubic),
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, (1 - t) * 18), child: child),
      ),
      child: child,
    );
  }
}

// ── Status row ────────────────────────────────────────────────────────────────

class _StatusRow extends StatelessWidget {
  final int streak;
  final int tradesUsed;
  final bool isPremium;

  const _StatusRow({
    required this.streak,
    required this.tradesUsed,
    required this.isPremium,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (streak > 0) ...[
          _Chip(
            label: '🔥 $streak day streak',
            bg: AppTheme.primary.withValues(alpha: 0.12),
            fg: AppTheme.primary,
          ),
          const SizedBox(width: 8),
        ],
        if (!isPremium)
          _Chip(
            label: '$tradesUsed / 20 trades',
            bg: AppTheme.surfaceVariant,
            fg: AppTheme.textSecondary,
          ),
        if (isPremium)
          _Chip(
            label: '⭐ Premium',
            bg: AppTheme.amber.withValues(alpha: 0.12),
            fg: AppTheme.amber,
          ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;

  const _Chip({required this.label, required this.bg, required this.fg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(Ds.rFull),
      ),
      child: Text(label, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

// ── P&L hero ─────────────────────────────────────────────────────────────────

class _PnlHero extends StatelessWidget {
  final DashboardStats stats;
  const _PnlHero({required this.stats});

  @override
  Widget build(BuildContext context) {
    final positive = stats.todayPnl >= 0;
    final pnlColor = positive ? AppTheme.profit : AppTheme.loss;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "TODAY'S P&L",
          style: TextStyle(
            color: AppTheme.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 8),

        // Animated counter
        TweenAnimationBuilder<double>(
          key: ValueKey(stats.todayPnl),
          tween: Tween(begin: 0, end: stats.todayPnl),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (_, value, _) => Text(
            formatPnl(value),
            style: TextStyle(
              color: pnlColor,
              fontSize: 44,
              fontWeight: FontWeight.w800,
              letterSpacing: -2,
              height: 1,
            ),
          ),
        ),

        const SizedBox(height: 8),
        Row(
          children: [
            _PnlBadge('${stats.todayWins}W', AppTheme.profit),
            const SizedBox(width: 6),
            _PnlBadge('${stats.todayTrades - stats.todayWins}L', AppTheme.loss),
            const SizedBox(width: 6),
            if (stats.todayTrades > 0)
              Text(
                '${stats.todayTrades} trade${stats.todayTrades == 1 ? '' : 's'}',
                style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
              ),
          ],
        ),
      ],
    );
  }
}

class _PnlBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _PnlBadge(this.label, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(Ds.rFull),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }
}

// ── Stats row ─────────────────────────────────────────────────────────────────

class _StatsRow extends StatelessWidget {
  final DashboardStats stats;
  const _StatsRow({required this.stats});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(Ds.rLg),
        border: Border.all(color: AppTheme.border),
        boxShadow: Ds.shadowSm,
      ),
      child: Row(
        children: [
          _StatCell(
            label: 'Win Rate',
            value: '${stats.winRate.toStringAsFixed(0)}%',
            color: stats.winRate >= 50 ? AppTheme.profit : AppTheme.loss,
            targetNum: stats.winRate,
          ),
          _vDivider(),
          _StatCell(label: 'Trades', value: '${stats.todayTrades}',
              targetNum: stats.todayTrades.toDouble()),
          _vDivider(),
          _StatCell(
            label: 'Avg Win',
            value: stats.avgWin == 0 ? '–' : formatInr(stats.avgWin),
            color: AppTheme.profit,
          ),
          _vDivider(),
          _StatCell(
            label: 'Avg Loss',
            value: stats.avgLoss == 0 ? '–' : formatInr(stats.avgLoss),
            color: AppTheme.loss,
          ),
        ],
      ),
    );
  }

  Widget _vDivider() => Container(width: 1, height: 32, color: AppTheme.border);
}

class _StatCell extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  final double? targetNum;

  const _StatCell({required this.label, required this.value, this.color, this.targetNum});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          // Animate numeric stats from 0 on load
          if (targetNum != null && targetNum! > 0)
            TweenAnimationBuilder<double>(
              key: ValueKey(value),
              tween: Tween(begin: 0, end: 1.0),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (_, t, _) => Text(
                value,
                style: TextStyle(
                  color: (color ?? AppTheme.textPrimary).withValues(alpha: t),
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
            )
          else
            Text(
              value,
              style: TextStyle(
                color: color ?? AppTheme.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Ds.page, 40, Ds.page, 0),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppTheme.surfaceVariant,
              borderRadius: BorderRadius.circular(Ds.rXl),
            ),
            child: const Icon(Icons.show_chart_rounded,
                color: AppTheme.textSecondary, size: 36),
          ),
          const SizedBox(height: 20),
          const Text(
            'No trades yet',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.3),
          ),
          const SizedBox(height: 8),
          const Text(
            'Log your first trade to start tracking\nyour trading psychology.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textSecondary, height: 1.5),
          ),
          const SizedBox(height: 28),
          ElevatedButton.icon(
            onPressed: () => context.push('/add-trade'),
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text('Log First Trade'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => context.push('/csv-import'),
            icon: const Icon(Icons.upload_file_outlined, size: 18),
            label: const Text('Import from CSV'),
          ),
        ],
      ),
    );
  }
}

// ── Dhan import button — routes to connect or import depending on auth state ──

class _DhanImportButton extends StatefulWidget {
  @override
  State<_DhanImportButton> createState() => _DhanImportButtonState();
}

class _DhanImportButtonState extends State<_DhanImportButton> {
  bool _connected = false;

  @override
  void initState() {
    super.initState();
    DhanAuthService.isConnected().then((v) {
      if (mounted) setState(() => _connected = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(
        _connected
            ? Icons.account_balance_rounded
            : Icons.account_balance_outlined,
        size: 22,
        color: _connected ? AppTheme.primary : null,
      ),
      tooltip: _connected ? 'Import from Dhan' : 'Connect Dhan account',
      onPressed: () => context.push(_connected ? '/dhan-import' : '/dhan-connect'),
    );
  }
}
