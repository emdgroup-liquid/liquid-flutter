import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

LdTheme _sharpTheme({double screenRadius = 26}) {
  final theme = LdTheme();
  theme.platform = LdPlatform.macos;
  theme.screenRadius = screenRadius;
  theme.sizingConfig = LdSizingConfig(
    radiusXS: 0,
    radiusS: 0,
    radiusM: 0,
    radiusL: 0,
  );
  return theme;
}

Widget _wrap(Widget child, {required LdTheme theme}) {
  return LdThemeProvider(
    theme: theme,
    platform: LdPlatform.macos,
    brightnessMode: LdThemeBrightnessMode.dark,
    child: LdThemedAppBuilder(
      appBuilder: (context, data) => MaterialApp(
        theme: data,
        debugShowCheckedModeBanner: false,
        localizationsDelegates: liquidLocalizationsDelegates,
        supportedLocales: LiquidLocalizations.supportedLocales,
        locale: LiquidLocalizations.supportedLocales.first,
        home: Directionality(
          textDirection: TextDirection.ltr,
          child: child,
        ),
      ),
    ),
  );
}

Iterable<BorderRadiusGeometry?> _radiiUnder(WidgetTester tester, Finder scope) {
  final containers = find.descendant(of: scope, matching: find.byType(Container));
  return tester.widgetList<Container>(containers).map((c) {
    final decoration = c.decoration;
    if (decoration is BoxDecoration) {
      return decoration.borderRadius;
    }
    return null;
  });
}

void main() {
  test('LdAdaptiveRadius root is zero when the theme radius is zero', () {
    final theme = _sharpTheme(screenRadius: 26);
    final adaptive = LdAdaptiveRadius.fromTheme(theme, _FakeContext());

    expect(adaptive.ownRadius, BorderRadius.zero);
    expect(adaptive.floor, 0);
    expect(adaptive.childRadius, BorderRadius.zero);
  });

  test('LdAdaptiveRadius root keeps the larger of screen and theme radius', () {
    final theme = LdTheme()
      ..screenRadius = 26
      ..sizingConfig = LdSizingConfig(
        radiusXS: 2,
        radiusS: 4,
        radiusM: 8,
        radiusL: 16,
      );

    final adaptive = LdAdaptiveRadius.fromTheme(theme, _FakeContext());

    expect(adaptive.ownRadius.topLeft.x, 26);
    expect(adaptive.floor, LdAdaptiveRadius.minRadius);
    expect(adaptive.shrinkBy(const EdgeInsets.all(30)).topLeft.x, LdAdaptiveRadius.minRadius);
  });

  testWidgets('LdThemeProvider window decoration is square for a zero radius theme',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrap(const SizedBox(), theme: _sharpTheme()));
    await tester.pump();

    final container = tester
        .widgetList<Container>(find.ancestor(
          of: find.byType(MaterialApp),
          matching: find.byType(Container),
        ))
        .first;

    final decoration = container.decoration as BoxDecoration?;
    expect(decoration?.borderRadius, BorderRadius.zero);
  });

  testWidgets('LdThemeProvider updates the window decoration when radius changes',
      (WidgetTester tester) async {
    final theme = _sharpTheme();
    await tester.pumpWidget(_wrap(const SizedBox(), theme: theme));
    await tester.pump();

    theme.sizingConfig = LdSizingConfig(
      radiusXS: 2,
      radiusS: 4,
      radiusM: 8,
      radiusL: 16,
    );
    await tester.pump();

    final container = tester
        .widgetList<Container>(find.ancestor(
          of: find.byType(MaterialApp),
          matching: find.byType(Container),
        ))
        .first;
    final decoration = container.decoration as BoxDecoration?;
    final radius = decoration?.borderRadius as BorderRadius?;

    expect(radius?.topLeft.x, 16);
  });

  testWidgets('LdToggle track and thumb are square when the theme radius is zero',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrap(
      Center(
        child: LdToggle(
          checked: true,
          onChanged: (_) {},
        ),
      ),
      theme: _sharpTheme(),
    ));
    await tester.pump();

    final radii = _radiiUnder(tester, find.byType(LdToggle)).whereType<BorderRadius>();

    expect(radii, isNotEmpty);
    for (final radius in radii) {
      expect(radius, BorderRadius.zero);
    }
  });

  testWidgets('LdToggle stays pill shaped for the default theme', (WidgetTester tester) async {
    final theme = LdTheme();

    await tester.pumpWidget(_wrap(
      Center(
        child: LdToggle(
          checked: true,
          onChanged: (_) {},
        ),
      ),
      theme: theme,
    ));
    await tester.pump();

    final radii = _radiiUnder(tester, find.byType(LdToggle)).whereType<BorderRadius>();

    expect(radii, isNotEmpty);
    expect(radii.any((r) => r.topLeft.x > 0), isTrue);
  });

  testWidgets('LdButton with an icon child is square when the theme radius is zero',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrap(
      Center(
        child: LdButton(
          onPressed: () async {},
          child: const Icon(LucideIcons.x),
        ),
      ),
      theme: _sharpTheme(),
    ));
    await tester.pump();

    final shape = tester.widget<Container>(find.byKey(const Key('ldButton_shape')));
    final decoration = shape.decoration as BoxDecoration;

    expect(decoration.shape, BoxShape.rectangle);
    expect(decoration.borderRadius, BorderRadius.zero);
  });

  testWidgets('LdOrb clip is square when the theme radius is zero', (WidgetTester tester) async {
    await tester.pumpWidget(_wrap(
      const Center(child: LdOrb(0.5)),
      theme: _sharpTheme(),
    ));
    await tester.pump();

    final clip = tester.widget<ClipRRect>(find.byType(ClipRRect).first);

    expect(clip.borderRadius, BorderRadius.zero);
  });

  testWidgets('LdTabNavigation items are square when the theme radius is zero',
      (WidgetTester tester) async {
    final tabs = [
      const LdNavigationTab(
        label: 'One',
        icon: Icon(LucideIcons.circle),
        route: '/one',
      ),
      const LdNavigationTab(
        label: 'Two',
        icon: Icon(LucideIcons.square),
        route: '/two',
      ),
    ];

    await tester.pumpWidget(_wrap(
      LdScaffold(
        body: LdTabNavigation(
          tabs: tabs,
          activeRoute: '/one',
          onTabPressed: (_) {},
          child: const SizedBox(),
        ),
      ),
      theme: _sharpTheme(),
    ));
    await tester.pump();

    final radii = _radiiUnder(tester, find.byType(LdTabNavigation))
        .whereType<BorderRadius>()
        .toList();

    expect(radii, isNotEmpty);
    for (final radius in radii) {
      expect(radius, BorderRadius.zero);
    }
  });
}

/// [LdAdaptiveRadius.fromTheme] only forwards the context; the factory itself
/// does not read from it, so a trivial context is enough for the unit tests.
class _FakeContext extends Fake implements BuildContext {}
