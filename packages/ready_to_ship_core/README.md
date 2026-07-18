# ready_to_ship_core

Pure domain state and application contracts for Ready-to-Ship Flutter App.

This package owns deterministic scoring, doctor lifecycle events, filtering, search, selection, expansion, and the `DoctorRun` port. It deliberately excludes terminal, filesystem, process, HTTP, and CLI framework dependencies so plugins and alternative presenters can reuse the same readiness decisions.

Most developers should install [`ready_to_ship_flutter_app`](https://pub.dev/packages/ready_to_ship_flutter_app). Use this package when building a compatible presenter or application adapter.
