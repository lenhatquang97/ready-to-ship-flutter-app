import 'package:ready_to_ship_core/ready_to_ship_core.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

import 'application/streaming_doctor_run.dart';
import 'config.dart';
import 'plugin_client.dart';

final class DoctorService {
  Future<DoctorReport> run({
    required String projectRoot,
    required ProjectConfig config,
    required Map<String, PluginClient> clients,
    required bool offline,
    Iterable<String> secretValues = const [],
  }) async {
    final events = StreamingDoctorRun(
      config: config,
      clients: clients,
      secretValues: secretValues,
    ).execute(DoctorRunRequest(projectRoot: projectRoot, offline: offline));
    await for (final event in events) {
      if (event is DoctorRunCompleted) return event.report;
    }
    throw StateError('Doctor run ended without a report.');
  }
}
