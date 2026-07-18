import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

DoctorReport calculateReport({
  required List<CheckDefinition> definitions,
  required List<CheckResult> results,
  required double threshold,
  Map<String, double> weightOverrides = const {},
  List<String> diagnostics = const [],
}) {
  final byId = {for (final result in results) result.checkId: result};
  final evaluatedResults = <CheckResult>[];
  var earned = 0.0;
  var possible = 0.0;
  var criticalFailure = false;
  final categoryEarned = <String, double>{};
  final categoryPossible = <String, double>{};
  for (final definition in definitions) {
    final result =
        byId[definition.id] ??
        CheckResult(
          checkId: definition.id,
          status: CheckStatus.fail,
          summary: 'Plugin did not return this required check.',
        );
    evaluatedResults.add(result);
    if (result.status == CheckStatus.skipped) continue;
    final weight = weightOverrides[definition.id] ?? definition.defaultWeight;
    final factor = switch (result.status) {
      CheckStatus.pass => 1.0,
      CheckStatus.warning => 0.5,
      CheckStatus.fail || CheckStatus.manual || CheckStatus.skipped => 0.0,
    };
    possible += weight;
    earned += weight * factor;
    categoryPossible.update(
      definition.category,
      (value) => value + weight,
      ifAbsent: () => weight,
    );
    categoryEarned.update(
      definition.category,
      (value) => value + weight * factor,
      ifAbsent: () => weight * factor,
    );
    if (definition.critical && result.status == CheckStatus.fail) {
      criticalFailure = true;
    }
  }
  final score = possible == 0 ? 0.0 : earned / possible * 100;
  evaluatedResults.addAll(
    results.where(
      (result) =>
          !definitions.any((definition) => definition.id == result.checkId),
    ),
  );
  return DoctorReport(
    score: score,
    threshold: threshold,
    ready: diagnostics.isEmpty && score >= threshold && !criticalFailure,
    hasCriticalFailure: criticalFailure,
    categoryScores: {
      for (final entry in categoryPossible.entries)
        entry.key: (categoryEarned[entry.key] ?? 0) / entry.value * 100,
    },
    results: evaluatedResults,
    diagnostics: diagnostics,
  );
}
