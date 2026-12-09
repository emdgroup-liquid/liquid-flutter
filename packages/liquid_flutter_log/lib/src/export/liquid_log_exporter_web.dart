import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'liquid_log_export.dart';

/// Downloads a serialized export in the browser.
typedef LiquidLogBrowserDownload = void Function({
  required String fileName,
  required String content,
  required String mimeType,
});

/// Creates the default exporter for the web.
///
/// The browser has no durable file persistence, so exports are delivered as a
/// download while the console keeps reading from the in-memory log.
LiquidLogExporter createLiquidLogExporter() {
  return LiquidLogSerializingExporter(
    delivery: BrowserLiquidLogExportDelivery(),
  );
}

/// Downloads log exports through a temporary object URL.
///
/// [download] is injectable so the browser delivery can be tested without
/// starting a real download.
class BrowserLiquidLogExportDelivery implements LiquidLogExportDelivery {
  /// Creates a browser download delivery.
  BrowserLiquidLogExportDelivery({LiquidLogBrowserDownload? download})
      : _download = download ?? _downloadInBrowser;

  final LiquidLogBrowserDownload _download;

  @override
  Future<void> deliver(LiquidLogExportDocument document) async {
    _download(
      fileName: document.fileName,
      content: document.content,
      mimeType: document.mimeType,
    );
  }
}

void _downloadInBrowser({
  required String fileName,
  required String content,
  required String mimeType,
}) {
  final blob = web.Blob(
    [content.toJS].toJS,
    web.BlobPropertyBag(type: mimeType),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName
    ..style.display = 'none';
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  web.URL.revokeObjectURL(url);
}
