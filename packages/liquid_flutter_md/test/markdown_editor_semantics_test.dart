import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_md/liquid_flutter_md.dart';

Widget _buildEditor({required LdMarkdownEditingController controller}) {
  final theme = LdTheme()..platform = LdPlatform.ios;
  return LdThemeProvider(
    theme: theme,
    child: MaterialApp(
      localizationsDelegates: const [
        DefaultMaterialLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
        LiquidLocalizations.delegate,
      ],
      home: Scaffold(
        body: LdMarkdownEditor(
          controller: controller,
          onLinkTap: (url, title) {},
          onHashtagTap: (tag) {},
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'losing focus with semantics enabled does not assert on link spans',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final controller = LdMarkdownEditingController(
        text: '# Hello\n\n[link](https://flutter.dev) and #tag\n',
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(_buildEditor(controller: controller));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );
}
