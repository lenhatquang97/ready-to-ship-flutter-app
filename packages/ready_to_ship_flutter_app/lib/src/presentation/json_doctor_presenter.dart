import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

import '../report_renderer.dart';

final class JsonDoctorPresenter {
  const JsonDoctorPresenter();

  String present(DoctorReport report) => renderJsonReport(report);
}
