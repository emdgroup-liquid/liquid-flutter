/// Flutter integration and activation for Liquid Log.
///
/// Install a [LiquidLogScope] once at the app root. Instrumented Liquid
/// components then emit interaction events through the scope, and the scope
/// re-exports the complete `liquid_log` core for custom logging.
library;

export 'package:liquid_log/liquid_log.dart';

export 'src/console/liquid_log_console.dart';
export 'src/export/liquid_log_export.dart';
export 'src/export/liquid_log_exporter_stub.dart'
    if (dart.library.io) 'src/export/liquid_log_exporter_io.dart'
    if (dart.library.js_interop) 'src/export/liquid_log_exporter_web.dart';
export 'src/liquid_log_controller.dart';
export 'src/liquid_log_navigator_observer.dart';
export 'src/liquid_log_scope.dart';
export 'src/liquid_log_state_mixin.dart';
export 'src/persistence/liquid_log_file_store_stub.dart'
    if (dart.library.io) 'src/persistence/liquid_log_file_store_io.dart';
