import 'package:ready_to_ship_android_release/ready_to_ship_android_release.dart';
import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';

Future<void> main(List<String> arguments) =>
    runPlugin(AndroidReleasePlugin(), arguments: arguments);
