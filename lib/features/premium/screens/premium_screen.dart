import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tradebuddy/core/constants/app_constants.dart';
import 'package:tradebuddy/core/theme/app_theme.dart';
import 'package:tradebuddy/features/premium/providers/premium_provider.dart';

class PremiumScreen extends ConsumerWidget {
  const PremiumScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(premiumProvider);

    ref.listen(premiumProvider, (_, next) {
      if (next.purchaseSuccess) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Welcome to Premium! All features unlocked.'),
            backgroundColor: AppTheme.profit,
          ),
        );
        context.pop();
      }
      if (next.error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(next.error!), backgroundColor: AppTheme.loss),
        );
      }
    });

    final monthly = state.products.where((p) => p.id == AppConstants.premiumMonthlyId).firstOrNull;
    final yearly  = state.products.where((p) => p.id == AppConstants.premiumYearlyId).firstOrNull;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            _Header(),
            const SizedBox(height: 32),
            _FeatureList(),
            const SizedBox(height: 32),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Ds.page),
              child: Column(
                children: [
                  if (state.loading)
                    const CircularProgressIndicator()
                  else if (!state.available)
                    const Text(
                      'Billing not available on this device.',
                      style: TextStyle(color: AppTheme.textSecondary),
                    )
                  else ...[
                    if (yearly != null)
                      _PlanCard(
                        title: 'Annual',
                        price: yearly.price,
                        subtitle: 'Best value · Save 37%',
                        isHighlighted: true,
                        onTap: () => ref.read(premiumProvider.notifier).purchase(yearly),
                      ),
                    const SizedBox(height: 10),
                    if (monthly != null)
                      _PlanCard(
                        title: 'Monthly',
                        price: monthly.price,
                        subtitle: 'Billed every month',
                        onTap: () => ref.read(premiumProvider.notifier).purchase(monthly),
                      ),
                    if (monthly == null && yearly == null) ...[
                      _PlanCard(
                        title: 'Annual',
                        price: '₹2,999 / year',
                        subtitle: 'Best value · Save 37%',
                        isHighlighted: true,
                        onTap: () {},
                      ),
                      const SizedBox(height: 10),
                      _PlanCard(
                        title: 'Monthly',
                        price: '₹399 / month',
                        subtitle: 'Billed every month',
                        onTap: () {},
                      ),
                    ],
                  ],

                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () => ref.read(premiumProvider.notifier).restore(),
                    child: const Text('Restore purchases',
                        style: TextStyle(color: AppTheme.textSecondary)),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Payment processed by Google Play. Cancel anytime.',
                    style: TextStyle(color: AppTheme.textTertiary, fontSize: 11),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Header ────────────────────────────────────────────────────────────────────

class _Header extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Ds.page, 8, Ds.page, 0),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppTheme.amber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(Ds.rXl),
            ),
            child: const Icon(Icons.workspace_premium_rounded, color: AppTheme.amber, size: 38),
          ),
          const SizedBox(height: 18),
          const Text(
            'TraderMind Premium',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          const Text(
            'Unlock your full trading psychology toolkit',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 14),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ── Feature list ──────────────────────────────────────────────────────────────

class _FeatureList extends StatelessWidget {
  static const _features = [
    ('No Ads',          'Clean, distraction-free experience',         Icons.block_rounded),
    ('AI Trade Review', 'Personalised psychology analysis',           Icons.psychology_rounded),
    ('Weekly Report',   'Discipline score + recommendations',         Icons.article_outlined),
    ('Advanced Analytics', 'P&L by time, emotion, setup matrix',     Icons.bar_chart_rounded),
    ('Cloud Backup',    'Sync across devices, never lose data',       Icons.cloud_done_outlined),
    ('Unlimited Trades','Log as many trades as you want',             Icons.all_inclusive_rounded),
    ('Custom Alerts',   'Revenge trade detection + cooldowns',        Icons.notifications_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Ds.page),
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(Ds.rLg),
          border: Border.all(color: AppTheme.border),
          boxShadow: Ds.shadowSm,
        ),
        child: Column(
          children: List.generate(_features.length, (i) {
            final f = _features[i];
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Ds.md, vertical: 13),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(Ds.rSm),
                        ),
                        child: Icon(f.$3, color: AppTheme.primary, size: 18),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(f.$1,
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                            Text(f.$2,
                                style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                          ],
                        ),
                      ),
                      const Icon(Icons.check_circle_rounded, color: AppTheme.profit, size: 18),
                    ],
                  ),
                ),
                if (i < _features.length - 1)
                  const Divider(height: 1, indent: 66, endIndent: Ds.md),
              ],
            );
          }),
        ),
      ),
    );
  }
}

// ── Plan card ─────────────────────────────────────────────────────────────────

class _PlanCard extends StatelessWidget {
  final String title;
  final String price;
  final String subtitle;
  final bool isHighlighted;
  final VoidCallback onTap;

  const _PlanCard({
    required this.title,
    required this.price,
    required this.subtitle,
    this.isHighlighted = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(Ds.md),
        decoration: BoxDecoration(
          color: isHighlighted
              ? AppTheme.primary.withValues(alpha: 0.07)
              : AppTheme.surface,
          borderRadius: BorderRadius.circular(Ds.rLg),
          border: Border.all(
            color: isHighlighted ? AppTheme.primary : AppTheme.border,
            width: isHighlighted ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        title,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                      if (isHighlighted) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppTheme.primary,
                            borderRadius: BorderRadius.circular(Ds.rFull),
                          ),
                          child: const Text(
                            'BEST VALUE',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(subtitle,
                      style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                ],
              ),
            ),
            Text(
              price,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: isHighlighted ? AppTheme.primary : AppTheme.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
