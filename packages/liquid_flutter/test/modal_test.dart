// Test LdBreadcrumb

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_test_utils/ld_frame.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

Widget _autoModalHarness({
  LdSize? dialogSize,
  Size? fixedDialogSize,
  double? sheetBreakpoint,
}) {
  return ldFrame(
    size: LdThemeSize.m,
    brightnessMode: LdThemeBrightnessMode.dark,
    child: Builder(
      builder: (context) {
        return LdScaffold(
          body: Center(
            child: LdButton(
              onPressed: () {
                Navigator.of(context).push(
                  LdModalRoute<void>(
                    context: context,
                    dialogSize: dialogSize,
                    fixedDialogSize: fixedDialogSize,
                    sheetBreakpoint: sheetBreakpoint,
                    pageBuilder: (context) => Builder(
                      builder: (context) => LdScaffold(
                        body: LdText(context.isInSheet ? 'sheet' : 'dialog'),
                      ),
                    ),
                  ),
                );
              },
              child: const Text('Open auto modal'),
            ),
          ),
        );
      },
    ),
  );
}

Future<void> _expectAutoModalMode(
  WidgetTester tester, {
  required Size screenSize,
  required String expected,
  LdSize? dialogSize,
  Size? fixedDialogSize,
  double? sheetBreakpoint,
}) async {
  tester.view.physicalSize = screenSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    _autoModalHarness(
      dialogSize: dialogSize,
      fixedDialogSize: fixedDialogSize,
      sheetBreakpoint: sheetBreakpoint,
    ),
  );
  await tester.pumpAndSettle();

  await tester.tap(find.text('Open auto modal'));
  await tester.pumpAndSettle();

  expect(find.text(expected), findsOneWidget);
}

void main() {
  testWidgets('LdModal', (WidgetTester test) async {
    ldDisableAnimations = true;
    await test.pumpWidget(
      ldFrame(
        size: LdThemeSize.m,
        brightnessMode: LdThemeBrightnessMode.light,
        child: SizedBox(
          height: 500,
          child: Builder(builder: (context) {
            return LdScaffold(
                body: Center(
              child: LdModalBuilder(
                builder: (context, open) {
                  return LdButton(onPressed: open, child: const Text("Open dialog"));
                },
                modal: LdModalRoute(
                  context: context,
                  pageBuilder: (context) => LdScaffold(
                    body: LdAppBarWidget(
                      title: Text("Dialog title"),
                      child: LdScaffoldBody(children: [
                        LdText(
                          "Dialog content",
                        )
                      ]),
                    ),
                  ),
                ),
              ),
            ));
          }),
        ),
      ),
    );

    await test.pumpAndSettle();

    await test.tap(find.text("Open dialog"));

    await test.pumpAndSettle();

    expect(find.text("Dialog title"), findsOneWidget);
    expect(find.text("Dialog content"), findsOneWidget);

    await test.tap(find.byIcon(LucideIcons.x));

    await test.pumpAndSettle();
  });

  testWidgets('auto modal uses a sheet when a default dialog does not fit a narrow screen', (tester) async {
    ldDisableAnimations = true;
    await _expectAutoModalMode(
      tester,
      screenSize: const Size(390, 844),
      expected: 'sheet',
    );
  });

  testWidgets('auto modal keeps a small dialog on a narrow screen', (tester) async {
    ldDisableAnimations = true;
    await _expectAutoModalMode(
      tester,
      screenSize: const Size(390, 844),
      dialogSize: LdSize.s,
      expected: 'dialog',
    );
  });

  testWidgets('auto modal keeps a small fixed-size dialog on a narrow screen', (tester) async {
    ldDisableAnimations = true;
    await _expectAutoModalMode(
      tester,
      screenSize: const Size(480, 800),
      fixedDialogSize: const Size(320, 240),
      expected: 'dialog',
    );
  });

  testWidgets('auto modal uses a sheet when a tall dialog does not fit', (tester) async {
    ldDisableAnimations = true;
    await _expectAutoModalMode(
      tester,
      screenSize: const Size(700, 420),
      dialogSize: LdSize.s,
      expected: 'sheet',
    );
  });

  testWidgets('auto modal stays a dialog at or above the sheet breakpoint', (tester) async {
    ldDisableAnimations = true;
    await _expectAutoModalMode(
      tester,
      screenSize: const Size(1000, 800),
      dialogSize: LdSize.m,
      expected: 'dialog',
    );
  });

  testWidgets('auto modal respects a custom sheet breakpoint', (tester) async {
    ldDisableAnimations = true;
    await _expectAutoModalMode(
      tester,
      screenSize: const Size(1000, 420),
      dialogSize: LdSize.s,
      sheetBreakpoint: 1200,
      expected: 'sheet',
    );
  });
}
