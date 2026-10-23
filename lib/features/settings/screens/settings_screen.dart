import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tradebuddy/core/theme/app_theme.dart';
import 'package:tradebuddy/data/repositories/user_repository.dart';
import 'package:tradebuddy/data/services/auth_service.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserModelProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Ds.page, Ds.sm, Ds.page, Ds.lg),
        children: [
          // Account card
          if (user != null) ...[
            _AccountCard(email: user.email, isPremium: user.isPremium),
            const SizedBox(height: 24),
          ],

          // Premium upsell
          if (user != null && !user.isPremium) ...[
            _GroupLabel('MEMBERSHIP'),
            const SizedBox(height: 8),
            _UpgradeTile(onTap: () => context.push('/premium')),
            const SizedBox(height: 24),
          ],

          // Stats
          if (user != null) ...[
            _GroupLabel('YOUR STATS'),
            const SizedBox(height: 8),
            _InfoGroup(children: [
              _InfoRow('Current streak', '${user.currentStreak} days'),
              _InfoRow('Best streak', '${user.longestStreak} days'),
              _InfoRow(
                'Trades this month',
                '${user.tradesThisMonth}${user.isPremium ? '' : ' / 20'}',
              ),
            ]),
            const SizedBox(height: 24),
          ],

          // About
          _GroupLabel('ABOUT'),
          const SizedBox(height: 8),
          _InfoGroup(children: [
            _InfoRow('Version', '1.0.0'),
            _ActionRow('Privacy Policy', Icons.privacy_tip_outlined, () {}),
            _ActionRow('Terms of Service', Icons.description_outlined, () {}),
          ]),
          const SizedBox(height: 28),

          // Sign out
          _SignOutButton(onTap: () => ref.read(authServiceProvider).signOut()),
          const SizedBox(height: 80),
        ],
      ),
    );
  }
}

// ── Account card ──────────────────────────────────────────────────────────────

class _AccountCard extends StatelessWidget {
  final String email;
  final bool isPremium;
  const _AccountCard({required this.email, required this.isPremium});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Ds.md),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(Ds.rLg),
        border: Border.all(color: AppTheme.border),
        boxShadow: Ds.shadowSm,
      ),
      child: Row(
        children: [
          // Avatar
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                email[0].toUpperCase(),
                style: const TextStyle(
                  color: AppTheme.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  email,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                isPremium
                    ? Row(children: [
                        const Icon(Icons.workspace_premium_rounded,
                            size: 13, color: AppTheme.amber),
                        const SizedBox(width: 4),
                        const Text('Premium member',
                            style: TextStyle(color: AppTheme.amber, fontSize: 12, fontWeight: FontWeight.w500)),
                      ])
                    : const Text('Free plan',
                        style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Group label ────────────────────────────────────────────────────────────────

class _GroupLabel extends StatelessWidget {
  final String text;
  const _GroupLabel(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4),
        child: Text(
          text,
          style: const TextStyle(
            color: AppTheme.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
      );
}

// ── Info group ────────────────────────────────────────────────────────────────

class _InfoGroup extends StatelessWidget {
  final List<Widget> children;
  const _InfoGroup({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(Ds.rLg),
        border: Border.all(color: AppTheme.border),
        boxShadow: Ds.shadowSm,
      ),
      child: Column(
        children: List.generate(children.length, (i) => Column(
          children: [
            children[i],
            if (i < children.length - 1)
              const Divider(height: 1, indent: Ds.md, endIndent: Ds.md),
          ],
        )),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Ds.md, vertical: 13),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 14)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  const _ActionRow(this.label, this.icon, this.onTap);

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Ds.rLg),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Ds.md, vertical: 13),
        child: Row(
          children: [
            Icon(icon, color: AppTheme.textSecondary, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(label, style: const TextStyle(fontSize: 14)),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppTheme.textTertiary, size: 18),
          ],
        ),
      ),
    );
  }
}

// ── Upgrade tile ──────────────────────────────────────────────────────────────

class _UpgradeTile extends StatelessWidget {
  final VoidCallback onTap;
  const _UpgradeTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(Ds.md),
        decoration: BoxDecoration(
          color: AppTheme.amber.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(Ds.rLg),
          border: Border.all(color: AppTheme.amber.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            const Icon(Icons.workspace_premium_rounded, color: AppTheme.amber, size: 22),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Upgrade to Premium',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  Text('₹399/mo or ₹2,999/yr',
                      style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppTheme.textSecondary, size: 18),
          ],
        ),
      ),
    );
  }
}

// ── Sign out ──────────────────────────────────────────────────────────────────

class _SignOutButton extends StatelessWidget {
  final VoidCallback onTap;
  const _SignOutButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(Ds.md),
        decoration: BoxDecoration(
          color: AppTheme.loss.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(Ds.rLg),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.logout_rounded, color: AppTheme.loss, size: 18),
            SizedBox(width: 8),
            Text('Sign Out',
                style: TextStyle(color: AppTheme.loss, fontWeight: FontWeight.w600, fontSize: 15)),
          ],
        ),
      ),
    );
  }
}
