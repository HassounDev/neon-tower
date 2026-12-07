import 'package:flutter/material.dart';

import '../theme/neon_colors.dart';
import '../theme/neon_glow.dart';
import '../theme/neon_spacing.dart';

/// End-of-run panel over a dimmed game: title, content, actions.
class ResultPanel extends StatelessWidget {
  const ResultPanel({
    super.key,
    required this.title,
    required this.color,
    required this.content,
    required this.actions,
    this.dense = false,
  });

  final String title;
  final Color color;
  final List<Widget> content;
  final List<Widget> actions;

  /// Always use the compact spacing and title (busy panels).
  final bool dense;

  /// Panels never get wider than this (large iPhones).
  static const maxWidth = 420.0;

  /// Below this available height the panel uses its compact spacing.
  static const compactHeight = 720.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ColoredBox(
      color: NeonColors.background.withValues(alpha: 0.78),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = dense || constraints.maxHeight < compactHeight;
            final outer = compact ? NeonSpacing.md : NeonSpacing.xl;
            final inner = compact ? NeonSpacing.lg : NeonSpacing.xl;
            final gap = compact ? NeonSpacing.sm : NeonSpacing.md;
            return Center(
              // Height follows the content; scrolls only if the screen is
              // too short for it (nothing is ever clipped).
              child: SingleChildScrollView(
                padding: EdgeInsets.all(outer),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: maxWidth),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.85, end: 1),
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutBack,
                    builder: (context, scale, child) =>
                        Transform.scale(scale: scale, child: child),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: NeonColors.surface,
                        borderRadius: BorderRadius.circular(
                          NeonSpacing.radiusMd,
                        ),
                        border: Border.all(color: color, width: 2),
                        boxShadow: NeonGlow.box(color, intensity: 0.6),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(inner),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // One line, shrunk to fit if needed.
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                title.toUpperCase(),
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                style:
                                    (compact
                                            ? theme.textTheme.titleLarge
                                            : theme.textTheme.headlineSmall)
                                        ?.copyWith(
                                          color: color,
                                          shadows: NeonGlow.text(
                                            color,
                                            intensity: 0.7,
                                          ),
                                        ),
                              ),
                            ),
                            SizedBox(height: gap),
                            ...content,
                            SizedBox(height: compact ? gap : NeonSpacing.lg),
                            for (final action in actions) ...[
                              action,
                              if (action != actions.last) SizedBox(height: gap),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// "Label ……… value" line inside a [ResultPanel].
class ResultLine extends StatelessWidget {
  const ResultLine({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: NeonSpacing.xs),
      child: Row(
        children: [
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          Text(value, style: theme.textTheme.titleMedium),
        ],
      ),
    );
  }
}
