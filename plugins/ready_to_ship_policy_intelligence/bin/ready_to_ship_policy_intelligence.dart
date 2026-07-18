import 'package:ready_to_ship_plugin_sdk/ready_to_ship_plugin_sdk.dart';
import 'package:ready_to_ship_policy_intelligence/ready_to_ship_policy_intelligence.dart';

Future<void> main(List<String> arguments) =>
    runPlugin(PolicyIntelligencePlugin(), arguments: arguments);
