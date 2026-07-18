import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

sealed class DoctorRunEvent {
  const DoctorRunEvent();
}

final class DoctorRunStarted extends DoctorRunEvent {
  const DoctorRunStarted(this.pluginIds);
  final List<String> pluginIds;
}

final class PluginRunStarted extends DoctorRunEvent {
  const PluginRunStarted(this.pluginId);
  final String pluginId;
}

final class PluginRunCompleted extends DoctorRunEvent {
  const PluginRunCompleted(this.pluginId, this.results);
  final String pluginId;
  final List<CheckResult> results;
}

final class PluginRunFailed extends DoctorRunEvent {
  const PluginRunFailed(this.pluginId, this.diagnostic);
  final String pluginId;
  final String diagnostic;
}

final class DoctorRunCompleted extends DoctorRunEvent {
  const DoctorRunCompleted(this.report);
  final DoctorReport report;
}

final class DoctorRunCancelled extends DoctorRunEvent {
  const DoctorRunCancelled();
}
