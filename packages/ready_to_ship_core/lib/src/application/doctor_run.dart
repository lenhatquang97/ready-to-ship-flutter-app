import '../domain/doctor_run_event.dart';

final class DoctorRunRequest {
  const DoctorRunRequest({required this.projectRoot, this.offline = false});
  final String projectRoot;
  final bool offline;
}

abstract interface class DoctorRun {
  Stream<DoctorRunEvent> execute(DoctorRunRequest request);
  Future<void> cancel();
}
