import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(
  Widget child, {
  MediaQueryData? mediaQuery,
  bool resizeToAvoidBottomInset = true,
}) {
  final theme = LdTheme();
  return LdThemeProvider(
    theme: theme,
    child: MaterialApp(
      localizationsDelegates: const [
        DefaultMaterialLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
        LiquidLocalizations.delegate,
      ],
      builder: (context, inner) => mediaQuery == null ? inner! : MediaQuery(data: mediaQuery, child: inner!),
      home: Scaffold(
        resizeToAvoidBottomInset: resizeToAvoidBottomInset,
        body: child,
      ),
    ),
  );
}

void main() {
  testWidgets('preserveTextFieldFocus keeps focus on outside dismissal', (
    tester,
  ) async {
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    var outsideTaps = 0;

    await tester.pumpWidget(
      _app(
        Column(
          children: [
            TextField(
              focusNode: focusNode,
              onTapOutside: (_) {
                outsideTaps++;
                focusNode.unfocus();
              },
            ),
            LdContextMenu(
              preserveTextFieldFocus: true,
              positionMode: LdContextPositionMode.relativeTrigger,
              zoomMode: LdContextZoomMode.never,
              scaleFromTrigger: false,
              builder: (context, isShuttle, open, isOpen, child) => TextFieldTapRegion(
                child: LdButton(
                  onPressed: open,
                  noFocusOnTap: true,
                  child: const Text('Open'),
                ),
              ),
              menuBuilder: (context) => const SizedBox(
                width: 120,
                height: 60,
                child: Center(child: Text('Menu item')),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    focusNode.requestFocus();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Menu item'), findsOneWidget);
    expect(focusNode.hasFocus, isTrue);
    outsideTaps = 0;

    await tester.tapAt(const Offset(700, 500));
    await tester.pumpAndSettle();

    expect(find.text('Menu item'), findsNothing);
    expect(outsideTaps, 0);
    expect(focusNode.hasFocus, isTrue);
  });

  testWidgets('placeAboveTrigger flips menu above trigger when below is occluded', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    const mediaQuery = MediaQueryData(
      size: Size(400, 600),
      viewInsets: EdgeInsets.only(bottom: 300),
    );

    await tester.pumpWidget(
      _app(
        Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 300),
            child: LdContextMenu(
              positionMode: LdContextPositionMode.relativeTrigger,
              zoomMode: LdContextZoomMode.never,
              scaleFromTrigger: false,
              placeAboveTrigger: true,
              builder: (context, isShuttle, open, isOpen, child) =>
                  LdButton(onPressed: open, child: const Text('Open')),
              menuBuilder: (context) => const SizedBox(
                width: 140,
                height: 120,
                child: Center(child: Text('Menu item')),
              ),
            ),
          ),
        ),
        mediaQuery: mediaQuery,
        resizeToAvoidBottomInset: false,
      ),
    );
    await tester.pump();

    final triggerRect = tester.getRect(find.text('Open'));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final menuRect = tester.getRect(find.text('Menu item'));
    expect(menuRect.bottom, lessThanOrEqualTo(triggerRect.top));
    expect(menuRect.bottom, lessThanOrEqualTo(600 - 300));
  });

  testWidgets('placeAboveTrigger flips menu above cursor in relative cursor mode', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      _app(
        LdContextMenu(
          positionMode: LdContextPositionMode.relativeCursor,
          zoomMode: LdContextZoomMode.never,
          scaleFromTrigger: false,
          placeAboveTrigger: true,
          builder: (context, isShuttle, open, isOpen, child) => LdButton(onPressed: open, child: const Text('Open')),
          menuBuilder: (context) => const SizedBox(
            width: 140,
            height: 120,
            child: Center(child: Text('Menu item')),
          ),
        ),
      ),
    );
    await tester.pump();

    const cursorPosition = Offset(200, 550);
    final state = tester.state<LdContextMenuState>(find.byType(LdContextMenu));
    state.open(globalPosition: cursorPosition);
    await tester.pumpAndSettle();

    final menuRect = tester.getRect(find.text('Menu item'));
    expect(menuRect.bottom, lessThanOrEqualTo(cursorPosition.dy - 5));
  });
}
