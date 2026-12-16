@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter_log/liquid_flutter_log.dart';
import 'package:liquid_flutter_log/src/export/liquid_log_exporter_web.dart'
    show BrowserLiquidLogExportDelivery;

void main() {
  test('the web exporter hands a named download to the browser', () async {
    final downloads = <({String fileName, String content, String mimeType})>[];
    final exporter = LiquidLogSerializingExporter(
      delivery: BrowserLiquidLogExportDelivery(
        download: ({
          required String fileName,
          required String content,
          required String mimeType,
        }) {
          downloads.add((
            fileName: fileName,
            content: content,
            mimeType: mimeType,
          ));
        },
      ),
    );

    await exporter.export(
      LiquidLogExportRequest(
        entries: [
          LiquidLogEntry(
            timestamp: DateTime.utc(2026, 12, 7, 12, 34, 56, 789),
            level: LiquidLogLevel.error,
            source: 'web',
            message: 'Web export',
            route: '/web',
          ),
        ],
        format: LiquidLogExportFormat.text,
        suggestedFileName: 'liquid_log.txt',
      ),
    );

    expect(downloads, hasLength(1));
    expect(downloads.single.fileName, 'liquid_log.txt');
    expect(downloads.single.mimeType, 'text/plain');
    expect(downloads.single.content, contains('2026-12-07T12:34:56.789Z'));
    expect(downloads.single.content, contains('[ERROR] web: Web export'));
    expect(downloads.single.content, contains('route: /web'));
  });

  test('the default web exporter is available without native persistence', () {
    final exporter = createLiquidLogExporter();
    expect(exporter, isA<LiquidLogSerializingExporter>());
  });

  test('the default web exporter downloads through a browser object URL',
      () async {
    await expectLater(
      createLiquidLogExporter().export(
        LiquidLogExportRequest(
          entries: const [],
          format: LiquidLogExportFormat.json,
          suggestedFileName: 'liquid_log.json',
        ),
      ),
      completes,
    );
  });
}
