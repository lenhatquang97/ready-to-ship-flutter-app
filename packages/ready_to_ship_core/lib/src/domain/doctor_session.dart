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

final class SetSelectedExpansionIntent extends DoctorSessionIntent {
  const SetSelectedExpansionIntent(this.expanded);
  final bool expanded;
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
    final findings = results.indexed
        .where((result) {
          final finding = result.$2;
          final matchesFilter = switch (filter) {
            FindingFilter.all => true,
            FindingFilter.blockers => finding.status == CheckStatus.fail,
            FindingFilter.warnings => finding.status == CheckStatus.warning,
            FindingFilter.manual => finding.status == CheckStatus.manual,
          };
          return matchesFilter &&
              (normalized.isEmpty ||
                  finding.checkId.toLowerCase().contains(normalized) ||
                  finding.summary.toLowerCase().contains(normalized));
        })
        .toList(growable: false);
    findings.sort((left, right) {
      final rank = _statusRank(
        left.$2.status,
      ).compareTo(_statusRank(right.$2.status));
      return rank != 0 ? rank : left.$1.compareTo(right.$1);
    });
    return findings.map((entry) => entry.$2).toList(growable: false);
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
    SetSelectedExpansionIntent(:final expanded) => _setSelectedExpansion(
      expanded,
    ),
    BeginRerunIntent() => _copy(
      results: const [],
      selectedIndex: 0,
      expandedCheckIds: const {},
      running: true,
    ),
    ReplaceResultsIntent(:final results, :final running) => _replaceResults(
      results,
      running,
    ),
  };

  DoctorSession _toggleSelected() {
    final selected = selectedFinding;
    if (selected == null) return this;
    final expanded = {...expandedCheckIds};
    if (!expanded.remove(selected.checkId)) expanded.add(selected.checkId);
    return _copy(expandedCheckIds: expanded);
  }

  DoctorSession _setSelectedExpansion(bool expanded) {
    final selected = selectedFinding;
    if (selected == null) return this;
    final next = {...expandedCheckIds};
    expanded ? next.add(selected.checkId) : next.remove(selected.checkId);
    return _copy(expandedCheckIds: next);
  }

  DoctorSession _replaceResults(List<CheckResult> results, bool running) {
    final selectedId = selectedFinding?.checkId;
    var next = _copy(results: results, selectedIndex: 0, running: running);
    if (selectedId == null) return next;
    final index = next.visibleFindings.indexWhere(
      (finding) => finding.checkId == selectedId,
    );
    if (index >= 0) next = next._copy(selectedIndex: index);
    return next;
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

int _statusRank(CheckStatus status) => switch (status) {
  CheckStatus.fail => 0,
  CheckStatus.warning => 1,
  CheckStatus.manual => 2,
  CheckStatus.pass => 3,
  CheckStatus.skipped => 4,
};
