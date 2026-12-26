import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:neon_tower/infrastructure/links/external_links.dart';

/// Guards the iOS project decisions of Phase 1 (docs/PROJECT_AUDIT.md,
/// approved 2026-12-06): iOS only, iPhone only, portrait, bundle ID
/// com.allcomp.neontower, iOS 15.0 minimum (StoreKit 2, Firebase); ads setup of
/// docs/ADS_PLAN.md (Google test App ID only, no ATT prompt).
void main() {
  final project = File(
    'ios/Runner.xcodeproj/project.pbxproj',
  ).readAsStringSync();
  final infoPlist = File('ios/Runner/Info.plist').readAsStringSync();

  List<String> settings(String key) => RegExp(
    '$key = ([^;]+);',
  ).allMatches(project).map((m) => m.group(1)!.trim()).toList();

  test('bundle identifier', () {
    expect(settings('PRODUCT_BUNDLE_IDENTIFIER').toSet(), {
      'com.allcomp.neontower',
      'com.allcomp.neontower.RunnerTests',
    });
  });

  test('iOS 15.0 deployment target in every configuration', () {
    final targets = settings('IPHONEOS_DEPLOYMENT_TARGET');
    expect(targets, hasLength(3), reason: 'Debug, Release, Profile');
    expect(targets, everyElement('15.0'));
    final podfile = File('ios/Podfile').readAsStringSync();
    expect(podfile, contains("platform :ios, '15.0'"));
    // Every pod target too: current Xcode rejects pods below 15.0 (first
    // Codemagic build, 2026-12-06).
    expect(
      podfile,
      contains("config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '15.0'"),
    );
    expect(
      File('ios/Flutter/AppFrameworkInfo.plist').readAsStringSync(),
      matches(RegExp(r'<key>MinimumOSVersion</key>\s*<string>15\.0<')),
    );
  });

  // Apps built with the iOS 27 SDK must use the UIScene lifecycle or they do
  // not launch (TestFlight build 0.1.0 (2) opened to nothing, 2026-12-06).
  test('UIScene lifecycle with FlutterSceneDelegate', () {
    expect(infoPlist, contains('<key>UIApplicationSceneManifest</key>'));
    expect(infoPlist, contains('<string>FlutterSceneDelegate</string>'));
    final appDelegate = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    expect(appDelegate, contains('FlutterImplicitEngineDelegate'));
    expect(
      appDelegate,
      contains(
        'GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)',
      ),
    );
  });

  test('the privacy policy link has its native side', () {
    final appDelegate = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    expect(
      appDelegate,
      contains('"${MethodChannelExternalLinkOpener.channel.name}"'),
    );
    expect(appDelegate, contains('ExternalLinksPlugin.register(with:'));
  });

  test('iPhone only', () {
    final families = settings('TARGETED_DEVICE_FAMILY');
    expect(families, hasLength(3));
    expect(families, everyElement('1'));
  });

  test('portrait only, NEON TOWER display name, export compliance', () {
    final orientations = RegExp(
      r'<key>UISupportedInterfaceOrientations</key>\s*<array>(.*?)</array>',
      dotAll: true,
    ).firstMatch(infoPlist)!.group(1)!;
    expect(
      RegExp(
        r'<string>([^<]+)</string>',
      ).allMatches(orientations).map((m) => m.group(1)),
      ['UIInterfaceOrientationPortrait'],
    );
    expect(infoPlist, isNot(contains('UISupportedInterfaceOrientations~ipad')));
    expect(
      infoPlist,
      matches(RegExp(r'<key>CFBundleDisplayName</key>\s*<string>NEON TOWER<')),
    );
    expect(
      infoPlist,
      matches(RegExp(r'<key>ITSAppUsesNonExemptEncryption</key>\s*<false/>')),
    );
  });

  test('no Android platform', () {
    expect(Directory('android').existsSync(), isFalse);
  });

  test('ads: App ID from the build configuration, test ID only', () {
    expect(
      infoPlist,
      matches(
        RegExp(
          r'<key>GADApplicationIdentifier</key>\s*'
          r'<string>\$\(GAD_APPLICATION_IDENTIFIER\)</string>',
        ),
      ),
    );
    expect(
      infoPlist,
      matches(RegExp(r'<key>GADDelayAppMeasurementInit</key>\s*<true/>')),
    );
    // AD2: no App Tracking Transparency prompt unless tracking is required.
    expect(infoPlist, isNot(contains('NSUserTrackingUsageDescription')));
    // Production ads are not approved: every configuration (the SDK needs an
    // App ID at launch) uses Google's public sample App ID.
    for (final name in ['Debug', 'Release']) {
      final config = File('ios/Flutter/$name.xcconfig').readAsStringSync();
      expect(
        RegExp(
          r'^GAD_APPLICATION_IDENTIFIER = (.+)$',
          multiLine: true,
        ).firstMatch(config)?.group(1)?.trim(),
        'ca-app-pub-3940256099942544~1458002511',
        reason: name,
      );
    }
    // Exact pin; no mediation adapter before its approval (Ads.5).
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('  google_mobile_ads: 9.2.0'));
    expect(
      pubspec,
      isNot(matches(RegExp(r'^\s+gma_mediation_\w+:', multiLine: true))),
    );
  });

  // Phase 4 (docs/PHASE4_PLAN.md §1): Sign in with Apple entitlement on every
  // Runner configuration (the App ID must have the capability too).
  test('Sign in with Apple entitlement', () {
    expect(settings('CODE_SIGN_ENTITLEMENTS'), [
      'Runner/Runner.entitlements',
      'Runner/Runner.entitlements',
      'Runner/Runner.entitlements',
    ]);
    final entitlements = File(
      'ios/Runner/Runner.entitlements',
    ).readAsStringSync();
    expect(
      entitlements,
      matches(
        RegExp(
          r'<key>com\.apple\.developer\.applesignin</key>\s*<array>\s*'
          r'<string>Default</string>',
        ),
      ),
    );
  });

  test('Firebase config build phase and SDK pin', () {
    expect(project, contains('/* Firebase config */ = {'));
    expect(project, contains(r'scripts/firebase_config.sh'));
    final script = File('ios/scripts/firebase_config.sh');
    expect(script.existsSync(), isTrue);
    expect(script.readAsStringSync(), contains('FIREBASE_ENV'));
    expect(
      File('ios/Podfile').readAsStringSync(),
      contains(r"$FirebaseSDKVersion = '12.19.0'"),
    );
    // Codemagic tells the script which project each workflow builds for.
    final codemagic = File('codemagic.yaml').readAsStringSync();
    expect(codemagic, contains('FIREBASE_ENV: dev'));
    expect(codemagic, contains('FIREBASE_ENV: prod'));
    expect(
      File('.github/workflows/ios-signed.yml').readAsStringSync(),
      contains(r'FIREBASE_ENV: ${{ inputs.app_env }}'),
    );
  });

  test('Flutter pinned to the version CI and Codemagic use', () {
    const pinned = '3.38.10';
    for (final file in [
      '.github/workflows/ci.yml',
      '.github/workflows/ios-build.yml',
      '.github/workflows/ios-signed.yml',
      'codemagic.yaml',
    ]) {
      expect(File(file).readAsStringSync(), contains(pinned), reason: file);
    }
  });

  test('only the owner can start a build that uses the signing keys', () {
    String workflow(String name) =>
        File('.github/workflows/$name.yml').readAsStringSync();
    for (final name in ['ios-signed', 'ios-testflight', 'ios-release']) {
      expect(
        workflow(name),
        isNot(matches(RegExp(r'^\s+pull_request', multiLine: true))),
        reason: name,
      );
    }
    expect(workflow('ios-testflight'), contains('app_env: dev'));
    expect(workflow('ios-release'), contains('app_env: prod'));
    expect(
      workflow('ios-release'),
      isNot(matches(RegExp(r'^\s+push:', multiLine: true))),
    );
  });

  test('both build services number builds with the date', () {
    for (final file in ['.github/workflows/ios-signed.yml', 'codemagic.yaml']) {
      final text = File(file).readAsStringSync();
      expect(text, contains(r'date -u +%y%m%d%H%M'), reason: file);
      expect(text, isNot(contains(r'$BUILD_NUMBER')), reason: file);
    }
  });
}
