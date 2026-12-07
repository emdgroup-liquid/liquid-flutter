/// Flutter integration and activation for Liquid Log.
///
/// Install a [LiquidLogScope] once at the app root. Instrumented Liquid
/// components then emit interaction events through the scope, and the scope
/// re-exports the complete `liquid_log` core for custom logging.
library;

export 'package:liquid_log/liquid_log.dart';

export 'src/console/liquid_log_console.dart';
export 'src/liquid_log_controller.dart';
export 'src/liquid_log_navigator_observer.dart';
export 'src/liquid_log_scope.dart';
export 'src/liquid_log_state_mixin.dart';
