import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/levels/presentation/level_play_screen.dart';
import '../../features/levels/presentation/levels_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../shared/widgets/placeholder_screen.dart';
import 'app_routes.dart';

/// The app router, created once for the app's lifetime (settings changes
/// rebuild `MaterialApp.router` without recreating it).
///
/// Screens of later phases are [PlaceholderScreen]s until implemented.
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
          // Phase 2: the game screen.
          placeholder(
            AppRoutes.playInfinity,
            (l) => l.modeInfinity,
            Icons.all_inclusive,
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
          placeholder(AppRoutes.shop, (l) => l.homeShop, Icons.storefront),
          placeholder(AppRoutes.missions, (l) => l.homeMissions, Icons.flag),
          placeholder(
            AppRoutes.inventory,
            (l) => l.homeInventory,
            Icons.inventory_2,
          ),
          placeholder(AppRoutes.profile, (l) => l.homeProfile, Icons.person),
          GoRoute(
            path: child(AppRoutes.settings),
            builder: (context, state) => const SettingsScreen(),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
