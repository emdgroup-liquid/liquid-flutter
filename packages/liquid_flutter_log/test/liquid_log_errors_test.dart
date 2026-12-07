import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_log/liquid_flutter_log.dart';

/// The handlers installed before a test started, restored in [tearDown] so a
/// failing assertion never leaks global error handlers into other tests.
FlutterExceptionHandler? _savedFlutterErrorHandler;
bool Function(Object, StackTrace)? _savedPlatformErrorHandler;

/// Keeps the expected console dump of a deliberately uncaught error out of the
/// test output.
void _muteDebugPrint() {
  final saved = debugPrint;
  debugPrint = (String? message, {int? wrapWidth}) {};
  addTearDown(() => debugPrint = saved);
}

void main() {
  setUp(() {
    _savedFlutterErrorHandler = FlutterError.onError;
    _savedPlatformErrorHandler = PlatformDispatcher.instance.onError;
  });

  tearDown(() {
    FlutterError.onError = _savedFlutterErrorHandler;
    PlatformDispatcher.instance.onError = _savedPlatformErrorHandler;
  });

  FlutterErrorDetails details([Object? exception]) => FlutterErrorDetails(
        exception: exception ?? StateError('boom'),
        stack: StackTrace.current,
        library: 'liquid_flutter_log test',
      );

  test(
      'installErrorHandlers captures FlutterError.onError without a '
      'previous handler', () {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    final errorDetails = details();
    FlutterError.onError = null;
    _muteDebugPrint();

    controller.installErrorHandlers();

    expect(FlutterError.onError, isNotNull);
    FlutterError.onError!(errorDetails);

    final entry = controller.entries.single;
    expect(entry.source, 'liquid.errors');
    expect(entry.category, 'error');
    expect(entry.action, 'uncaught');
    expect(entry.level, LiquidLogLevel.error);
    expect(entry.message, contains('boom'));
    expect(entry.error, same(errorDetails.exception));
    expect(entry.stackTrace, same(errorDetails.stack));
  });

  test('a missing previous Flutter handler still reports to the console', () {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    FlutterError.onError = null;
    final savedDebugPrint = debugPrint;
    final printed = <String>[];
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null) {
        printed.add(message);
      }
    };
    addTearDown(() => debugPrint = savedDebugPrint);

    controller.installErrorHandlers();
    FlutterError.onError!(details());

    expect(printed.join('\n'), contains('boom'));
    expect(controller.entries, hasLength(1));
  });

  test('a previously installed Flutter handler still runs after logging', () {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    final received = <FlutterErrorDetails>[];
    FlutterError.onError = received.add;
    final errorDetails = details();

    controller.installErrorHandlers();
    FlutterError.onError!(errorDetails);

    expect(received, [same(errorDetails)]);
    expect(controller.entries.single.error, same(errorDetails.exception));
  });

  test(
      'a previously installed PlatformDispatcher handler keeps its return '
      'value', () {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    final received = <Object>[];
    PlatformDispatcher.instance.onError = (error, stack) {
      received.add(error);
      return true;
    };
    final error = StateError('platform boom');
    final stack = StackTrace.current;

    controller.installErrorHandlers();
    final handled = PlatformDispatcher.instance.onError!(error, stack);

    expect(handled, isTrue);
    expect(received, [same(error)]);
    final entry = controller.entries.single;
    expect(entry.source, 'liquid.errors');
    expect(entry.category, 'error');
    expect(entry.level, LiquidLogLevel.error);
    expect(entry.message, contains('platform boom'));
    expect(entry.error, same(error));
    expect(entry.stackTrace, same(stack));
  });

  test(
      'without a previous PlatformDispatcher handler the default result is '
      'returned', () {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    PlatformDispatcher.instance.onError = null;

    controller.installErrorHandlers();
    final handled = PlatformDispatcher.instance.onError!(
      StateError('unhandled'),
      StackTrace.current,
    );

    expect(handled, isFalse);
    expect(controller.entries, hasLength(1));
  });

  test('restoreErrorHandlers puts both previous handlers back', () {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    void previousFlutterHandler(FlutterErrorDetails _) {}
    bool previousPlatformHandler(Object _, StackTrace __) => true;
    FlutterError.onError = previousFlutterHandler;
    PlatformDispatcher.instance.onError = previousPlatformHandler;

    controller.installErrorHandlers();
    expect(FlutterError.onError, isNot(same(previousFlutterHandler)));
    expect(
      PlatformDispatcher.instance.onError,
      isNot(same(previousPlatformHandler)),
    );

    controller.restoreErrorHandlers();

    expect(FlutterError.onError, same(previousFlutterHandler));
    expect(PlatformDispatcher.instance.onError, same(previousPlatformHandler));
  });

  test('disposal restores both previous handlers', () async {
    final controller = LiquidLogController();
    void previousFlutterHandler(FlutterErrorDetails _) {}
    bool previousPlatformHandler(Object _, StackTrace __) => false;
    FlutterError.onError = previousFlutterHandler;
    PlatformDispatcher.instance.onError = previousPlatformHandler;

    controller.installErrorHandlers();
    await controller.dispose();

    expect(FlutterError.onError, same(previousFlutterHandler));
    expect(PlatformDispatcher.instance.onError, same(previousPlatformHandler));
  });

  test('restoration does not clobber a handler installed later by the app', () {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    FlutterError.onError = (details) {};
    controller.installErrorHandlers();

    void laterHandler(FlutterErrorDetails _) {}
    bool laterPlatformHandler(Object _, StackTrace __) => true;
    FlutterError.onError = laterHandler;
    PlatformDispatcher.instance.onError = laterPlatformHandler;

    controller.restoreErrorHandlers();

    expect(FlutterError.onError, same(laterHandler));
    expect(PlatformDispatcher.instance.onError, same(laterPlatformHandler));
  });

  test('repeated installs do not double-log or double-chain', () {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    var calls = 0;
    FlutterError.onError = (details) => calls++;
    final errorDetails = details();

    controller.installErrorHandlers();
    controller.installErrorHandlers();
    controller.installErrorHandlers();
    FlutterError.onError!(errorDetails);

    expect(controller.entries, hasLength(1));
    expect(calls, 1);
  });

  test('entries keep error and stack-trace context after JSON export', () {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    FlutterError.onError = null;
    _muteDebugPrint();
    final stack = StackTrace.fromString('#0 test frame');
    final errorDetails = FlutterErrorDetails(
      exception: ArgumentError('bad argument'),
      stack: stack,
    );

    controller.installErrorHandlers();
    FlutterError.onError!(errorDetails);

    final json = controller.entries.single.toJson();
    expect(json['error'], contains('bad argument'));
    expect(json['stackTrace'], contains('test frame'));
  });

  testWidgets('LiquidLogScope installs error handlers by default',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    final previous = FlutterError.onError;

    await tester.pumpWidget(
      LiquidLogScope(
        controller: controller,
        child: LdThemeProvider(
          theme: LdTheme(),
          child: const SizedBox(),
        ),
      ),
    );

    expect(FlutterError.onError, isNot(same(previous)));

    FlutterError.onError!(details());
    expect(tester.takeException(), isA<StateError>());
    expect(controller.entries.single.category, 'error');

    await tester.pumpWidget(const SizedBox());
    expect(FlutterError.onError, same(previous));
  });

  testWidgets('LiquidLogScope(captureErrors: false) leaves handlers untouched',
      (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);
    final previousFlutterHandler = FlutterError.onError;
    final previousPlatformHandler = PlatformDispatcher.instance.onError;

    await tester.pumpWidget(
      LiquidLogScope(
        controller: controller,
        captureErrors: false,
        child: LdThemeProvider(
          theme: LdTheme(),
          child: const SizedBox(),
        ),
      ),
    );

    expect(FlutterError.onError, same(previousFlutterHandler));
    expect(PlatformDispatcher.instance.onError, same(previousPlatformHandler));
    expect(controller.entries, isEmpty);

    await tester.pumpWidget(const SizedBox());
    expect(FlutterError.onError, same(previousFlutterHandler));
    expect(PlatformDispatcher.instance.onError, same(previousPlatformHandler));
  });

  testWidgets('an owned scope controller installs and restores handlers',
      (tester) async {
    late LiquidLogController controller;
    final previous = FlutterError.onError;

    await tester.pumpWidget(
      LdThemeProvider(
        theme: LdTheme(),
        child: LiquidLogScope(
          child: Builder(
            builder: (context) {
              controller = LiquidLogScope.of(context);
              return const SizedBox();
            },
          ),
        ),
      ),
    );

    expect(FlutterError.onError, isNot(same(previous)));

    FlutterError.onError!(details());
    expect(tester.takeException(), isA<StateError>());
    expect(controller.entries.single.category, 'error');

    await tester.pumpWidget(const SizedBox());
    expect(FlutterError.onError, same(previous));
  });
}
