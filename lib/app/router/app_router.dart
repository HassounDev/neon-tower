import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../features/account/presentation/account_screen.dart';
import '../../features/ads/presentation/ads_diagnostics_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/infinity/presentation/infinity_screen.dart';
import '../../features/inventory/presentation/locker_screen.dart';
import '../../features/levels/presentation/level_play_screen.dart';
import '../../features/levels/presentation/levels_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/shop/presentation/shop_screen.dart';
import '../../features/wallet/presentation/wallet_screen.dart';
import '../../shared/widgets/placeholder_screen.dart';
import 'app_routes.dart';

/// The app router, created once for the app's lifetime (settings changes
/// rebuild `MaterialApp.router` without recreating it).
///
/// Missions is a [PlaceholderScreen] until Phase 4.
final appRouterProvider = Provider<GoRouter>((ref) {
  String child(String path) => path.substring(1); // '/shop' → 'shop'

  GoRoute placeholder(
    String path,
    String Function(AppLocalizations l10n) title,
    IconData icon,
  ) => GoRoute(
    path: child(path),
    builder: (context, state) =>
        PlaceholderScreen(title: title(context.l10n), icon: icon),
  );

  final router = GoRouter(
    initialLocation: AppRoutes.home,
    routes: [
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const HomeScreen(),
        routes: [
          GoRoute(
            path: child(AppRoutes.playInfinity),
            builder: (context, state) => const InfinityScreen(),
          ),
          GoRoute(
            path: child(AppRoutes.levels),
            builder: (context, state) => const LevelsScreen(),
            routes: [
              GoRoute(
                path: ':id',
                builder: (context, state) =>
                    LevelPlayScreen(levelId: state.pathParameters['id']!),
              ),
            ],
          ),
          GoRoute(
            path: child(AppRoutes.shop),
            builder: (context, state) => const ShopScreen(),
          ),
          placeholder(AppRoutes.missions, (l) => l.homeMissions, Icons.flag),
          GoRoute(
            path: child(AppRoutes.inventory),
            builder: (context, state) => const LockerScreen(),
          ),
          GoRoute(
            path: child(AppRoutes.profile),
            builder: (context, state) => const ProfileScreen(),
          ),
          GoRoute(
            path: child(AppRoutes.settings),
            builder: (context, state) => const SettingsScreen(),
            routes: [
              GoRoute(
                path: 'account',
                builder: (context, state) => const AccountScreen(),
              ),
              GoRoute(
                path: 'ads',
                builder: (context, state) => const AdsDiagnosticsScreen(),
              ),
            ],
          ),
          GoRoute(
            path: child(AppRoutes.wallet),
            builder: (context, state) => const WalletScreen(),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
