import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

const _menuKey = Key('menu');

Widget _wrapOverlay(
  Widget overlay, {
  EdgeInsets viewInsets = EdgeInsets.zero,
  EdgeInsets viewPadding = EdgeInsets.zero,
}) {
  return LdThemeProvider(
    child: MaterialApp(
      localizationsDelegates: liquidLocalizationsDelegates,
      home: Builder(
        builder: (context) {
          final mediaQuery = MediaQuery.of(context).copyWith(
            viewInsets: viewInsets,
            viewPadding: viewPadding,
          );
          return MediaQuery(
            data: mediaQuery,
            child: Scaffold(
              resizeToAvoidBottomInset: false,
              body: overlay,
            ),
          );
        },
      ),
    ),
  );
}

LdSuggestionOverlay _overlay({
  required ValueListenable<Rect?> anchorRectListenable,
  required FocusScopeNode focusNode,
  required VoidCallback onBarrierDismiss,
  LdSuggestionAnchor anchor = LdSuggestionAnchor.field,
  LdSuggestionMenuPosition Function(BuildContext, Rect)? positionBuilder,
  double maxHeight = LdSuggestionMenu.defaultMaxHeight,
}) {
  return LdSuggestionOverlay(
    anchorRectListenable: anchorRectListenable,
    anchor: anchor,
    positionBuilder: positionBuilder,
    maxHeight: maxHeight,
    onBarrierDismiss: onBarrierDismiss,
    suggestionsFocusNode: focusNode,
    builder: (context) => LdSuggestionMenu(
      key: _menuKey,
      maxHeight: maxHeight,
      child: const SizedBox(
        height: 48,
        child: Center(child: Text('Suggestion')),
      ),
    ),
  );
}

void _setViewSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  group('LdSuggestionOverlay', () {
    testWidgets('field anchor positions menu below anchor and follows anchor changes', (tester) async {
      _setViewSize(tester, const Size(400, 800));
      final anchorRect = ValueNotifier<Rect?>(const Rect.fromLTWH(20, 30, 200, 40));
      final focusNode = FocusScopeNode();
      addTearDown(anchorRect.dispose);
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        _wrapOverlay(
          _overlay(
            anchorRectListenable: anchorRect,
            focusNode: focusNode,
            onBarrierDismiss: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Suggestion'), findsOneWidget);
      var menuRect = tester.getRect(find.byKey(_menuKey));
      expect(menuRect.left, 20);
      expect(menuRect.top, 74);
      expect(menuRect.width, 200);

      anchorRect.value = const Rect.fromLTWH(40, 100, 120, 30);
      await tester.pump();

      menuRect = tester.getRect(find.byKey(_menuKey));
      expect(menuRect.left, 40);
      expect(menuRect.top, 134);
      expect(menuRect.width, 120);
    });

    testWidgets('caret anchor positions menu from the caret line box', (tester) async {
      _setViewSize(tester, const Size(400, 800));
      final anchorRect = ValueNotifier<Rect?>(const Rect.fromLTWH(45, 60, 2, 18));
      final focusNode = FocusScopeNode();
      addTearDown(anchorRect.dispose);
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        _wrapOverlay(
          LdSuggestionOverlay(
            anchorRectListenable: anchorRect,
            anchor: LdSuggestionAnchor.caret,
            onBarrierDismiss: () {},
            suggestionsFocusNode: focusNode,
            builder: (context) => const LdSuggestionMenu(
              key: _menuKey,
              child: SizedBox(
                width: 180,
                height: 48,
                child: Text('Suggestion'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final menuRect = tester.getRect(find.byKey(_menuKey));
      final borderWidth = LdTheme.of(tester.element(find.byKey(_menuKey))).borderWidth;
      expect(menuRect.left, 45);
      expect(menuRect.top, 82);
      expect(menuRect.width, 180 + 2 * borderWidth);
    });

    testWidgets('keyboard anchor floats menu above soft keyboard with horizontal padding', (tester) async {
      _setViewSize(tester, const Size(400, 800));
      final anchorRect = ValueNotifier<Rect?>(const Rect.fromLTWH(20, 700, 200, 40));
      final focusNode = FocusScopeNode();
      addTearDown(anchorRect.dispose);
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        _wrapOverlay(
          _overlay(
            anchorRectListenable: anchorRect,
            focusNode: focusNode,
            anchor: LdSuggestionAnchor.keyboard,
            onBarrierDismiss: () {},
          ),
          viewInsets: const EdgeInsets.only(bottom: 300),
        ),
      );
      await tester.pumpAndSettle();

      final menuRect = tester.getRect(find.byKey(_menuKey));
      expect(menuRect.left, 16);
      expect(menuRect.width, 368);
      expect(menuRect.bottom, 800 - 300 - 16);
    });

    testWidgets('bottom navigation bar position preserves legacy overlay geometry', (tester) async {
      _setViewSize(tester, const Size(400, 800));
      final anchorRect = ValueNotifier<Rect?>(const Rect.fromLTWH(20, 750, 300, 40));
      final focusNode = FocusScopeNode();
      addTearDown(anchorRect.dispose);
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        _wrapOverlay(
          LdSuggestionOverlay(
            anchorRectListenable: anchorRect,
            onBarrierDismiss: () {},
            suggestionsFocusNode: focusNode,
            positionBuilder: (context, rect) => LdSuggestionMenuPosition.bottomNavigationBar(
              anchorRect: rect,
              screenHeight: MediaQuery.of(context).size.height,
              topInset: MediaQuery.of(context).viewPadding.top,
            ),
            builder: (context) => const LdSuggestionMenu(
              key: _menuKey,
              maxHeight: null,
              child: SizedBox(height: 100, child: Text('Suggestion')),
            ),
          ),
          viewPadding: const EdgeInsets.only(top: 24),
        ),
      );
      await tester.pumpAndSettle();

      final menuRect = tester.getRect(find.byKey(_menuKey));
      expect(menuRect.left, 16);
      expect(menuRect.right, 384);
      expect(menuRect.top, 24);
      expect(menuRect.bottom, 800 - (800 - 750) - 32);
    });

    testWidgets('barrier tap fades out then calls onBarrierDismiss', (tester) async {
      _setViewSize(tester, const Size(400, 800));
      final anchorRect = ValueNotifier<Rect?>(const Rect.fromLTWH(20, 30, 200, 40));
      final focusNode = FocusScopeNode();
      var dismissed = false;
      addTearDown(anchorRect.dispose);
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        _wrapOverlay(
          _overlay(
            anchorRectListenable: anchorRect,
            focusNode: focusNode,
            onBarrierDismiss: () => dismissed = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final barrier = find.byWidgetPredicate(
        (widget) => widget is ModalBarrier && widget.onDismiss != null,
      );
      expect(barrier, findsOneWidget);

      await tester.tap(barrier);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(dismissed, isFalse);

      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      expect(dismissed, isTrue);
    });

    testWidgets('renders nothing while anchor rect is null', (tester) async {
      final anchorRect = ValueNotifier<Rect?>(null);
      final focusNode = FocusScopeNode();
      addTearDown(anchorRect.dispose);
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        _wrapOverlay(
          _overlay(
            anchorRectListenable: anchorRect,
            focusNode: focusNode,
            onBarrierDismiss: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Suggestion'), findsNothing);
      expect(
        find.byWidgetPredicate((widget) => widget is ModalBarrier && widget.onDismiss != null),
        findsNothing,
      );
    });
  });

  group('ldRectInOverlay', () {
    testWidgets('converts a render box rect into overlay coordinates', (tester) async {
      final boxKey = GlobalKey();
      late BuildContext overlayContext;

      await tester.pumpWidget(
        MaterialApp(
          home: Stack(
            children: [
              Positioned(
                left: 30,
                top: 40,
                child: Builder(
                  builder: (context) {
                    overlayContext = context;
                    return Transform.translate(
                      offset: const Offset(5, 7),
                      child: SizedBox(
                        key: boxKey,
                        width: 100,
                        height: 20,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final box = boxKey.currentContext!.findRenderObject()! as RenderBox;
      expect(ldRectInOverlay(overlayContext, box), tester.getRect(find.byKey(boxKey)));
    });

    testWidgets('returns null when the render box is missing or has no size', (tester) async {
      late BuildContext overlayContext;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              overlayContext = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(ldRectInOverlay(overlayContext, null), isNull);
    });
  });
}
