import 'package:ready_to_ship_core/ready_to_ship_core.dart';

import 'tui/doctor_tui_state.dart';

typedef InteractiveDoctorRunner =
    Future<int> Function(
      DoctorRun run,
      DoctorRunRequest request,
      DoctorTuiState initialState,
      bool useColor,
    );
