import 'package:ready_to_ship_manual_release/ready_to_ship_manual_release.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

Future<void> main(List<String> arguments) =>
    runPlugin(ManualReleasePlugin(), arguments: arguments);
