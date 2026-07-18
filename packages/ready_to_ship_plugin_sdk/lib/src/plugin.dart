import 'models.dart';

abstract interface class ReadyToShipPlugin {
  PluginManifest get manifest;

  Future<List<CheckResult>> check(CheckRequest request);
}
