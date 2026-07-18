library;

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

final class IosReleasePlugin implements ReadyToShipPlugin {
  @override
  PluginManifest get manifest => const PluginManifest(
    id: 'ios_release',
    name: 'iOS release readiness',
    version: '0.1.0',
    protocolVersion: protocolVersion,
    supportedPlatforms: {'ios'},
    requiresNetwork: false,
    checks: [
      CheckDefinition(
        id: 'ios.bundle_id',
        title: 'Production bundle identifier',
        category: 'ios',
        defaultWeight: 8,
        critical: true,
      ),
      CheckDefinition(
        id: 'ios.signing',
        title: 'Code signing configured',
        category: 'ios',
        defaultWeight: 8,
        critical: true,
      ),
      CheckDefinition(
        id: 'ios.transport_security',
        title: 'App Transport Security',
        category: 'security',
        defaultWeight: 6,
      ),
      CheckDefinition(
        id: 'ios.privacy_descriptions',
        title: 'Privacy usage descriptions',
        category: 'privacy',
        defaultWeight: 8,
        critical: true,
      ),
      CheckDefinition(
        id: 'ios.entitlements',
        title: 'Entitlements reviewed',
        category: 'security',
        defaultWeight: 4,
      ),
    ],
  );

  @override
  Future<List<CheckResult>> check(CheckRequest request) async {
    if (!request.platforms.contains('ios')) {
      return _all(CheckStatus.skipped, 'iOS is not selected.');
    }
    final projectFile = File(
      p.join(request.projectRoot, 'ios/Runner.xcodeproj/project.pbxproj'),
    );
    final plistFile = File(
      p.join(request.projectRoot, 'ios/Runner/Info.plist'),
    );
    if (!projectFile.existsSync() || !plistFile.existsSync()) {
      return _all(CheckStatus.fail, 'iOS release files are missing.');
    }
    final project = projectFile.readAsStringSync();
    final plist = plistFile.readAsStringSync();
    final bundle = RegExp(
      r'PRODUCT_BUNDLE_IDENTIFIER\s*=\s*([^;]+)',
    ).firstMatch(project)?.group(1)?.trim();
    final arbitraryLoads = RegExp(
      r'<key>NSAllowsArbitraryLoads</key>\s*<true\s*/>',
    ).hasMatch(plist);
    final emptyDescriptions = RegExp(
      r'<key>NS(?:Camera|Microphone|Location[^<]*|PhotoLibrary|Contacts)[^<]*UsageDescription</key>\s*<string>\s*</string>',
    ).allMatches(plist).length;
    final descriptions = RegExp(
      r'<key>NS[^<]+UsageDescription</key>',
    ).allMatches(plist).length;
    final entitlements = File(
      p.join(request.projectRoot, 'ios/Runner/Runner.entitlements'),
    );
    return [
      CheckResult(
        checkId: 'ios.bundle_id',
        status: bundle != null && !bundle.contains('com.example')
            ? CheckStatus.pass
            : CheckStatus.fail,
        summary: bundle == null
            ? 'No bundle identifier found.'
            : 'Bundle identifier: $bundle',
        remediation:
            'Use the permanent production bundle identifier registered with Apple.',
      ),
      CheckResult(
        checkId: 'ios.signing',
        status: project.contains('CODE_SIGN_STYLE')
            ? CheckStatus.pass
            : CheckStatus.fail,
        summary: project.contains('CODE_SIGN_STYLE')
            ? 'Xcode signing style is configured.'
            : 'No code signing style found.',
        remediation:
            'Configure the Runner release target with the correct Apple Developer team and signing mode.',
      ),
      CheckResult(
        checkId: 'ios.transport_security',
        status: arbitraryLoads ? CheckStatus.fail : CheckStatus.pass,
        summary: arbitraryLoads
            ? 'NSAllowsArbitraryLoads is enabled.'
            : 'No global App Transport Security bypass found.',
        remediation:
            'Remove the global bypass and scope any required ATS exceptions.',
      ),
      CheckResult(
        checkId: 'ios.privacy_descriptions',
        status: emptyDescriptions > 0
            ? CheckStatus.fail
            : descriptions > 0
            ? CheckStatus.pass
            : CheckStatus.warning,
        summary: emptyDescriptions > 0
            ? '$emptyDescriptions privacy description(s) are empty.'
            : descriptions > 0
            ? '$descriptions privacy usage description(s) found.'
            : 'No privacy usage descriptions found; verify the app and SDKs request no protected resources.',
        remediation:
            'Provide clear user-facing reasons for every protected resource accessed by the app or its SDKs.',
      ),
      CheckResult(
        checkId: 'ios.entitlements',
        status: entitlements.existsSync()
            ? CheckStatus.warning
            : CheckStatus.skipped,
        summary: entitlements.existsSync()
            ? 'Entitlements file exists and requires capability review.'
            : 'No custom entitlements file found.',
        evidence: entitlements.existsSync()
            ? ['ios/Runner/Runner.entitlements']
            : const [],
        remediation:
            'Confirm each entitlement matches an enabled App ID capability and is required.',
      ),
    ];
  }

  List<CheckResult> _all(CheckStatus status, String summary) => manifest.checks
      .map(
        (check) =>
            CheckResult(checkId: check.id, status: status, summary: summary),
      )
      .toList();
}
