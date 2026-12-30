import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

Widget _wrap(Widget child, {LdTheme? theme}) {
  return LdThemeProvider(
    theme: theme ?? LdTheme(),
    child: MaterialApp(
      localizationsDelegates: liquidLocalizationsDelegates,
      home: Scaffold(
        body: Center(child: child),
      ),
    ),
  );
}

List<TextSpan> _flattenTextSpans(InlineSpan span, [List<TextSpan>? out]) {
  final result = out ?? <TextSpan>[];
  if (span is TextSpan) {
    result.add(span);
    for (final child in span.children ?? const <InlineSpan>[]) {
      _flattenTextSpans(child, result);
    }
  }
  return result;
}

void main() {
  group('LdQueryEditingController', () {
    test('extends TextEditingController and exposes parsed query', () {
      final controller = LdQueryEditingController(
        text: 'state:open foo:bar',
        qualifiers: [const LdTypeaheadQualifier(id: 'state')],
      );

      expect(controller, isA<TextEditingController>());
      expect(controller.text, 'state:open foo:bar');
      final query = controller.query;
      expect(query.tokens, hasLength(2));
      expect(query.tokens[0].kind, LdQueryTokenKind.qualifier);
      expect(query.tokens[1].kind, LdQueryTokenKind.freeText);
    });

    testWidgets('builds styled text spans using existing theme roles', (tester) async {
      final theme = LdTheme();
      final controller = LdQueryEditingController(
        text: 'is:issue foo:bar -state:open',
        qualifiers: [
          const LdTypeaheadQualifier(id: 'is'),
          const LdTypeaheadQualifier(id: 'state'),
        ],
      );

      await tester.pumpWidget(_wrap(SizedBox(), theme: theme));
      final context = tester.element(find.byType(Scaffold));
      final baseStyle = TextStyle(color: theme.text);

      final span = controller.buildTextSpan(
        context: context,
        style: baseStyle,
        withComposing: false,
      );

      expect(span.toPlainText(), controller.text);

      final textSpans = _flattenTextSpans(span);
      final qualifierSpan = textSpans.firstWhere((s) => s.text == 'is:issue');
      expect(qualifierSpan.style?.color, theme.primaryColor);
      expect(qualifierSpan.style?.fontWeight, FontWeight.w600);

      final freeTextSpan = textSpans.firstWhere((s) => s.text == 'foo:bar');
      expect(freeTextSpan.style?.color, baseStyle.color);
      expect(freeTextSpan.style?.fontWeight, isNot(FontWeight.w600));

      final negationSpan = textSpans.firstWhere((s) => s.text == '-');
      expect(negationSpan.style?.color, theme.errorColor);

      final negatedQualifierBody = textSpans.firstWhere((s) => s.text == 'state:open');
      expect(negatedQualifierBody.style?.color, theme.primaryColor);
    });

    testWidgets('does not render chips unless chipBuilder is provided', (tester) async {
      final controller = LdQueryEditingController(
        text: 'state:open',
        qualifiers: [const LdTypeaheadQualifier(id: 'state')],
      );

      await tester.pumpWidget(_wrap(SizedBox()));
      final context = tester.element(find.byType(Scaffold));
      final span = controller.buildTextSpan(
        context: context,
        style: const TextStyle(),
        withComposing: false,
      );

      final widgetSpans = <WidgetSpan>[];
      void collect(InlineSpan s) {
        if (s is WidgetSpan) widgetSpans.add(s);
        if (s is TextSpan) {
          for (final child in s.children ?? const <InlineSpan>[]) {
            collect(child);
          }
        }
      }

      collect(span);
      expect(widgetSpans, isEmpty);
    });

    testWidgets('opt-in chipBuilder renders inline chips while keeping flat text', (tester) async {
      final controller = LdQueryEditingController(
        text: 'state:open foo:bar',
        qualifiers: [const LdTypeaheadQualifier(id: 'state')],
      );
      controller.chipBuilder = (context, token) {
        if (token.kind != LdQueryTokenKind.qualifier) return null;
        return WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Container(
            key: Key('chip-${token.raw}'),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text('${token.qualifierId}=${token.rawValue}'),
          ),
        );
      };

      await tester.pumpWidget(
        _wrap(
          LdInput(
            hint: 'Filter',
            controller: controller,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.text, 'state:open foo:bar');
      expect(find.byKey(const Key('chip-state:open')), findsOneWidget);
      expect(find.text('state=open'), findsOneWidget);

      final context = tester.element(find.byType(Scaffold));
      final span = controller.buildTextSpan(
        context: context,
        style: const TextStyle(),
        withComposing: false,
      );
      expect(span.toPlainText().length, controller.text.length);
    });

    testWidgets('plain LdInput shows token highlighting and keeps canonical text', (tester) async {
      final theme = LdTheme();
      final controller = LdQueryEditingController(
        text: 'label:"good first issue" foo:bar',
        qualifiers: [const LdTypeaheadQualifier(id: 'label')],
      );

      await tester.pumpWidget(
        _wrap(
          LdInput(
            hint: 'Search',
            controller: controller,
          ),
          theme: theme,
        ),
      );
      await tester.pumpAndSettle();

      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.controller, same(controller));
      expect(controller.text, 'label:"good first issue" foo:bar');

      await tester.enterText(
        find.byType(TextField),
        'label:"good first issue" foo:bar -state:open',
      );
      await tester.pump();
      expect(controller.text, 'label:"good first issue" foo:bar -state:open');

      final context = tester.element(find.byType(Scaffold));
      final span = controller.buildTextSpan(
        context: context,
        style: TextStyle(color: theme.text),
        withComposing: false,
      );
      expect(span.toPlainText(), controller.text);

      final spans = _flattenTextSpans(span);
      final labelSpan = spans.firstWhere(
        (s) => s.text == 'label:"good first issue"',
      );
      expect(labelSpan.style?.color, theme.primaryColor);

      final unknownSpan = spans.firstWhere((s) => s.text == 'foo:bar');
      expect(unknownSpan.style?.color, theme.text);
    });

    testWidgets('renders trigger mention tokens with the existing theme role and updates triggers', (tester) async {
      final theme = LdTheme();
      final controller = LdQueryEditingController(text: 'hi @sam');
      var notifications = 0;
      controller.addListener(() => notifications++);

      await tester.pumpWidget(_wrap(SizedBox(), theme: theme));
      final context = tester.element(find.byType(Scaffold));

      expect(controller.query.tokens[1].kind, LdQueryTokenKind.freeText);
      controller.triggers = const [LdTypeaheadTrigger(characters: ['@'])];
      expect(notifications, 1);
      expect(controller.query.tokens[1].kind, LdQueryTokenKind.triggerMention);

      controller.triggers = const [LdTypeaheadTrigger(characters: ['@'])];
      expect(notifications, 1);

      final span = controller.buildTextSpan(
        context: context,
        style: const TextStyle(),
        withComposing: false,
      );
      expect(span.toPlainText(), controller.text);
      final textSpans = _flattenTextSpans(span);
      final mentionSpan = textSpans.firstWhere((s) => s.text == '@sam');
      expect(mentionSpan.style?.color, theme.secondaryColor);
      expect(mentionSpan.style?.fontWeight, FontWeight.w500);
    });

    test('qualifiers update query parsing and notify listeners', () {
      final controller = LdQueryEditingController(text: 'state:open');
      var notifications = 0;
      controller.addListener(() => notifications++);

      expect(controller.query.tokens.single.kind, LdQueryTokenKind.freeText);

      controller.qualifiers = [const LdTypeaheadQualifier(id: 'state')];
      expect(notifications, 1);
      expect(controller.query.tokens.single.kind, LdQueryTokenKind.qualifier);
      expect(controller.query.tokens.single.qualifierId, 'state');

      controller.qualifiers = [const LdTypeaheadQualifier(id: 'state')];
      expect(notifications, 1);
    });
  });
}
