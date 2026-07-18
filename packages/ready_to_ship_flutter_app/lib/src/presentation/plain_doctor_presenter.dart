import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

import '../report_renderer.dart';

final class PlainDoctorPresenter {
  const PlainDoctorPresenter({required this.useColor});

  final bool useColor;

  String present(DoctorReport report) =>
      renderTextReport(report, useColor: useColor);
}
