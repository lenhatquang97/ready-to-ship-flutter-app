import 'dart:io';

import 'package:ready_to_ship_android_release/ready_to_ship_android_release.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:test/test.dart';

void main() {
  test(
    'detects placeholder id, debug signing, and cleartext traffic',
    () async {
      final project = Directory.systemTemp.createTempSync('android-release-');
      addTearDown(() => project.deleteSync(recursive: true));
      Directory(
        '${project.path}/android/app/src/main',
      ).createSync(recursive: true);
      File('${project.path}/android/app/build.gradle.kts').writeAsStringSync('''
android { compileSdk = 35
  defaultConfig { applicationId = "com.example.app"; targetSdk = 35 }
  buildTypes { release { signingConfig = signingConfigs.getByName("debug") } }
}
''');
      File(
        '${project.path}/android/app/src/main/AndroidManifest.xml',
      ).writeAsStringSync('''
<manifest><uses-permission android:name="android.permission.CAMERA" />
<application android:usesCleartextTraffic="true" /></manifest>
''');

      final results = await AndroidReleasePlugin().check(
        CheckRequest(
          protocolVersion: protocolVersion,
          projectRoot: project.path,
          platforms: const {'android'},
          offline: false,
        ),
      );

      expect(
        _result(results, 'android.application_id').status,
        CheckStatus.fail,
      );
      expect(_result(results, 'android.signing').status, CheckStatus.fail);
      expect(
        _result(results, 'android.network_security').status,
        CheckStatus.fail,
      );
      expect(
        _result(results, 'android.permission_disclosures').status,
        CheckStatus.warning,
      );
    },
  );

  test('uses an accepted target API policy minimum', () async {
    final project = Directory.systemTemp.createTempSync('android-policy-');
    addTearDown(() => project.deleteSync(recursive: true));
    Directory(
      '${project.path}/android/app/src/main',
    ).createSync(recursive: true);
    File('${project.path}/android/app/build.gradle').writeAsStringSync('''
android { compileSdkVersion 35
  defaultConfig { applicationId "dev.example.ready"; targetSdkVersion 35 }
  signingConfigs { release { storeFile file("upload.jks") } }
  buildTypes { release { signingConfig signingConfigs.release } }
}
''');
    File(
      '${project.path}/android/app/src/main/AndroidManifest.xml',
    ).writeAsStringSync('<manifest><application /></manifest>');

    final results = await AndroidReleasePlugin().check(
      CheckRequest(
        protocolVersion: protocolVersion,
        projectRoot: project.path,
        platforms: const {'android'},
        offline: false,
        configuration: const {
          'acceptedPolicies': [
            {
              'id': 'target',
              'status': 'accepted',
              'rule': {'checkId': 'android.target_api', 'minimum': 36},
            },
          ],
        },
      ),
    );

    expect(_result(results, 'android.target_api').status, CheckStatus.fail);
  });

  test('exposes privacy-safe structured metadata', () async {
    final project = Directory.systemTemp.createTempSync('android-metadata-');
    addTearDown(() => project.deleteSync(recursive: true));
    Directory(
      '${project.path}/android/app/src/main',
    ).createSync(recursive: true);
    File('${project.path}/android/app/build.gradle').writeAsStringSync('''
android { compileSdkVersion 35
  defaultConfig { applicationId "dev.ready.production"; targetSdkVersion 35 }
  signingConfigs { release { storeFile file("upload.jks") } }
  buildTypes { release { signingConfig signingConfigs.release } }
}
''');
    File(
      '${project.path}/android/app/src/main/AndroidManifest.xml',
    ).writeAsStringSync('<manifest><application /></manifest>');

    final results = await AndroidReleasePlugin().check(
      CheckRequest(
        protocolVersion: protocolVersion,
        projectRoot: project.path,
        platforms: const {'android'},
        offline: false,
      ),
    );

    final byId = {for (final result in results) result.checkId: result};
    expect(byId['android.application_id']!.metadata, {
      'applicationId': 'dev.ready.production',
    });
    expect(byId['android.target_api']!.metadata, {
      'targetApi': 35,
      'acceptedMinimum': 35,
    });
    expect(byId['android.signing']!.metadata, {'releaseSigningPresent': true});
    expect(byId['android.permission_disclosures']!.metadata, {
      'declaredDangerousPermissions': <String>[],
      'undisclosedPermissions': <String>[],
    });
    expect(byId['android.network_security']!.metadata, {
      'cleartextTrafficEnabled': false,
    });
    expect(byId['android.exported_components']!.metadata, {
      'exportedComponentCount': 0,
    });
  });
}

CheckResult _result(List<CheckResult> results, String id) =>
    results.singleWhere((result) => result.checkId == id);
