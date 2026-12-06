import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/core/environment/app_environment.dart';

void main() {
  test('build mode decides when APP_ENV is unset', () {
    expect(
      AppEnvironment.resolve('', isRelease: false),
      AppEnvironment.development,
    );
    expect(
      AppEnvironment.resolve('', isRelease: true),
      AppEnvironment.production,
    );
  });

  test('APP_ENV overrides the build mode', () {
    expect(
      AppEnvironment.resolve(' DEV ', isRelease: true),
      AppEnvironment.development,
    );
    expect(
      AppEnvironment.resolve('production', isRelease: false),
      AppEnvironment.production,
    );
  });

  test('unknown values fall back to the build mode', () {
    expect(
      AppEnvironment.resolve('staging', isRelease: true),
      AppEnvironment.production,
    );
  });
}
