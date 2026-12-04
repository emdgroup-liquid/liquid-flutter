import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid/experiments/command_palette_prototype/palette_data.dart';
import 'package:liquid/experiments/command_palette_prototype/palette_kit.dart';
import 'package:liquid/experiments/command_palette_prototype/variants/command_palette_variant_a.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

const _layers = [paletteWorkspaceLayer, paletteFilesLayer, paletteFileLayer, paletteCommentLayer];

Widget _harness() {
  return LdThemeProvider(
    brightnessMode: LdThemeBrightnessMode.light,
    child: LdThemedAppBuilder(
      appBuilder: (context, theme) => MaterialApp(
        theme: theme,
        locale: LiquidLocalizations.supportedLocales.first,
        supportedLocales: LiquidLocalizations.supportedLocales,
        localizationsDelegates: liquidLocalizationsDelegates,
        home: CommandPaletteVariantA(layers: _layers, onClose: (_) {}),
      ),
    ),
  );
}

void main() {
  testWidgets("layer chips show the active stack and backspace climbs out", (tester) async {
    tester.view.physicalSize = const Size(900, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_harness());
    await tester.pump(const Duration(milliseconds: 200));

    // Deepest layer is active; root (Workspace) is not a chip.
    expect(find.text("All files"), findsOneWidget);
    expect(find.text("Design system notes"), findsOneWidget);
    expect(find.text("Comment by Ana"), findsOneWidget);
    expect(find.text("Reply to comment"), findsOneWidget);

    // The chip row is bounded to 30% of the panel and starts at the trailing
    // edge, so the current layer stays visible.
    final chips = tester.getSize(find.byType(PaletteLayerChips));
    expect(chips.width, lessThanOrEqualTo(900 * 0.3 + 1));
    final scrollView = tester.widget<SingleChildScrollView>(
      find.descendant(of: find.byType(PaletteLayerChips), matching: find.byType(SingleChildScrollView)),
    );
    expect(scrollView.reverse, isTrue);

    // Backspace on an empty search leaves the comment layer.
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();

    expect(find.text("Comment by Ana"), findsNothing);
    expect(find.text("Design system notes"), findsOneWidget);
    expect(find.text("Add comment"), findsOneWidget);
    expect(find.text("Reply to comment"), findsNothing);
  });

  testWidgets("backspace with text deletes text before leaving the layer", (tester) async {
    tester.view.physicalSize = const Size(900, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_harness());
    await tester.pump(const Duration(milliseconds: 200));

    await tester.enterText(find.byType(TextField), "x");
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();

    expect(find.text("Comment by Ana"), findsOneWidget);
    expect(find.text("Reply to comment"), findsOneWidget);
  });
}
