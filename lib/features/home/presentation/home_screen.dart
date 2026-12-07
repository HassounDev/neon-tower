import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/l10n/l10n.dart';
import '../../../shared/theme/neon_colors.dart';
import '../../../shared/theme/neon_glow.dart';
import '../../../shared/theme/neon_spacing.dart';
import '../../../shared/widgets/neon_background.dart';
import '../../../shared/widgets/neon_button.dart';
import '../../account/presentation/account_widgets.dart';
import '../../infinity/presentation/infinity_providers.dart';
import '../../rewards/presentation/daily_reward_sheet.dart';
import '../../wallet/presentation/wallet_widgets.dart';

/// Main menu: title, Play (Infinity), Levels, and the secondary sections.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final best = ref.watch(bestScoreControllerProvider);

    return Scaffold(
      body: NeonBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: NeonSpacing.xl),
            child: Column(
              children: [
                Row(
                  children: [
                    // Suggests Sign in with Apple when the policy allows it.
                    const LinkPromptHost(),
                    WalletBar(onTap: () => context.go(AppRoutes.wallet)),
                    const Spacer(),
                    const DailyRewardButton(),
                    IconButton(
                      tooltip: l10n.homeSettings,
                      icon: const Icon(Icons.settings),
                      onPressed: () => context.go(AppRoutes.settings),
                    ),
                  ],
                ),
                const Spacer(flex: 2),
                FittedBox(
                  child: Text(
                    l10n.appTitle,
                    style: theme.textTheme.displayLarge?.copyWith(
                      color: NeonColors.cyan,
                      shadows: NeonGlow.text(NeonColors.cyan),
                    ),
                  ),
                ),
                const SizedBox(height: NeonSpacing.sm),
                Text(
                  l10n.homeTagline,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: NeonColors.magenta,
                    shadows: NeonGlow.text(NeonColors.magenta, intensity: 0.6),
                  ),
                ),
                const Spacer(flex: 3),
                NeonButton(
                  label: l10n.homePlay,
                  icon: Icons.play_arrow_rounded,
                  onPressed: () => context.go(AppRoutes.playInfinity),
                ),
                SizedBox(
                  height: NeonSpacing.xl,
                  child: best > 0
                      ? Center(
                          child: Text(
                            l10n.gameBest(best).toUpperCase(),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: NeonColors.textSecondary,
                            ),
                          ),
                        )
                      : null,
                ),
                const SizedBox(height: NeonSpacing.sm),
                NeonButton(
                  label: l10n.homeLevels,
                  icon: Icons.layers,
                  color: NeonColors.violet,
                  variant: NeonButtonVariant.secondary,
                  onPressed: () => context.go(AppRoutes.levels),
                ),
                const SizedBox(height: NeonSpacing.xl),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _MenuShortcut(
                        icon: Icons.storefront,
                        label: l10n.homeShop,
                        color: NeonColors.coin,
                        route: AppRoutes.shop,
                      ),
                    ),
                    Expanded(
                      child: _MenuShortcut(
                        icon: Icons.flag,
                        label: l10n.homeMissions,
                        color: NeonColors.lime,
                        route: AppRoutes.missions,
                      ),
                    ),
                    Expanded(
                      child: _MenuShortcut(
                        icon: Icons.inventory_2,
                        label: l10n.homeInventory,
                        color: NeonColors.gem,
                        route: AppRoutes.inventory,
                      ),
                    ),
                    Expanded(
                      child: _MenuShortcut(
                        icon: Icons.person,
                        label: l10n.homeProfile,
                        color: NeonColors.magenta,
                        route: AppRoutes.profile,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuShortcut extends StatelessWidget {
  const _MenuShortcut({
    required this.icon,
    required this.label,
    required this.color,
    required this.route,
  });

  final IconData icon;
  final String label;
  final Color color;
  final String route;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: () => context.go(route),
        borderRadius: BorderRadius.circular(NeonSpacing.radiusSm),
        child: Padding(
          padding: const EdgeInsets.all(NeonSpacing.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: NeonColors.surface,
                  border: Border.all(color: color, width: 1.5),
                  boxShadow: NeonGlow.box(color, intensity: 0.4),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(NeonSpacing.md),
                  child: Icon(icon, color: color),
                ),
              ),
              const SizedBox(height: NeonSpacing.xs),
              // Scales down rather than overflowing with long translations
              // or large accessibility text.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
