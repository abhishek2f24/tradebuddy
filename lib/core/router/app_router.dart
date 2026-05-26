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
import 'package:tradebuddy/shared/widgets/main_shell.dart';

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
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      ShellRoute(
        builder: (context, state, child) => MainShell(child: child),
        routes: [
          GoRoute(path: '/dashboard', builder: (_, _) => const DashboardScreen()),
          GoRoute(path: '/analytics', builder: (_, _) => const AnalyticsScreen()),
          GoRoute(path: '/insights', builder: (_, _) => const InsightsScreen()),
          GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
        ],
      ),
      GoRoute(path: '/add-trade', builder: (_, _) => const AddTradeScreen()),
      GoRoute(path: '/csv-import', builder: (_, _) => const CsvImportScreen()),
      GoRoute(
        path: '/trade/:id',
        builder: (_, state) => TradeDetailScreen(tradeId: state.pathParameters['id']!),
      ),
      GoRoute(path: '/premium', builder: (_, _) => const PremiumScreen()),
    ],
  );
});
