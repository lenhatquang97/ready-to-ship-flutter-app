import 'dart:io';

import 'package:ready_to_ship_ios_release/ready_to_ship_ios_release.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:test/test.dart';

void main() {
  test('detects placeholder bundle id and unsafe transport security', () async {
    final project = Directory.systemTemp.createTempSync('ios-release-');
    addTearDown(() => project.deleteSync(recursive: true));
    Directory(
      '${project.path}/ios/Runner.xcodeproj',
    ).createSync(recursive: true);
    Directory('${project.path}/ios/Runner').createSync(recursive: true);
    File(
      '${project.path}/ios/Runner.xcodeproj/project.pbxproj',
    ).writeAsStringSync(
      'PRODUCT_BUNDLE_IDENTIFIER = com.example.app;\nCODE_SIGN_STYLE = Automatic;',
    );
    File('${project.path}/ios/Runner/Info.plist').writeAsStringSync('''
<plist><dict>
<key>NSAppTransportSecurity</key><dict><key>NSAllowsArbitraryLoads</key><true/></dict>
<key>NSCameraUsageDescription</key><string></string>
</dict></plist>
''');

    final results = await IosReleasePlugin().check(
      CheckRequest(
        protocolVersion: protocolVersion,
        projectRoot: project.path,
        platforms: const {'ios'},
        offline: false,
      ),
    );

    expect(_result(results, 'ios.bundle_id').status, CheckStatus.fail);
    expect(_result(results, 'ios.transport_security').status, CheckStatus.fail);
    expect(
      _result(results, 'ios.privacy_descriptions').status,
      CheckStatus.fail,
    );
  });
}

CheckResult _result(List<CheckResult> results, String id) =>
    results.singleWhere((result) => result.checkId == id);
