import 'dart:convert';

import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

import 'presentation/terminal_text.dart';

String renderJsonReport(DoctorReport report) =>
    const JsonEncoder.withIndent('  ').convert(report.toJson());

String renderTextReport(DoctorReport report, {required bool useColor}) {
  final buffer = StringBuffer();
  final verdict = report.ready ? 'READY' : 'NOT READY';
  final decorated = useColor
      ? '${report.ready ? '\x1B[32m' : '\x1B[31m'}$verdict\x1B[0m'
      : verdict;
  buffer.writeln(
    '$decorated — ${report.score.toStringAsFixed(1)}% '
    '(threshold ${report.threshold.toStringAsFixed(1)}%)',
  );
  for (final entry in report.categoryScores.entries) {
    buffer.writeln(
      '  ${sanitizeTerminalText(entry.key)}: '
      '${entry.value.toStringAsFixed(1)}%',
    );
  }
  for (final result in report.results.where(
    (result) => result.status != CheckStatus.pass,
  )) {
    buffer.writeln(
      '[${result.status.name.toUpperCase()}] '
      '${sanitizeTerminalText(result.checkId)}: '
      '${sanitizeTerminalText(result.summary)}',
    );
    if (result.remediation case final String remediation) {
      buffer.writeln('  Fix: ${sanitizeTerminalText(remediation)}');
    }
  }
  for (final diagnostic in report.diagnostics) {
    buffer.writeln('[ERROR] ${sanitizeTerminalText(diagnostic)}');
  }
  return buffer.toString().trimRight();
}
