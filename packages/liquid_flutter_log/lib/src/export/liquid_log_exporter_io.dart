import 'dart:convert';
import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

import 'liquid_log_export.dart';

/// Creates the default exporter for native platforms.
///
/// The export is written through the platform share sheet as a file so the
/// user can send it to other applications.
LiquidLogExporter createLiquidLogExporter() {
  return const LiquidLogSerializingExporter(
    delivery: SharePlusLiquidLogExportDelivery(),
  );
}

/// Shares log exports through the platform share sheet.
class SharePlusLiquidLogExportDelivery implements LiquidLogExportDelivery {
  /// Creates a share-sheet delivery.
  const SharePlusLiquidLogExportDelivery();

  @override
  Future<void> deliver(LiquidLogExportDocument document) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            Uint8List.fromList(utf8.encode(document.content)),
            mimeType: document.mimeType,
            name: document.fileName,
          ),
        ],
        fileNameOverrides: [document.fileName],
        title: document.fileName,
        subject: document.fileName,
      ),
    );
  }
}
