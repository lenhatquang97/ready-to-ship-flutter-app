import 'package:ready_to_ship_core/ready_to_ship_core.dart';

import 'doctor_tui_state.dart';

sealed class DoctorTuiAction {
  const DoctorTuiAction();
}

final class NoopTuiAction extends DoctorTuiAction {
  const NoopTuiAction();
}

final class MoveTuiAction extends DoctorTuiAction {
  const MoveTuiAction(this.delta);
  final int delta;
}

final class ToggleTuiAction extends DoctorTuiAction {
  const ToggleTuiAction();
}

final class SetExpansionTuiAction extends DoctorTuiAction {
  const SetExpansionTuiAction(this.expanded);
  final bool expanded;
}

final class CycleFilterTuiAction extends DoctorTuiAction {
  const CycleFilterTuiAction();
}

final class BeginSearchTuiAction extends DoctorTuiAction {
  const BeginSearchTuiAction();
}

final class AppendSearchTuiAction extends DoctorTuiAction {
  const AppendSearchTuiAction(this.text);
  final String text;
}

final class BackspaceSearchTuiAction extends DoctorTuiAction {
  const BackspaceSearchTuiAction();
}

final class SubmitSearchTuiAction extends DoctorTuiAction {
  const SubmitSearchTuiAction();
}

final class CancelSearchTuiAction extends DoctorTuiAction {
  const CancelSearchTuiAction();
}

final class CopyTuiAction extends DoctorTuiAction {
  const CopyTuiAction();
}

final class RerunTuiAction extends DoctorTuiAction {
  const RerunTuiAction();
}

final class ToggleHelpTuiAction extends DoctorTuiAction {
  const ToggleHelpTuiAction();
}

final class ResizeTuiAction extends DoctorTuiAction {
  const ResizeTuiAction(this.width, this.height);
  final int width;
  final int height;
}

final class QuitTuiAction extends DoctorTuiAction {
  const QuitTuiAction();
}

final class ConfirmCancellationTuiAction extends DoctorTuiAction {
  const ConfirmCancellationTuiAction();
}

final class DismissCancellationTuiAction extends DoctorTuiAction {
  const DismissCancellationTuiAction();
}

DoctorTuiState reduceDoctorTui(DoctorTuiState state, DoctorTuiAction action) =>
    switch (action) {
      NoopTuiAction() => state,
      MoveTuiAction(:final delta) => state.copyWith(
        session: state.session.reduce(MoveSelectionIntent(delta)),
      ),
      ToggleTuiAction() => state.copyWith(
        session: state.session.reduce(const ToggleSelectedIntent()),
      ),
      SetExpansionTuiAction(:final expanded) => state.copyWith(
        session: state.session.reduce(SetSelectedExpansionIntent(expanded)),
      ),
      CycleFilterTuiAction() => state.copyWith(
        session: state.session.reduce(
          SetFilterIntent(_nextFilter(state.session.filter)),
        ),
      ),
      BeginSearchTuiAction() => state.copyWith(
        searching: true,
        searchBuffer: state.session.query,
      ),
      AppendSearchTuiAction(:final text) => state.copyWith(
        searchBuffer: '${state.searchBuffer}$text',
      ),
      BackspaceSearchTuiAction() => state.copyWith(
        searchBuffer: state.searchBuffer.isEmpty
            ? ''
            : state.searchBuffer.substring(0, state.searchBuffer.length - 1),
      ),
      SubmitSearchTuiAction() => state.copyWith(
        searching: false,
        session: state.session.reduce(SetQueryIntent(state.searchBuffer)),
      ),
      CancelSearchTuiAction() => state.copyWith(
        searching: false,
        searchBuffer: state.session.query,
      ),
      CopyTuiAction() => state.copyWith(copyRequested: true),
      RerunTuiAction() => state.copyWith(
        rerunRequested: true,
        phase: DoctorTuiPhase.running,
        clearReport: true,
        session: state.session.reduce(const BeginRerunIntent()),
      ),
      ToggleHelpTuiAction() => state.copyWith(showHelp: !state.showHelp),
      ResizeTuiAction(:final width, :final height) => state.copyWith(
        width: width.clamp(20, 500),
        height: height.clamp(8, 200),
      ),
      QuitTuiAction() =>
        state.session.running
            ? state.copyWith(showCancelConfirmation: true)
            : state.copyWith(quitRequested: true),
      ConfirmCancellationTuiAction() => state.copyWith(
        cancelRequested: true,
        quitRequested: true,
        showCancelConfirmation: false,
      ),
      DismissCancellationTuiAction() => state.copyWith(
        showCancelConfirmation: false,
      ),
    };

FindingFilter _nextFilter(FindingFilter current) => switch (current) {
  FindingFilter.all => FindingFilter.blockers,
  FindingFilter.blockers => FindingFilter.warnings,
  FindingFilter.warnings => FindingFilter.manual,
  FindingFilter.manual => FindingFilter.all,
};
