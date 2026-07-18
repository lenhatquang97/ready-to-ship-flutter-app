import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

abstract interface class PluginClient {
  PluginManifest get manifest;

  Future<List<CheckResult>> check(CheckRequest request);
}

abstract interface class CancellablePluginClient implements PluginClient {
  Future<void> cancel();
}
