import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tradebuddy/features/auth/providers/auth_provider.dart';
import 'package:tradebuddy/features/auth/screens/login_screen.dart';
import 'package:tradebuddy/features/auth/screens/register_screen.dart';
import 'package:tradebuddy/features/dashboard/screens/dashboard_screen.dart';
import 'package:tradebuddy/features/trade_log/screens/add_trade_screen.dart';
import 'package:tradebuddy/features/trade_log/screens/trade_detail_screen.dart';
import 'package:tradebuddy/features/analytics/screens/analytics_screen.dart';
import 'package:tradebuddy/features/insights/screens/insights_screen.dart';
import 'package:tradebuddy/features/premium/screens/premium_screen.dart';
import 'package:tradebuddy/features/settings/screens/settings_screen.dart';
import 'package:tradebuddy/features/trade_log/screens/csv_import_screen.dart';
import 'package:tradebuddy/features/trade_log/screens/snapshot_import_screen.dart';
import 'package:tradebuddy/features/trade_log/screens/dhan_connect_screen.dart';
import 'package:tradebuddy/features/trade_log/screens/dhan_import_screen.dart';
import 'package:tradebuddy/shared/widgets/main_shell.dart';

// Fade + gentle slide-up — used for top-level tab screens
CustomTransitionPage<void> _fadeSlidePage(LocalKey key, Widget child) {
  return CustomTransitionPage<void>(
    key: key,
    child: child,
    transitionDuration: const Duration(milliseconds: 300),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    transitionsBuilder: (_, animation, _, child) {
      final fade = CurvedAnimation(parent: animation, curve: Curves.easeOut);
      final slide = Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero)
          .animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic));
      return FadeTransition(
        opacity: fade,
        child: SlideTransition(position: slide, child: child),
      );
    },
  );
}

// Slide up from below — used for modal/push screens
CustomTransitionPage<void> _modalSlidePage(LocalKey key, Widget child) {
  return CustomTransitionPage<void>(
    key: key,
    child: child,
    transitionDuration: const Duration(milliseconds: 340),
    reverseTransitionDuration: const Duration(milliseconds: 260),
    transitionsBuilder: (_, animation, _, child) {
      final fade = CurvedAnimation(parent: animation, curve: Curves.easeOut);
      final slide = Tween<Offset>(begin: const Offset(0, 0.12), end: Offset.zero)
          .animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic));
      return FadeTransition(
        opacity: fade,
        child: SlideTransition(position: slide, child: child),
      );
    },
  );
}

final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);

  return GoRouter(
    initialLocation: '/dashboard',
    redirect: (context, state) {
      final isLoggedIn = authState.valueOrNull != null;
      final isAuthRoute = state.matchedLocation.startsWith('/login') ||
          state.matchedLocation.startsWith('/register');

      if (!isLoggedIn && !isAuthRoute) return '/login';
      if (isLoggedIn && isAuthRoute) return '/dashboard';
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        pageBuilder: (_, state) => _fadeSlidePage(state.pageKey, const LoginScreen()),
      ),
      GoRoute(
        path: '/register',
        pageBuilder: (_, state) => _fadeSlidePage(state.pageKey, const RegisterScreen()),
      ),
      ShellRoute(
        builder: (context, state, child) => MainShell(child: child),
        routes: [
          GoRoute(
            path: '/dashboard',
            pageBuilder: (_, state) => _fadeSlidePage(state.pageKey, const DashboardScreen()),
          ),
          GoRoute(
            path: '/analytics',
            pageBuilder: (_, state) => _fadeSlidePage(state.pageKey, const AnalyticsScreen()),
          ),
          GoRoute(
            path: '/insights',
            pageBuilder: (_, state) => _fadeSlidePage(state.pageKey, const InsightsScreen()),
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (_, state) => _fadeSlidePage(state.pageKey, const SettingsScreen()),
          ),
        ],
      ),
      GoRoute(
        path: '/add-trade',
        pageBuilder: (_, state) => _modalSlidePage(state.pageKey, const AddTradeScreen()),
      ),
      GoRoute(
        path: '/csv-import',
        pageBuilder: (_, state) => _modalSlidePage(state.pageKey, const CsvImportScreen()),
      ),
      GoRoute(
        path: '/snapshot-import',
        pageBuilder: (_, state) => _modalSlidePage(state.pageKey, const SnapshotImportScreen()),
      ),
      GoRoute(
        path: '/dhan-connect',
        pageBuilder: (_, state) => _modalSlidePage(state.pageKey, const DhanConnectScreen()),
      ),
      GoRoute(
        path: '/dhan-import',
        pageBuilder: (_, state) => _modalSlidePage(state.pageKey, const DhanImportScreen()),
      ),
      GoRoute(
        path: '/trade/:id',
        pageBuilder: (_, state) => _modalSlidePage(
          state.pageKey,
          TradeDetailScreen(tradeId: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/premium',
        pageBuilder: (_, state) => _modalSlidePage(state.pageKey, const PremiumScreen()),
      ),
    ],
  );
});
