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
  });

  final String title;
  final Color color;
  final List<Widget> content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ColoredBox(
      color: NeonColors.background.withValues(alpha: 0.78),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(NeonSpacing.xl),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.85, end: 1),
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutBack,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: NeonColors.surface,
                  borderRadius: BorderRadius.circular(NeonSpacing.radiusMd),
                  border: Border.all(color: color, width: 2),
                  boxShadow: NeonGlow.box(color, intensity: 0.6),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(NeonSpacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title.toUpperCase(),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: color,
                          shadows: NeonGlow.text(color, intensity: 0.7),
                        ),
                      ),
                      const SizedBox(height: NeonSpacing.lg),
                      ...content,
                      const SizedBox(height: NeonSpacing.xl),
                      for (final action in actions) ...[
                        action,
                        if (action != actions.last)
                          const SizedBox(height: NeonSpacing.md),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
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
