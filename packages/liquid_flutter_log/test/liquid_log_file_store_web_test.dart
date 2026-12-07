@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter_log/liquid_flutter_log.dart';

void main() {
  test('file persistence is unavailable on the web and is a no-op sink',
      () async {
    expect(LiquidLogFileStore.isSupported, isFalse);

    final store = LiquidLogFileStore(directory: 'unsupported');
    expect(
      () => store.add(
        LiquidLogEntry(
          timestamp: DateTime.now(),
          level: LiquidLogLevel.info,
          source: 'web',
          message: 'ignored',
        ),
      ),
      returnsNormally,
    );
    await expectLater(store.flush(), completes);
    await expectLater(store.close(), completes);
  });

  test('memory and controller logging still work on the web', () async {
    final controller = LiquidLogController(captureErrors: false);
    addTearDown(controller.dispose);

    controller.logger('web').info('still in memory');

    expect(controller.entries.single.message, 'still in memory');
    await controller.flush();
  });
}
