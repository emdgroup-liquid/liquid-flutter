import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_test_utils/ld_frame.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

final _contentKey = GlobalKey();

Widget _harness({Size size = const Size(1000, 700)}) {
  return ldFrame(
    size: LdThemeSize.m,
    brightnessMode: LdThemeBrightnessMode.light,
    child: MaterialApp(
      localizationsDelegates: liquidLocalizationsDelegates,
      home: Builder(
        builder: (context) => LdScaffold(
          body: Center(
            child: LdButton(
              onPressed: () => Navigator.of(context).push(
                LdModalRoute<void>(
                  context: context,
                  modalTypeMode: LdModalTypeMode.palette,
                  barrierLabel: "Close palette",
                  pageBuilder: (context) => ColoredBox(
                    key: _contentKey,
                    color: Colors.black12,
                    child: Material(
                      type: MaterialType.transparency,
                      child: const Center(child: TextField(autofocus: true)),
                    ),
                  ),
                ),
              ),
              child: const Text('Open palette'),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets("palette mode gives the page a bare full-screen canvas", (tester) async {
    tester.view.physicalSize = const Size(1000, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_harness());
    await tester.tap(find.text('Open palette'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // No sheet/dialog chrome: content is exactly the screen, not a centred box.
    expect(tester.getSize(find.byKey(_contentKey)), const Size(1000, 700));

    final paletteContext = tester.element(find.byKey(_contentKey));
    expect(ModalRoute.of(paletteContext), isA<LdModalRoute<void>>());
    expect(ModalRoute.of(paletteContext)!.isCurrent, isTrue);

    // Route content is a surface, and the route is non-opaque so a palette's
    // own blurred scrim can show the page behind it.
    expect(LdSurfaceInfo.of(paletteContext).isSurface, isTrue);
    expect((ModalRoute.of(paletteContext)! as LdModalRoute<void>).opaque, isFalse);
    expect(Provider.of<LdModalRouteInfo?>(paletteContext, listen: false)!.isSheet, isFalse);

    // Quick open: shorter than a normal modal transition.
    expect(
      (ModalRoute.of(paletteContext)! as LdModalRoute<void>).transitionDuration,
      const Duration(milliseconds: 120),
    );

    // Barrier is transparent (the page draws its own scrim) but still modal:
    // Flutter drops the coloured barrier when the colour is fully transparent,
    // so the barrier carries no tint.
    final barrier = tester.widget<ModalBarrier>(find.byType(ModalBarrier).last);
    expect(barrier.color?.a ?? 0, 0);

    // Autofocused content receives focus, so palettes can type immediately.
    final editable = tester.widget<EditableText>(find.byType(EditableText));
    expect(editable.focusNode.hasFocus, isTrue);

    // The page below stays mounted.
    expect(find.text('Open palette'), findsOneWidget);

    // System back dismisses the palette, not the page.
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(_contentKey), findsNothing);
    expect(find.text('Open palette'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("palette falls back to a sheet on narrow screens", (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_harness());
    await tester.tap(find.text('Open palette'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final paletteContext = tester.element(find.byKey(_contentKey));
    final route = ModalRoute.of(paletteContext)! as LdModalRoute<void>;
    expect(route.modalTypeMode, LdModalTypeMode.palette);

    // Sheet presentation: bottom anchored, full width, shorter than the screen.
    expect(Provider.of<LdModalRouteInfo?>(paletteContext, listen: false)!.isSheet, isTrue);
    final size = tester.getSize(find.byKey(_contentKey));
    expect(size.width, 390);
    expect(size.height, greaterThan(0));
    expect(size.height, lessThan(844));

    // No scrim of its own in sheet mode, so the route supplies the tint.
    final barrier = tester.widget<ModalBarrier>(find.byType(ModalBarrier).last);
    expect(barrier.color, isNotNull);

    // Sheet slide, not the instant wide-palette fade.
    expect(route.transitionDuration, const Duration(milliseconds: 260));

    expect(tester.takeException(), isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  });
}
