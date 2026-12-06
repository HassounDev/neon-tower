import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../theme/neon_colors.dart';
import '../theme/neon_glow.dart';
import '../theme/neon_spacing.dart';
import 'neon_button.dart';

/// Centered progress indicator with an optional label.
class AppLoadingView extends StatelessWidget {
  const AppLoadingView({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: NeonSpacing.lg),
          Text(
            message ?? context.l10n.stateLoading,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

/// Icon + title + optional message + optional action. Base of the empty,
/// error and "coming soon" states.
class AppMessageView extends StatelessWidget {
  const AppMessageView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.color = NeonColors.cyan,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Color color;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(NeonSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: NeonColors.surface,
                border: Border.all(color: color, width: 2),
                boxShadow: NeonGlow.box(color, intensity: 0.7),
              ),
              child: Padding(
                padding: const EdgeInsets.all(NeonSpacing.xl),
                child: Icon(icon, size: 40, color: color),
              ),
            ),
            const SizedBox(height: NeonSpacing.xl),
            Text(
              title,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            if (message != null) ...[
              const SizedBox(height: NeonSpacing.sm),
              Text(
                message!,
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: NeonSpacing.xl),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Error state with an optional retry button.
class AppErrorView extends StatelessWidget {
  const AppErrorView({super.key, this.message, this.onRetry});

  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AppMessageView(
      icon: Icons.error_outline,
      title: l10n.stateErrorTitle,
      message: message,
      color: NeonColors.danger,
      action: onRetry == null
          ? null
          : NeonButton(
              label: l10n.actionRetry,
              icon: Icons.refresh,
              variant: NeonButtonVariant.secondary,
              expand: false,
              onPressed: onRetry,
            ),
    );
  }
}
