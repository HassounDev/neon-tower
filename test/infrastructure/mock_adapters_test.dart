import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/infrastructure/analytics/analytics_service.dart';
import 'package:neon_tower/infrastructure/audio/audioplayers_sound_service.dart';
import 'package:neon_tower/infrastructure/audio/sound_service.dart';
import 'package:neon_tower/infrastructure/haptics/haptics_service.dart';
import 'package:neon_tower/infrastructure/remote_config/remote_config_service.dart';

void main() {
  group('analytics gatekeeping', () {
    const runEnd = AnalyticsEvent('run_end', parameters: {'mode'});

    test('nothing is sent without consent', () async {
      final analytics = NoopAnalyticsService(whitelist: [runEnd]);
      expect(await analytics.log(runEnd), AnalyticsRejection.noConsent);
      expect(analytics.sent, isEmpty);
    });

    test('only whitelisted events with declared parameters', () async {
      final analytics = NoopAnalyticsService(whitelist: [runEnd]);
      await analytics.applyConsent(granted: true);

      expect(
        await analytics.log(const AnalyticsEvent('other')),
        AnalyticsRejection.notWhitelisted,
      );
      expect(
        await analytics.log(runEnd, {'score': 3}),
        AnalyticsRejection.parameterNotAllowed,
      );
      expect(await analytics.log(runEnd, {'mode': 'infinity'}), isNull);
      expect(analytics.sent, hasLength(1));
      expect(analytics.sent.single.$1, 'run_end');
      expect(analytics.sent.single.$2, {'mode': 'infinity'});
    });

    test('revoking consent stops collection', () async {
      final analytics = NoopAnalyticsService(whitelist: [runEnd]);
      await analytics.applyConsent(granted: true);
      await analytics.applyConsent(granted: false);
      expect(await analytics.log(runEnd), AnalyticsRejection.noConsent);
    });

    test('the shipped whitelist is empty until Phase 5', () {
      expect(AnalyticsEvents.whitelist, isEmpty);
    });
  });

  test('remote config mock serves defaults only', () async {
    final config = NoopRemoteConfigService();
    await config.setDefaults({'game': '{}'});
    expect(await config.fetchAndActivate(), isFalse);
    expect(config.getString('game'), '{}');
    expect(config.getString('missing'), '');
  });

  test(
    'production wiring: platform haptics and audio, mock backend adapters',
    () {
      // No overrides: the providers exactly as main() gets them.
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(
        container.read(hapticsServiceProvider),
        isA<FlutterHapticsService>(),
      );
      expect(
        container.read(soundServiceProvider),
        isA<AudioplayersSoundService>(),
      );
      expect(
        container.read(analyticsServiceProvider),
        isA<NoopAnalyticsService>(),
      );
      expect(
        container.read(remoteConfigServiceProvider),
        isA<NoopRemoteConfigService>(),
      );
    },
  );
}
