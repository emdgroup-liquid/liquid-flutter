import 'package:flutter_test/flutter_test.dart';
import 'package:liquid/log/log_demo.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_log/liquid_flutter_log.dart';
import 'package:material_ui/material_ui.dart';

/// Mirrors the app root in `main.dart`: one scope, one controller, Liquid
/// theme and localization delegates.
Widget _app({required LiquidLogController controller, required Widget child}) {
  ldDisableAnimations = true;
  return LiquidLogScope(
    controller: controller,
    captureErrors: false,
    child: LdThemeProvider(
      theme: LdTheme(),
      child: MaterialApp(
        localizationsDelegates: liquidLocalizationsDelegates,
        supportedLocales: LiquidLocalizations.supportedLocales,
        home: child,
      ),
    ),
  );
}

void main() {
  testWidgets('the example log demo records a keyed interaction and opens the console', (tester) async {
    final controller = LiquidLogController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(_app(controller: controller, child: const LogDemo()));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('logDemoButton')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('logDemoButton')));
    await tester.pump();

    final buttonEntries = controller.entries.where((entry) => entry.componentId == 'log-demo-button');
    expect(buttonEntries, hasLength(1));
    expect(buttonEntries.single.source, LiquidLogController.interactionSource);
    expect(buttonEntries.single.action, 'pressed');
    expect(buttonEntries.single.message, 'Button "log-demo-button" pressed');

    await tester.ensureVisible(find.byKey(const ValueKey('logDemoOpenConsole')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('logDemoOpenConsole')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('liquidLogConsoleModal')), findsOneWidget);
    expect(find.text('Button "log-demo-button" pressed'), findsWidgets);
  });
}
