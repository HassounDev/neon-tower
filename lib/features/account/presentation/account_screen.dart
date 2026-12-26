import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../infrastructure/auth/auth_service.dart';
import '../../../infrastructure/auth/pending_merge.dart';
import '../../../shared/theme/neon_colors.dart';
import '../../../shared/theme/neon_spacing.dart';
import '../../../shared/widgets/neon_background.dart';
import 'account_providers.dart';
import 'account_widgets.dart';

/// Settings › Account: guest or Sign in with Apple (docs/PHASE4_PLAN.md §1).
/// Account deletion is offered to guests too (Guideline 5.1.1(v)). Only a
/// linked account can sign out: a guest could never come back.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final account = ref.watch(accountInfoProvider).value;
    final busy = ref.watch(accountControllerProvider).busy;
    final linked = account?.appleLinked ?? false;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: Text(l10n.accountTitle)),
      body: NeonBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(NeonSpacing.lg),
            children: [
              Row(
                children: [
                  Icon(
                    linked ? Icons.verified_user : Icons.person_outline,
                    color: linked ? NeonColors.lime : NeonColors.textSecondary,
                    size: 32,
                  ),
                  const SizedBox(width: NeonSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          linked ? l10n.accountSignedIn : l10n.accountGuest,
                          style: theme.textTheme.titleLarge,
                        ),
                        if (linked && account?.email != null)
                          Text(
                            account!.email!,
                            style: theme.textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: NeonSpacing.lg),
              Text(
                linked
                    ? l10n.accountSignedInExplanation
                    : l10n.accountGuestExplanation,
                style: theme.textTheme.bodyLarge,
              ),
              if (linked && ref.watch(pendingMergeProvider) != null) ...[
                const SizedBox(height: NeonSpacing.md),
                Text(
                  l10n.accountRestorePending,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: NeonColors.textSecondary,
                  ),
                ),
              ],
              if (!linked) ...[
                const SizedBox(height: NeonSpacing.xl),
                if (account == null)
                  Text(
                    l10n.accountUnavailable,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: NeonColors.textSecondary,
                    ),
                  )
                else
                  AppleSignInButton(
                    onPressed: busy
                        ? null
                        : () => linkWithAppleAndReport(context, ref),
                  ),
              ],
              if (linked) ...[
                const SizedBox(height: NeonSpacing.xl),
                OutlinedButton.icon(
                  onPressed: busy ? null : () => signOutAndReport(context, ref),
                  icon: const Icon(Icons.logout),
                  label: Text(l10n.accountSignOut),
                ),
              ],
              if (account != null) ...[
                const SizedBox(height: NeonSpacing.xl),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  onPressed: busy
                      ? null
                      : () => deleteAccountAndReport(
                          context,
                          ref,
                          appleLinked: linked,
                        ),
                  icon: const Icon(Icons.delete_outline),
                  label: Text(l10n.accountDelete),
                ),
              ],
              if (busy)
                const Padding(
                  padding: EdgeInsets.all(NeonSpacing.lg),
                  child: Center(child: CircularProgressIndicator()),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
