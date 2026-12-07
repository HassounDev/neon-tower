import 'package:flutter/material.dart';

import '../theme/neon_colors.dart';
import '../theme/neon_glow.dart';
import '../theme/neon_spacing.dart';

enum NeonButtonVariant {
  /// Filled with a glowing border: the main action of a screen.
  primary,

  /// Outline only.
  secondary,
}

/// Arcade-style button with a neon outline and glow. Disabled when
/// [onPressed] is null.
class NeonButton extends StatelessWidget {
  const NeonButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.color = NeonColors.cyan,
    this.variant = NeonButtonVariant.primary,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color color;
  final NeonButtonVariant variant;

  /// Takes the full available width.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final accent = enabled ? color : color.withValues(alpha: 0.35);
    final primary = variant == NeonButtonVariant.primary;
    final radius = BorderRadius.circular(NeonSpacing.radiusMd);
    final labelStyle = Theme.of(context).textTheme.labelLarge?.copyWith(
      color: primary ? NeonColors.background : accent,
    );

    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, color: labelStyle?.color, size: 22),
          const SizedBox(width: NeonSpacing.sm),
        ],
        Flexible(
          // A long label (e.g. "CONTINUE · 300 COINS" in French) shrinks to
          // fit on one line instead of being cut.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label.toUpperCase(), style: labelStyle, maxLines: 1),
          ),
        ),
      ],
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: enabled
              ? NeonGlow.box(accent, intensity: primary ? 1 : 0.5)
              : null,
        ),
        child: Material(
          color: primary ? accent : NeonColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: accent, width: 2),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            splashColor: color.withValues(alpha: 0.25),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: NeonSpacing.minTouchTarget + NeonSpacing.md,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: NeonSpacing.xl,
                  vertical: NeonSpacing.md,
                ),
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
