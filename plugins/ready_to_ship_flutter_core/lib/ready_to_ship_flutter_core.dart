library;

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

typedef PluginCommandRunner =
    Future<int> Function(
      String executable,
      List<String> arguments,
      String workingDirectory,
    );
typedef TrackedFilesReader = Future<List<String>> Function(String projectRoot);

final class FlutterCorePlugin implements ReadyToShipPlugin {
  FlutterCorePlugin({
    PluginCommandRunner? commandRunner,
    TrackedFilesReader? trackedFiles,
  }) : commandRunner = commandRunner ?? _runCommand,
       trackedFiles = trackedFiles ?? _readTrackedFiles;

  final PluginCommandRunner commandRunner;
  final TrackedFilesReader trackedFiles;

  @override
  PluginManifest get manifest => const PluginManifest(
    id: 'flutter_core',
    name: 'Flutter core readiness',
    version: '0.1.0',
    protocolVersion: protocolVersion,
    supportedPlatforms: {'android', 'ios'},
    requiresNetwork: false,
    checks: [
      CheckDefinition(
        id: 'flutter.project',
        title: 'Valid Flutter project',
        category: 'flutter',
        defaultWeight: 10,
        critical: true,
      ),
      CheckDefinition(
        id: 'flutter.version',
        title: 'Release version metadata',
        category: 'flutter',
        defaultWeight: 5,
      ),
      CheckDefinition(
        id: 'flutter.dependencies',
        title: 'Dependencies resolve',
        category: 'flutter',
        defaultWeight: 8,
        critical: true,
      ),
      CheckDefinition(
        id: 'flutter.analyze',
        title: 'Static analysis passes',
        category: 'quality',
        defaultWeight: 8,
      ),
      CheckDefinition(
        id: 'flutter.tests',
        title: 'Automated tests pass',
        category: 'quality',
        defaultWeight: 8,
      ),
      CheckDefinition(
        id: 'flutter.android_build',
        title: 'Android release build succeeds',
        category: 'build',
        defaultWeight: 10,
        critical: true,
      ),
      CheckDefinition(
        id: 'flutter.ios_build',
        title: 'iOS release build succeeds',
        category: 'build',
        defaultWeight: 10,
        critical: true,
      ),
      CheckDefinition(
        id: 'flutter.secrets',
        title: 'No likely secrets are tracked',
        category: 'security',
        defaultWeight: 10,
        critical: true,
      ),
    ],
  );

  @override
  Future<List<CheckResult>> check(CheckRequest request) async {
    final root = request.projectRoot;
    final pubspec = File(p.join(root, 'pubspec.yaml'));
    final source = pubspec.existsSync() ? pubspec.readAsStringSync() : '';
    final isFlutter = RegExp(
      r'flutter:\s*\n\s+sdk:\s*flutter',
      multiLine: true,
    ).hasMatch(source);
    final version = RegExp(
      r'^version:\s*([^\s]+)',
      multiLine: true,
    ).firstMatch(source)?.group(1);
    final runCommands = request.configuration['runCommands'] as bool? ?? true;
    final runBuilds = request.configuration['runBuilds'] as bool? ?? true;
    final results = <CheckResult>[
      CheckResult(
        checkId: 'flutter.project',
        status: isFlutter ? CheckStatus.pass : CheckStatus.fail,
        summary: isFlutter
            ? 'Flutter project metadata found.'
            : 'pubspec.yaml is missing a Flutter SDK dependency.',
        evidence: pubspec.existsSync() ? ['pubspec.yaml'] : const [],
        remediation: isFlutter
            ? null
            : 'Run from a Flutter application root and declare the Flutter SDK dependency.',
      ),
      CheckResult(
        checkId: 'flutter.version',
        status: version != null && version != '0.0.0' && version.contains('+')
            ? CheckStatus.pass
            : CheckStatus.fail,
        summary: version == null
            ? 'No app version is declared.'
            : 'App version is $version.',
        remediation:
            'Set a production semantic version and build number, for example 1.0.0+1.',
      ),
    ];
    if (runCommands && isFlutter) {
      results.add(
        await _commandResult(root, 'flutter.dependencies', [
          'pub',
          'get',
          if (request.offline) '--offline',
        ]),
      );
      results.add(await _commandResult(root, 'flutter.analyze', ['analyze']));
      if (Directory(p.join(root, 'test')).existsSync()) {
        results.add(await _commandResult(root, 'flutter.tests', ['test']));
      } else {
        results.add(
          const CheckResult(
            checkId: 'flutter.tests',
            status: CheckStatus.warning,
            summary: 'No test directory was found.',
            remediation: 'Add automated unit, widget, or integration tests.',
          ),
        );
      }
    } else {
      for (final id in [
        'flutter.dependencies',
        'flutter.analyze',
        'flutter.tests',
      ]) {
        results.add(
          CheckResult(
            checkId: id,
            status: CheckStatus.skipped,
            summary: runCommands
                ? 'Not run because this is not a valid Flutter project.'
                : 'Command checks are disabled by project policy.',
          ),
        );
      }
    }
    results.add(await _buildResult(request, 'android', runBuilds));
    results.add(await _buildResult(request, 'ios', runBuilds));
    final tracked = await trackedFiles(root);
    final risky = tracked.where(_looksSecret).toList()..sort();
    results.add(
      CheckResult(
        checkId: 'flutter.secrets',
        status: risky.isEmpty ? CheckStatus.pass : CheckStatus.fail,
        summary: risky.isEmpty
            ? 'No likely secret files are tracked.'
            : '${risky.length} likely secret file(s) are tracked.',
        evidence: risky,
        remediation: risky.isEmpty
            ? null
            : 'Remove signing keys and service-account credentials from version control and rotate them.',
      ),
    );
    return results;
  }

  Future<CheckResult> _commandResult(
    String root,
    String id,
    List<String> args,
  ) async {
    final stopwatch = Stopwatch()..start();
    final code = await commandRunner('flutter', args, root);
    stopwatch.stop();
    return CheckResult(
      checkId: id,
      status: code == 0 ? CheckStatus.pass : CheckStatus.fail,
      summary: code == 0
          ? '`flutter ${args.join(' ')}` passed.'
          : '`flutter ${args.join(' ')}` exited $code.',
      remediation: code == 0
          ? null
          : 'Run the command locally and resolve every reported error.',
      durationMilliseconds: stopwatch.elapsedMilliseconds,
    );
  }

  Future<CheckResult> _buildResult(
    CheckRequest request,
    String platform,
    bool runBuilds,
  ) async {
    final id = 'flutter.${platform}_build';
    if (!request.platforms.contains(platform)) {
      return CheckResult(
        checkId: id,
        status: CheckStatus.skipped,
        summary: '$platform is not a selected target.',
      );
    }
    if (!runBuilds) {
      return CheckResult(
        checkId: id,
        status: CheckStatus.skipped,
        summary: 'Release builds are disabled by project policy.',
      );
    }
    if (platform == 'ios' && !Platform.isMacOS) {
      return const CheckResult(
        checkId: 'flutter.ios_build',
        status: CheckStatus.skipped,
        summary: 'iOS builds require a macOS host.',
      );
    }
    return _commandResult(
      request.projectRoot,
      id,
      platform == 'android'
          ? ['build', 'appbundle']
          : ['build', 'ipa', '--no-codesign'],
    );
  }
}

Future<int> _runCommand(
  String executable,
  List<String> arguments,
  String root,
) async =>
    (await Process.run(executable, arguments, workingDirectory: root)).exitCode;

Future<List<String>> _readTrackedFiles(String root) async {
  final result = await Process.run('git', ['ls-files'], workingDirectory: root);
  if (result.exitCode != 0) return const [];
  return (result.stdout as String)
      .split('\n')
      .where((line) => line.isNotEmpty)
      .toList();
}

bool _looksSecret(String file) => RegExp(
  r'(^|/)(key\.properties|.*\.(jks|keystore|p8|p12|mobileprovision)|service-account.*\.json|.*private.*key.*)$',
  caseSensitive: false,
).hasMatch(file);
