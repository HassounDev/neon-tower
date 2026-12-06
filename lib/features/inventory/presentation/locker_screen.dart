import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/l10n/l10n.dart';
import '../../../shared/theme/neon_spacing.dart';
import '../../../shared/widgets/neon_background.dart';
import '../../wallet/presentation/wallet_widgets.dart';
import 'skin_grid.dart';

/// Inventory ("Locker"): owned skins, equip, buy the others.
class LockerScreen extends StatelessWidget {
  const LockerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(l10n.homeInventory),
        actions: [WalletBar(onTap: () => context.go(AppRoutes.wallet))],
      ),
      body: NeonBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(NeonSpacing.lg),
            children: [
              Text(
                l10n.lockerExplanation,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: NeonSpacing.lg),
              const SkinGrid(),
            ],
          ),
        ),
      ),
    );
  }
}
