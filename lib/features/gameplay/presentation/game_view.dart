import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../shared/theme/neon_colors.dart';
import '../../../shared/theme/neon_glow.dart';
import '../../../shared/theme/neon_spacing.dart';
import '../../../shared/widgets/neon_button.dart';
import '../domain/game_rules.dart';
import '../domain/run_result.dart';
import '../domain/stack_simulation.dart';
import 'game_controller.dart';
import 'game_feedback.dart';
import 'stack_painter.dart';

/// Lets the parent act on a running [GameView] (Second Chance).
class GameViewHandle {
  void Function()? _revive;

  /// Continues the failed run; false if the view is gone.
  bool revive() {
    final revive = _revive;
    if (revive == null) return false;
    revive();
    return true;
  }
}

/// One playable run: game loop, tap input, rendering, HUD and pause.
///
/// The parent shows the result when [onFinished] fires and restarts by
/// giving the view a new key.
class GameView extends ConsumerStatefulWidget {
  const GameView({
    super.key,
    required this.rules,
    required this.seed,
    required this.onFinished,
    required this.onQuit,
    this.palette = NeonColors.blockCycle,
    this.bestScore,
    this.handle,
  });

  final GameRules rules;
  final int seed;
  final ValueChanged<RunResult> onFinished;
  final VoidCallback onQuit;
  final List<Color> palette;

  /// Shown under the score in endless runs.
  final int? bestScore;

  final GameViewHandle? handle;

  @override
  ConsumerState<GameView> createState() => _GameViewState();
}

class _GameViewState extends ConsumerState<GameView>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final GameController _controller;
  late final Ticker _ticker;
  Duration? _lastTick;
  bool _paused = false;

  @override
  void initState() {
    super.initState();
    _controller = GameController(
      rules: widget.rules,
      seed: widget.seed,
      onEvents: (events) => ref.read(gameFeedbackProvider).handle(events),
      onFinished: widget.onFinished,
    );
    _ticker = createTicker(_onTick)..start();
    WidgetsBinding.instance.addObserver(this);
    widget.handle?._revive = _controller.revive;
  }

  @override
  void dispose() {
    widget.handle?._revive = null;
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final last = _lastTick;
    _lastTick = elapsed;
    if (last == null || _paused) return;
    _controller.advance((elapsed - last).inMicroseconds / 1e6);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _pause();
  }

  bool get _canPause =>
      _controller.simulation.phase == GamePhase.playing && !_paused;

  void _pause() {
    if (!_canPause) return;
    setState(() => _paused = true);
    _ticker.muted = true;
  }

  void _resume() {
    _lastTick = null; // the paused time does not count
    _ticker.muted = false;
    setState(() => _paused = false);
  }

  void _onTap() {
    if (_paused) return;
    _controller.tap();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _onTap(),
          child: RepaintBoundary(
            child: CustomPaint(
              painter: StackPainter(_controller, palette: widget.palette),
            ),
          ),
        ),
        IgnorePointer(
          child: SafeArea(
            child: ValueListenableBuilder<HudState>(
              valueListenable: _controller.hud,
              builder: (context, hud, _) => _Hud(
                hud: hud,
                target: widget.rules.targetHeight,
                bestScore: widget.bestScore,
              ),
            ),
          ),
        ),
        SafeArea(
          child: Align(
            alignment: AlignmentDirectional.topStart,
            child: ValueListenableBuilder<HudState>(
              valueListenable: _controller.hud,
              builder: (context, hud, _) => hud.phase == GamePhase.playing
                  ? IconButton(
                      tooltip: l10n.gamePause,
                      icon: const Icon(Icons.pause_rounded),
                      onPressed: _pause,
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
        if (_paused) _PauseOverlay(onResume: _resume, onQuit: widget.onQuit),
      ],
    );
  }
}

class _Hud extends StatelessWidget {
  const _Hud({required this.hud, required this.target, this.bestScore});

  final HudState hud;
  final int? target;
  final int? bestScore;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final target = this.target;
    return Column(
      children: [
        const SizedBox(height: NeonSpacing.lg),
        Text(
          '${hud.score}',
          style: theme.textTheme.displayMedium?.copyWith(
            shadows: NeonGlow.text(NeonColors.cyan),
          ),
        ),
        if (target != null) ...[
          const SizedBox(height: NeonSpacing.sm),
          SizedBox(
            width: 160,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (hud.height / target).clamp(0, 1),
                minHeight: 6,
                backgroundColor: NeonColors.surfaceRaised,
              ),
            ),
          ),
          const SizedBox(height: NeonSpacing.xs),
          Text('${hud.height} / $target', style: theme.textTheme.labelMedium),
        ] else if (bestScore != null && bestScore! > 0)
          Text(
            l10n.gameBest(bestScore!),
            style: theme.textTheme.labelMedium?.copyWith(
              color: NeonColors.textSecondary,
            ),
          ),
        const SizedBox(height: NeonSpacing.lg),
        if (hud.perfectTick > 0)
          TweenAnimationBuilder<double>(
            key: ValueKey(hud.perfectTick),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 800),
            builder: (context, t, child) => Opacity(
              opacity: (1 - t).clamp(0, 1),
              child: Transform.scale(scale: 0.8 + 0.4 * t, child: child),
            ),
            child: Text(
              hud.combo > 1
                  ? l10n.gamePerfectCombo(hud.combo)
                  : l10n.gamePerfect,
              style: theme.textTheme.headlineMedium?.copyWith(
                color: NeonColors.magenta,
                shadows: NeonGlow.text(NeonColors.magenta),
              ),
            ),
          ),
        const Spacer(),
        if (hud.phase == GamePhase.ready)
          Padding(
            padding: const EdgeInsets.only(bottom: NeonSpacing.xxl * 2),
            child: Text(
              l10n.gameTapToStart.toUpperCase(),
              style: theme.textTheme.titleLarge?.copyWith(
                color: NeonColors.cyan,
                shadows: NeonGlow.text(NeonColors.cyan, intensity: 0.6),
              ),
            ),
          ),
      ],
    );
  }
}

class _PauseOverlay extends StatelessWidget {
  const _PauseOverlay({required this.onResume, required this.onQuit});

  final VoidCallback onResume;
  final VoidCallback onQuit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ColoredBox(
      color: NeonColors.background.withValues(alpha: 0.75),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(NeonSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.gamePaused.toUpperCase(),
                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  shadows: NeonGlow.text(NeonColors.cyan),
                ),
              ),
              const SizedBox(height: NeonSpacing.xl),
              NeonButton(
                label: l10n.gameResume,
                icon: Icons.play_arrow_rounded,
                onPressed: onResume,
              ),
              const SizedBox(height: NeonSpacing.md),
              NeonButton(
                label: l10n.gameQuit,
                icon: Icons.close_rounded,
                color: NeonColors.magenta,
                variant: NeonButtonVariant.secondary,
                onPressed: onQuit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
