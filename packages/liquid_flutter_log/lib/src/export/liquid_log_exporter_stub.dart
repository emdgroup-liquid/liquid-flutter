import 'liquid_log_export.dart';

/// Creates the default log exporter.
///
/// This fallback is used on platforms without native sharing or a browser.
/// Exporting reports that it is unsupported; the in-memory console still works.
LiquidLogExporter createLiquidLogExporter() {
  return const LiquidLogSerializingExporter(delivery: _UnsupportedDelivery());
}

class _UnsupportedDelivery implements LiquidLogExportDelivery {
  const _UnsupportedDelivery();

  @override
  Future<void> deliver(LiquidLogExportDocument document) async {
    throw UnsupportedError(
      'Exporting logs is not supported on this platform.',
    );
  }
}
