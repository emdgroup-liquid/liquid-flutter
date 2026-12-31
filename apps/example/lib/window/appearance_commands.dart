import 'dart:async';

import 'package:google_fonts/google_fonts.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'package:liquid/window/platform_selector.dart';
import 'package:liquid/window/radius_selector.dart';
import 'package:liquid/window/theme_selector.dart';

const appearanceFonts = [
  'Lato',
  'Roboto',
  'Inter',
  'Open Sans',
  'Montserrat',
  'Source Sans 3',
  'IBM Plex Sans',
  'JetBrains Mono',
  'Roboto Mono',
];

Future<LdCommandDisposition> _setFont(LdTheme theme, String family, {bool headline = false}) async {
  final font = GoogleFonts.getFont(family);
  await GoogleFonts.pendingFonts();
  if (headline) {
    theme.headlineFontFamily = font.fontFamily!;
  } else {
    theme.fontFamily = font.fontFamily!;
  }
  theme.fontFamilyPackage = null;
  return LdCommandDisposition.dismiss;
}

LdCommand _appearanceCommand({
  required String id,
  required String title,
  required IconData icon,
  bool selected = false,
  required FutureOr<LdCommandDisposition> Function(LdCommandInvocation invocation) invoke,
}) {
  return LdCommand(
    id: id,
    title: Text(title),
    leading: Icon(icon),
    trailing: selected ? const Icon(LucideIcons.check) : null,
    invoke: invoke,
  );
}

LdCommand _appearanceTier({
  required String id,
  required String title,
  required IconData icon,
  required List<LdCommandItem> children,
  List<String> keywords = const [],
}) {
  return LdCommand(id: id, title: Text(title), leading: Icon(icon), keywords: keywords, children: children);
}

/// Commands for the example app's theme and platform controls.
LdCommandScope buildAppearanceCommandScope({required LdTheme theme, required VoidCallback onToggleMockSystemUi}) {
  return LdCommandScope(
    id: 'appearance',
    title: 'Appearance',
    searchHint: 'appearance',
    leading: const Icon(LucideIcons.paintBucket),
    groups: [
      LdCommandGroup(
        id: 'appearance-theme',
        title: 'Theme',
        icon: LucideIcons.palette,
        items: [
          _appearanceTier(
            id: 'appearance/theme',
            title: 'Switch theme',
            icon: LucideIcons.palette,
            keywords: const ['palette', 'colors', 'dark', 'light'],
            children: [
              for (final entry in themeOptions.entries)
                _appearanceCommand(
                  id: 'appearance/theme/${entry.key}',
                  title: entry.key,
                  icon: LucideIcons.palette,
                  selected: theme.palette == entry.value,
                  invoke: (_) {
                    theme.setPalette(entry.value);
                    return LdCommandDisposition.dismiss;
                  },
                ),
            ],
          ),
          _appearanceTier(
            id: 'appearance/platform',
            title: 'Switch platform',
            icon: LucideIcons.monitor,
            keywords: const ['ios', 'android', 'macos', 'windows', 'linux', 'web'],
            children: [
              for (final entry in platformOptions.entries)
                _appearanceCommand(
                  id: 'appearance/platform/${entry.key}',
                  title: entry.key,
                  icon: LucideIcons.monitor,
                  selected: theme.platform == entry.value,
                  invoke: (_) {
                    theme.platform = entry.value;
                    return LdCommandDisposition.dismiss;
                  },
                ),
            ],
          ),
          _appearanceTier(
            id: 'appearance/size',
            title: 'Theme size',
            icon: LucideIcons.scaling,
            keywords: const ['small', 'medium', 'large', 'density'],
            children: [
              for (final size in LdThemeSize.values)
                _appearanceCommand(
                  id: 'appearance/size/${size.name}',
                  title: switch (size) {
                    LdThemeSize.s => 'Small',
                    LdThemeSize.m => 'Medium',
                    LdThemeSize.l => 'Large',
                  },
                  icon: LucideIcons.scaling,
                  selected: theme.themeSize == size,
                  invoke: (_) {
                    theme.setThemeSize(size);
                    return LdCommandDisposition.dismiss;
                  },
                ),
            ],
          ),
          _appearanceTier(
            id: 'appearance/radius',
            title: 'Corner radius',
            icon: LucideIcons.radius,
            keywords: const ['sharp', 'standard', 'rounded', 'corners'],
            children: [
              for (final mode in RadiusMode.values)
                _appearanceCommand(
                  id: 'appearance/radius/${mode.name}',
                  title: switch (mode) {
                    RadiusMode.sharp => 'Sharp',
                    RadiusMode.standard => 'Standard',
                    RadiusMode.rounded => 'Rounded',
                  },
                  icon: LucideIcons.radius,
                  selected: radiusModeFor(theme.sizingConfig) == mode,
                  invoke: (_) {
                    applyRadiusMode(theme, mode);
                    return LdCommandDisposition.dismiss;
                  },
                ),
            ],
          ),
          _appearanceTier(
            id: 'appearance/font',
            title: 'Font family',
            icon: LucideIcons.type,
            keywords: const ['typography', 'google fonts'],
            children: [
              for (final family in appearanceFonts)
                _appearanceCommand(
                  id: 'appearance/font/$family',
                  title: family,
                  icon: LucideIcons.type,
                  selected: theme.fontFamily == family,
                  invoke: (_) => _setFont(theme, family),
                ),
            ],
          ),
          _appearanceTier(
            id: 'appearance/headline-font',
            title: 'Headline font family',
            icon: LucideIcons.heading,
            keywords: const ['typography', 'google fonts', 'headline'],
            children: [
              for (final family in appearanceFonts)
                _appearanceCommand(
                  id: 'appearance/headline-font/$family',
                  title: family,
                  icon: LucideIcons.heading,
                  selected: theme.headlineFontFamily == family,
                  invoke: (_) => _setFont(theme, family, headline: true),
                ),
            ],
          ),
          _appearanceCommand(
            id: 'appearance/mock-system-ui',
            title: 'Toggle mock system UI',
            icon: LucideIcons.smartphone,
            invoke: (_) {
              onToggleMockSystemUi();
              return LdCommandDisposition.dismiss;
            },
          ),
        ],
      ),
    ],
  );
}
