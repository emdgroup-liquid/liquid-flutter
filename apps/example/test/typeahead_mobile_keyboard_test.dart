import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid/demos/typeahead/mobile_keyboard_demo.dart';
import 'package:liquid/demos/typeahead/mobile_keyboard_fixture.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

const _screenSize = Size(390, 844);
const _keyboardHeight = 300.0;

Widget _app(Widget child, {EdgeInsets viewInsets = EdgeInsets.zero}) {
  return LdThemeProvider(
    theme: LdTheme(),
    child: MaterialApp(
      localizationsDelegates: liquidLocalizationsDelegates,
      supportedLocales: LiquidLocalizations.supportedLocales,
      builder: (context, navigator) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(viewInsets: viewInsets),
          child: navigator!,
        );
      },
      home: Scaffold(
        resizeToAvoidBottomInset: false,
        body: child,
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
  setUp(() {
    ldDisableAnimations = true;
  });

  tearDown(() {
    ldDisableAnimations = false;
  });

  group('MobileKeyboardFixture', () {
    test('configures a hint header, mention Trigger, and rich friend Suggestions', () {
      final fixture = MobileKeyboardFixture();
      expect(MobileKeyboardFixture.hintHeader, 'Tagging friends...');
      expect(fixture.friends, hasLength(8));

      final trigger = fixture.triggers.single;
      expect(trigger.characters, ['@']);
      expect(trigger.constraint, LdTypeaheadTriggerConstraint.wordStart);
      expect(trigger.suggestionGroups.map((group) => group.title), ['Friends']);
      expect(trigger.suggestionGroups.first.hint, isNotNull);

      final first = trigger.suggestionGroups.first.suggestions.first;
      expect(first.title, 'Sam Lee');
      expect(first.subtitle, '@sam · Product lead');
      expect(first.leading, isA<LdAvatar>());
      expect(first.trailing, isA<LdBadge>());
      expect(trigger.formatSuggestion(first, '@'), '@sam');

      expect(
        fixture.mentionedFriends('Ping @sam and @ada').map((friend) => friend.name),
        ['Sam Lee', 'Ada Chen'],
      );
    });
  });

  group('MobileKeyboardDemo', () {
    testWidgets(
      'typing @ shows the keyboard-anchored suggestion card with hint header, scrolls, and accepts via keyboard',
      (tester) async {
        _setViewSize(tester, _screenSize);
        await tester.pumpWidget(
          _app(
            const MobileKeyboardDemo(),
            viewInsets: const EdgeInsets.only(bottom: _keyboardHeight),
          ),
        );
        await tester.pumpAndSettle();

        final typeaheadField = find.descendant(
          of: find.byKey(const ValueKey('mobileKeyboardTypeahead')),
          matching: find.byType(TextField),
        );
        expect(typeaheadField, findsOneWidget);

        await tester.enterText(typeaheadField, 'Hi @');
        await tester.pumpAndSettle();

        expect(find.byType(LdTypeaheadMenu), findsOneWidget);
        expect(
          find.byKey(const ValueKey('typeaheadKeyboardHintHeader')),
          findsOneWidget,
        );
        expect(find.text('Tagging friends...'), findsOneWidget);
        expect(find.text('Friends'), findsOneWidget);
        expect(find.text('People you can tag'), findsOneWidget);
        expect(find.text('Sam Lee'), findsOneWidget);
        expect(find.text('@sam · Product lead'), findsOneWidget);
        expect(find.text('SL'), findsOneWidget);
        expect(find.text('Owner'), findsOneWidget);

        final menuRect = tester.getRect(find.byType(LdTypeaheadMenu));
        expect(menuRect.left, 16);
        expect(menuRect.right, _screenSize.width - 16);
        expect(menuRect.bottom, _screenSize.height - _keyboardHeight - 16);
        expect(
          menuRect.height,
          lessThanOrEqualTo(LdTypeaheadMenu.keyboardMaxHeight),
        );

        final field = tester.widget<TextField>(typeaheadField);
        expect(field.focusNode!.hasFocus, isTrue);

        for (var i = 0; i < 6; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pumpAndSettle();
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();

        final cardRect = tester.getRect(find.byType(LdSuggestionMenu));
        final selectedRect = tester.getRect(find.text('Lena Fischer'));
        expect(selectedRect.top, greaterThanOrEqualTo(cardRect.top));
        expect(selectedRect.bottom, lessThanOrEqualTo(cardRect.bottom));

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();

        expect(field.controller!.text, 'Hi @lena ');
        expect(find.byType(LdTypeaheadMenu), findsNothing);
        expect(field.focusNode!.hasFocus, isTrue);
        expect(find.text('Hi (free text)'), findsOneWidget);
        expect(find.text('@lena (trigger mention)'), findsOneWidget);
        expect(find.byKey(const ValueKey('mobileKeyboardFriend-lena')), findsOneWidget);
      },
    );
  });
}
