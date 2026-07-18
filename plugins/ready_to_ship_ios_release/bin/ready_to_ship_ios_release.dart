import 'package:ready_to_ship_ios_release/ready_to_ship_ios_release.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

Future<void> main(List<String> arguments) =>
    runPlugin(IosReleasePlugin(), arguments: arguments);
