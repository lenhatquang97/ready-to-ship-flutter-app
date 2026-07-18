import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

enum FindingFilter { all, blockers, warnings, manual }

sealed class DoctorSessionIntent {
  const DoctorSessionIntent();
}

final class MoveSelectionIntent extends DoctorSessionIntent {
  const MoveSelectionIntent(this.delta);
  final int delta;
}

final class SetFilterIntent extends DoctorSessionIntent {
  const SetFilterIntent(this.filter);
  final FindingFilter filter;
}

final class SetQueryIntent extends DoctorSessionIntent {
  const SetQueryIntent(this.query);
  final String query;
}

final class ToggleSelectedIntent extends DoctorSessionIntent {
  const ToggleSelectedIntent();
}

final class BeginRerunIntent extends DoctorSessionIntent {
  const BeginRerunIntent();
}

final class ReplaceResultsIntent extends DoctorSessionIntent {
  const ReplaceResultsIntent(this.results, {this.running = false});
  final List<CheckResult> results;
  final bool running;
}

final class DoctorSession {
  const DoctorSession({
    this.results = const [],
    this.filter = FindingFilter.all,
    this.query = '',
    this.selectedIndex = 0,
    this.expandedCheckIds = const {},
    this.running = false,
  });

  final List<CheckResult> results;
  final FindingFilter filter;
  final String query;
  final int selectedIndex;
  final Set<String> expandedCheckIds;
  final bool running;

  List<CheckResult> get visibleFindings {
    final normalized = query.trim().toLowerCase();
    return results
        .where((result) {
          final matchesFilter = switch (filter) {
            FindingFilter.all => true,
            FindingFilter.blockers => result.status == CheckStatus.fail,
            FindingFilter.warnings => result.status == CheckStatus.warning,
            FindingFilter.manual => result.status == CheckStatus.manual,
          };
          return matchesFilter &&
              (normalized.isEmpty ||
                  result.checkId.toLowerCase().contains(normalized) ||
                  result.summary.toLowerCase().contains(normalized));
        })
        .toList(growable: false);
  }

  CheckResult? get selectedFinding {
    final visible = visibleFindings;
    if (visible.isEmpty) return null;
    return visible[selectedIndex.clamp(0, visible.length - 1)];
  }

  DoctorSession reduce(DoctorSessionIntent intent) => switch (intent) {
    MoveSelectionIntent(:final delta) => _copy(
      selectedIndex: _clampSelection(selectedIndex + delta),
    ),
    SetFilterIntent(:final filter) => _copy(filter: filter, selectedIndex: 0),
    SetQueryIntent(:final query) => _copy(query: query, selectedIndex: 0),
    ToggleSelectedIntent() => _toggleSelected(),
    BeginRerunIntent() => _copy(
      results: const [],
      selectedIndex: 0,
      expandedCheckIds: const {},
      running: true,
    ),
    ReplaceResultsIntent(:final results, :final running) => _copy(
      results: results,
      selectedIndex: 0,
      running: running,
    ),
  };

  DoctorSession _toggleSelected() {
    final selected = selectedFinding;
    if (selected == null) return this;
    final expanded = {...expandedCheckIds};
    if (!expanded.remove(selected.checkId)) expanded.add(selected.checkId);
    return _copy(expandedCheckIds: expanded);
  }

  int _clampSelection(int value) {
    final length = visibleFindings.length;
    return length == 0 ? 0 : value.clamp(0, length - 1);
  }

  DoctorSession _copy({
    List<CheckResult>? results,
    FindingFilter? filter,
    String? query,
    int? selectedIndex,
    Set<String>? expandedCheckIds,
    bool? running,
  }) => DoctorSession(
    results: results ?? this.results,
    filter: filter ?? this.filter,
    query: query ?? this.query,
    selectedIndex: selectedIndex ?? this.selectedIndex,
    expandedCheckIds: expandedCheckIds ?? this.expandedCheckIds,
    running: running ?? this.running,
  );
}
