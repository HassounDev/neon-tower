import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../infrastructure/auth/auth_service.dart';
import '../../../shared/theme/neon_spacing.dart';
import '../domain/link_prompt_policy.dart';
import 'account_providers.dart';

/// Sign in with Apple button in Apple's style (white, Apple logo, Apple's
/// wording), as required by the Human Interface Guidelines.
class AppleSignInButton extends StatelessWidget {
  const AppleSignInButton({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 50,
      width: double.infinity,
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          disabledBackgroundColor: Colors.white54,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(NeonSpacing.radiusMd),
          ),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        onPressed: onPressed,
        icon: const Icon(Icons.apple, size: 22),
        label: Text(context.l10n.accountSignInWithApple),
      ),
    );
  }
}

/// Runs the link flow and shows its outcome (shared by the Account screen
/// and the suggestion sheet). An Apple ID that already has an account is
/// restored here, after a confirmation. Returns true when signed in with
/// Apple.
Future<bool> linkWithAppleAndReport(BuildContext context, WidgetRef ref) async {
  final controller = ref.read(accountControllerProvider.notifier);
  final result = await controller.linkWithApple();
  if (!context.mounted) return result is Linked;
  final l10n = context.l10n;
  if (result is AppleAccountInUse) {
    final confirmed = await _confirm(
      context,
      title: l10n.accountRestoreTitle,
      body: l10n.accountRestoreBody,
      action: l10n.accountRestoreConfirm,
    );
    if (!confirmed || !context.mounted) return false;
    final messenger = ScaffoldMessenger.of(context);
    final restore = await controller.restoreAppleAccount(result);
    final message = switch (restore) {
      RestoreResult.restored => l10n.accountRestored,
      RestoreResult.pending => l10n.accountRestorePending,
      RestoreResult.cancelled => null,
      RestoreResult.failed => l10n.accountRestoreFailed,
    };
    if (message != null && messenger.mounted) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
    return restore == RestoreResult.restored ||
        restore == RestoreResult.pending;
  }
  final message = switch (result) {
    Linked() => l10n.accountSignedIn,
    LinkCancelled() || AppleAccountInUse() => null,
    LinkFailed(:final reason) when reason == 'accounts unavailable' =>
      l10n.accountUnavailable,
    LinkFailed() => l10n.accountLinkFailed,
  };
  if (message != null) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
  return result is Linked;
}

/// Asks for confirmation, signs out and shows the outcome.
Future<void> signOutAndReport(BuildContext context, WidgetRef ref) async {
  final l10n = context.l10n;
  final confirmed = await _confirm(
    context,
    title: l10n.accountSignOutTitle,
    body: l10n.accountSignOutBody,
    action: l10n.accountSignOut,
  );
  if (!confirmed || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  final controller = ref.read(accountControllerProvider.notifier);
  var result = await controller.signOut();
  if (result == SignOutResult.unsaved) {
    if (!context.mounted) return;
    final anyway = await _confirm(
      context,
      title: l10n.accountSignOutUnsavedTitle,
      body: l10n.accountSignOutUnsavedBody,
      action: l10n.accountSignOutAnyway,
    );
    if (!anyway) return;
    result = await controller.signOut(force: true);
  }
  if (!messenger.mounted) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          result == SignOutResult.signedOut
              ? l10n.accountSignedOut
              : l10n.accountSignOutOffline,
        ),
      ),
    );
}

Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async {
  return await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(dialogContext.l10n.accountDeleteCancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
}

/// Asks for confirmation, deletes the account and shows the outcome.
Future<void> deleteAccountAndReport(
  BuildContext context,
  WidgetRef ref, {
  required bool appleLinked,
}) async {
  final l10n = context.l10n;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      title: Text(l10n.accountDeleteTitle),
      content: Text(
        appleLinked
            ? '${l10n.accountDeleteBody}\n\n${l10n.accountDeleteAppleNote}'
            : l10n.accountDeleteBody,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.accountDeleteCancel),
        ),
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(dialogContext).colorScheme.error,
          ),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(l10n.accountDeleteConfirm),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  final result = await ref
      .read(accountControllerProvider.notifier)
      .deleteAccount();
  final message = switch (result) {
    DeletionResult.deleted => l10n.accountDeleted,
    DeletionResult.deletedAppleAccessRemains => l10n.accountDeletedAppleAccess,
    DeletionResult.cancelled => null,
    DeletionResult.failed => l10n.accountDeleteFailed,
  };
  if (message == null || !messenger.mounted) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        // Instructions to follow: enough time to read them.
        duration: Duration(
          seconds: result == DeletionResult.deletedAppleAccessRemains ? 15 : 5,
        ),
      ),
    );
}

/// Shows the "save your progress" suggestion once when the policy allows it
/// (P4-D7: never blocking, at most once a week). Placed on the Home screen.
class LinkPromptHost extends ConsumerStatefulWidget {
  const LinkPromptHost({super.key});

  @override
  ConsumerState<LinkPromptHost> createState() => _LinkPromptHostState();
}

class _LinkPromptHostState extends ConsumerState<LinkPromptHost> {
  bool _shown = false;

  Future<void> _show(LinkPromptReason reason) async {
    _shown = true;
    await ref.read(accountControllerProvider.notifier).recordPromptShown();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => _LinkPromptSheet(reason: reason),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reason = ref.watch(linkPromptReasonProvider);
    if (reason != null && !_shown) {
      _shown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _show(reason);
      });
    }
    return const SizedBox.shrink();
  }
}

class _LinkPromptSheet extends ConsumerWidget {
  const _LinkPromptSheet({required this.reason});

  final LinkPromptReason reason;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final busy = ref.watch(accountControllerProvider).busy;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          NeonSpacing.xl,
          0,
          NeonSpacing.xl,
          NeonSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.linkPromptTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: NeonSpacing.md),
            Text(switch (reason) {
              LinkPromptReason.firstPurchase => l10n.linkPromptPurchase,
              LinkPromptReason.levelsCompleted => l10n.linkPromptLevels,
            }, textAlign: TextAlign.center),
            const SizedBox(height: NeonSpacing.lg),
            AppleSignInButton(
              onPressed: busy
                  ? null
                  : () async {
                      final linked = await linkWithAppleAndReport(context, ref);
                      if (linked && context.mounted) {
                        Navigator.of(context).pop();
                      }
                    },
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.linkPromptLater),
            ),
          ],
        ),
      ),
    );
  }
}
