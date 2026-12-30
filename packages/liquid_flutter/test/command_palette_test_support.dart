import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_test_utils/ld_frame.dart';
import 'package:material_ui/material_ui.dart';

/// Shared fixtures for the command palette test suites.
LdCommand cpCommand(
  String id, {
  String? title,
  String? subtitle,
  List<String> keywords = const [],
  List<LdCommandItem> children = const [],
  bool disabled = false,
  LdColor? color,
  Set<ShortcutActivator> shortcuts = const {},
  FutureOr<LdCommandDisposition> Function(LdCommandInvocation invocation)? invoke,
}) {
  return LdCommand(
    id: id,
    title: Text(title ?? id),
    subtitle: subtitle == null ? null : Text(subtitle),
    keywords: keywords,
    children: children,
    disabled: disabled,
    color: color,
    shortcuts: shortcuts,
    invoke: invoke,
  );
}

LdCommandGroup cpGroup(
  String id,
  List<LdCommandItem> items, {
  String? title,
}) {
  return LdCommandGroup(id: id, title: title ?? id, items: items);
}

LdCommandGroup cpTitledGroup(
  String id,
  String title,
  List<LdCommandItem> items,
) {
  return cpGroup(id, items, title: title);
}

LdCommandScope cpScope(
  String id, {
  String? title,
  String? searchHint,
  LdScopeMode mode = LdScopeMode.inherit,
  List<LdCommandGroup> groups = const [],
}) {
  return LdCommandScope(
    id: id,
    title: title ?? id,
    searchHint: searchHint,
    mode: mode,
    groups: groups,
  );
}

LdCommandScope cpScopeWith(
  String id,
  List<LdCommandItem> items, {
  String? title,
}) {
  return LdCommandScope(
    id: id,
    title: title ?? id,
    groups: [
      LdCommandGroup(id: '$id-group', title: title ?? id, items: items),
    ],
  );
}

LdCommandPaletteController cpControllerWithScopes(
  List<LdCommandScope> scopes,
) {
  final controller = LdCommandPaletteController();
  for (var i = 0; i < scopes.length; i++) {
    controller.registerScope(scopes[i], depth: i + 1);
  }
  return controller;
}

LdCommandPaletteController cpControllerWithGroups(
  List<LdCommandGroup> groups, {
  String scopeId = 'root',
}) {
  final controller = LdCommandPaletteController();
  controller.registerScope(
    LdCommandScope(id: scopeId, title: scopeId, groups: groups),
    depth: 1,
  );
  return controller;
}

LdCommandPaletteController cpControllerWithItems(
  List<LdCommandItem> items, {
  String scopeId = 'root',
}) {
  return cpControllerWithScopes([
    cpScopeWith(scopeId, items),
  ]);
}

Widget cpHarness(
  LdCommandPaletteController controller, {
  ShortcutActivator? shortcut = const SingleActivator(
    LogicalKeyboardKey.keyK,
    control: true,
  ),
  Set<ShortcutActivator>? shortcuts,
  LdCommandPalettePresentation presentation = LdCommandPalettePresentation.spotlight,
  LdScopeMode? mode,
  ValueChanged<LdCommandSelection?>? onResult,
  Widget child = const SizedBox.shrink(),
}) {
  return ldFrame(
    size: LdThemeSize.m,
    child: LdCommandPalette(
      controller: controller,
      shortcut: shortcut,
      shortcuts: shortcuts,
      presentation: presentation,
      mode: mode,
      onResult: onResult,
      child: LdScaffold(body: Center(child: child)),
    ),
  );
}

Future<void> cpOpenPalette(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyDownEvent(LogicalKeyboardKey.keyK);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.keyK);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
}

Future<void> cpPumpAfterKey(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 20));
}

Future<void> cpCloseWithEscape(
  WidgetTester tester,
  LdCommandPaletteController controller,
) async {
  for (var i = 0; i < 3 && controller.isOpen; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Finder cpRow(String id) => find.byKey(ValueKey<String>('LdCommandPalette.row.$id'));

List<String> cpVisibleIds(LdCommandPaletteController controller) =>
    [for (final item in controller.visibleItems) item.id];
