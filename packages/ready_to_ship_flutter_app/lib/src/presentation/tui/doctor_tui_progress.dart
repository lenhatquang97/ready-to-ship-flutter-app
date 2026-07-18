final class DoctorTuiProgress {
  const DoctorTuiProgress({
    this.pluginIds = const [],
    this.activePluginIds = const {},
    this.completedPluginIds = const {},
    this.failedPluginIds = const {},
  });

  final List<String> pluginIds;
  final Set<String> activePluginIds;
  final Set<String> completedPluginIds;
  final Set<String> failedPluginIds;

  int get total => pluginIds.length;
  int get finished => {...completedPluginIds, ...failedPluginIds}.length;
  double get fraction => total == 0 ? 0 : finished / total;

  DoctorTuiProgress start(List<String> ids) =>
      DoctorTuiProgress(pluginIds: List.unmodifiable(ids));

  DoctorTuiProgress markStarted(String id) =>
      _copy(activePluginIds: {...activePluginIds, id});

  DoctorTuiProgress markCompleted(String id) => _copy(
    activePluginIds: {...activePluginIds}..remove(id),
    completedPluginIds: {...completedPluginIds, id},
  );

  DoctorTuiProgress markFailed(String id) => _copy(
    activePluginIds: {...activePluginIds}..remove(id),
    failedPluginIds: {...failedPluginIds, id},
  );

  DoctorTuiProgress _copy({
    Set<String>? activePluginIds,
    Set<String>? completedPluginIds,
    Set<String>? failedPluginIds,
  }) => DoctorTuiProgress(
    pluginIds: pluginIds,
    activePluginIds: activePluginIds ?? this.activePluginIds,
    completedPluginIds: completedPluginIds ?? this.completedPluginIds,
    failedPluginIds: failedPluginIds ?? this.failedPluginIds,
  );
}
