// Prototype harness for ticket #287 (LdTree row, indentation, states, drag/drop).
//
// Renders a set of annotated boards as PNGs into docs/prototypes/ld-tree/.
// Run from packages/liquid_flutter:
//   flutter test test/prototype/ld_tree_prototype_test.dart
//
// This is a throwaway exploration artifact, not production code. The rows use
// Liquid's real theme tokens, status color functions (neutralGhostColor /
// ghostColor), typography, icons, avatars and buttons, but state is injected
// explicitly so every state can be inspected side by side.

import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_test_utils/golden_utils.dart';
import 'package:liquid_flutter_test_utils/ld_frame.dart';
import 'package:liquid_flutter_test_utils/ld_frame_options.dart';
import 'package:liquid_flutter_test_utils/multi_golden_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

const _outDir = '../../docs/prototypes/ld-tree';
const int _maxIndentDepth = 6;

Future<void> _capture(
  WidgetTester tester, {
  required String fileName,
  required Size size,
  required Widget home,
  Brightness brightness = Brightness.light,
  LdThemeSize themeSize = LdThemeSize.s,
  LdPlatform platform = LdPlatform.macos,
  double pixelRatio = 2.0,
}) async {
  await resetTester(tester);
  debugDisableShadows = false;
  debugDefaultTargetPlatformOverride = switch (platform) {
    LdPlatform.ios => TargetPlatform.iOS,
    LdPlatform.android => TargetPlatform.android,
    _ => TargetPlatform.macOS,
  };
  tester.view.devicePixelRatio = 1.0;
  await tester.binding.setSurfaceSize(size);
  tester.view.physicalSize = size;

  final boundaryKey = GlobalKey();
  final frame = RepaintBoundary(
    key: boundaryKey,
    child: ldFrame(
      child: home,
      size: themeSize,
      brightnessMode: switch (brightness) {
        Brightness.light => LdThemeBrightnessMode.light,
        Brightness.dark => LdThemeBrightnessMode.dark,
      },
      ldFrameOptions: LdFrameOptions(
        width: size.width,
        height: size.height,
        platform: platform,
      ),
    ),
  );
  await tester.pumpWidget(frame);
  await tester.pumpAndSettle();

  final element = tester.element(find.byKey(boundaryKey));
  RenderObject renderObject = element.renderObject!;
  while (!renderObject.isRepaintBoundary) {
    renderObject = renderObject.parent!;
  }
  assert(!renderObject.debugNeedsPaint);
  final layer = renderObject.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    final image = await layer.toImage(renderObject.paintBounds, pixelRatio: pixelRatio);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$_outDir/$fileName');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(byteData!.buffer.asUint8List());
    image.dispose();
  });
  debugDefaultTargetPlatformOverride = null;
}

void main() {
  setUpAll(() async {
    ldDisableAnimations = true;
    ldIncludeFontPackage = false;
    await loadAppFonts();
  });

  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('render LdTree prototype boards', (tester) async {
    final savedDisableShadows = debugDisableShadows;
    await _capture(
      tester,
      fileName: '01-foundations-light.png',
      size: const Size(1560, 840),
      home: const _FoundationsBoard(),
    );
    await _capture(
      tester,
      fileName: '02-states-light.png',
      size: const Size(1460, 800),
      home: const _StatesBoard(),
    );
    await _capture(
      tester,
      fileName: '03-states-dark.png',
      size: const Size(1460, 800),
      home: const _StatesBoard(),
      brightness: Brightness.dark,
    );
    await _capture(
      tester,
      fileName: '04-use-cases-light.png',
      size: const Size(1600, 840),
      home: const _UseCasesBoard(),
    );
    await _capture(
      tester,
      fileName: '05-use-cases-dark.png',
      size: const Size(1600, 840),
      home: const _UseCasesBoard(),
      brightness: Brightness.dark,
    );
    await _capture(
      tester,
      fileName: '06-drag-drop-light.png',
      size: const Size(1480, 600),
      home: const _DragDropBoard(),
    );
    await _capture(
      tester,
      fileName: '07-touch-picker-light.png',
      size: const Size(470, 930),
      home: const _TouchPickerBoard(),
      themeSize: LdThemeSize.m,
      platform: LdPlatform.ios,
    );
    debugDisableShadows = savedDisableShadows;
  });
}

// ---------------------------------------------------------------------------
// Design-system building blocks for the boards
// ---------------------------------------------------------------------------

class _Page extends StatelessWidget {
  const _Page({required this.child, this.padding = const EdgeInsets.all(24)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Container(
      color: theme.background,
      padding: padding,
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: child,
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.subtitle, this.tag});

  final String title;
  final String subtitle;
  final String? tag;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              LdText.h(title, color: theme.text),
              const SizedBox(height: 4),
              LdText.ps(subtitle, color: theme.textMuted),
            ],
          ),
        ),
        if (tag != null) ...[
          const SizedBox(width: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: theme.surface,
              borderRadius: theme.radius(LdSize.s),
              border: Border.all(color: theme.border, width: theme.borderWidth),
            ),
            child: LdText.ls(tag!, color: theme.textMuted),
          ),
        ],
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    this.subtitle,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.fill,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final EdgeInsets padding;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Container(
      decoration: BoxDecoration(
        color: fill ?? theme.surface,
        borderRadius: theme.radius(LdSize.m),
        border: Border.all(color: theme.border, width: theme.borderWidth),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(padding.left, padding.top, padding.right, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                LdText.l(title, color: theme.text),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  LdText.ps(subtitle!, color: theme.textMuted),
                ],
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(padding.left, 0, padding.right, padding.bottom),
            child: child,
          ),
        ],
      ),
    );
  }
}

class _SpecCard extends StatelessWidget {
  const _SpecCard({required this.title, required this.lines});

  final String title;
  final List<(String, String)> lines;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return _Panel(
      title: title,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < lines.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 108,
                  child: LdText.ls(lines[i].$1, color: theme.text),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: LdText.ps(lines[i].$2, color: theme.textMuted),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Annotation extends StatelessWidget {
  const _Annotation({required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        LdText.l(title, color: theme.text, maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 2),
        LdText.ps(text, color: theme.textMuted, maxLines: 3, overflow: TextOverflow.ellipsis),
      ],
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton({required this.width, required this.height, this.radius = 4});

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: theme.neutralShade(3),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Prototype row
// ---------------------------------------------------------------------------

class _Density {
  const _Density({
    required this.rowHeight,
    required this.subtitleRowHeight,
    required this.indentStep,
    required this.edgeInset,
    required this.iconSize,
    required this.chevronSize,
    required this.gapAfterChevron,
    required this.gapLeadingLabel,
    required this.statusHeight,
  });

  final double rowHeight;
  final double subtitleRowHeight;
  final double indentStep;
  final double edgeInset;
  final double iconSize;
  final double chevronSize;
  final double gapAfterChevron;
  final double gapLeadingLabel;
  final double statusHeight;

  bool get comfortable => indentStep >= 24;

  static _Density of(LdTheme theme) {
    final comfortable = theme.themeSize != LdThemeSize.s;
    if (comfortable) {
      return const _Density(
        rowHeight: 44,
        subtitleRowHeight: 56,
        indentStep: 24,
        edgeInset: 12,
        iconSize: 20,
        chevronSize: 18,
        gapAfterChevron: 4,
        gapLeadingLabel: 10,
        statusHeight: 36,
      );
    }
    return const _Density(
      rowHeight: 32,
      subtitleRowHeight: 44,
      indentStep: 20,
      edgeInset: 8,
      iconSize: 16,
      chevronSize: 16,
      gapAfterChevron: 2,
      gapLeadingLabel: 8,
      statusHeight: 26,
    );
  }
}

enum _Branch { leaf, collapsed, expanded, loading, error }

enum _DropPos { before, inside, after }

enum _TrailingKind { icon, handle, check, badge, meta }

class _Trailing {
  const _Trailing.icon(this.icon)
      : kind = _TrailingKind.icon,
        text = null;
  const _Trailing.handle()
      : kind = _TrailingKind.handle,
        icon = null,
        text = null;
  const _Trailing.check()
      : kind = _TrailingKind.check,
        icon = null,
        text = null;
  const _Trailing.badge(this.text)
      : kind = _TrailingKind.badge,
        icon = null;
  const _Trailing.meta(this.text)
      : kind = _TrailingKind.meta,
        icon = null;

  final _TrailingKind kind;
  final IconData? icon;
  final String? text;
}

class _RowSpec {
  const _RowSpec({
    required this.label,
    required this.depth,
    this.subtitle,
    this.branch = _Branch.leaf,
    this.icon,
    this.leading,
    this.trailing = const [],
    this.selected = false,
    this.focused = false,
    this.hovered = false,
    this.pressed = false,
    this.disabled = false,
    this.dragging = false,
    this.showHandle = false,
    this.drop,
    this.autoExpandProgress,
  });

  final String label;
  final String? subtitle;
  final int depth;
  final _Branch branch;
  final IconData? icon;
  final Widget? leading;
  final List<_Trailing> trailing;
  final bool selected;
  final bool focused;
  final bool hovered;
  final bool pressed;
  final bool disabled;
  final bool dragging;
  final bool showHandle;
  final _DropPos? drop;
  final double? autoExpandProgress;
}

class _RowColors {
  const _RowColors({
    required this.label,
    required this.icon,
    required this.chevron,
    required this.muted,
    required this.selected,
  });

  final Color label;
  final Color icon;
  final Color chevron;
  final Color muted;
  final bool selected;
}

class _ProtoRow extends StatelessWidget {
  const _ProtoRow({required this.spec});

  final _RowSpec spec;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final density = _Density.of(theme);
    final visualDepth = min(spec.depth, _maxIndentDepth);
    final guideCount = min(spec.depth, _maxIndentDepth);
    final height = spec.subtitle != null ? density.subtitleRowHeight : density.rowHeight;

    final colors = _resolveColors(theme, density);
    final decoration = _resolveDecoration(theme, colors);

    final row = SizedBox(
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (decoration != null)
            Positioned.fill(
              child: DecoratedBox(decoration: decoration),
            ),
          for (var k = 0; k < guideCount; k++)
            Positioned(
              left: density.edgeInset + k * density.indentStep + density.indentStep / 2 - 0.5,
              top: 0,
              bottom: 0,
              width: 1,
              child: ColoredBox(color: theme.border),
            ),
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.only(
                left: density.edgeInset + visualDepth * density.indentStep,
                right: density.edgeInset,
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: density.indentStep,
                    child: Center(child: _Chevron(spec: spec, colors: colors, density: density)),
                  ),
                  if (spec.depth > _maxIndentDepth) ...[
                    _DepthOverflowChip(count: spec.depth - _maxIndentDepth),
                    SizedBox(width: density.gapAfterChevron),
                  ] else
                    SizedBox(width: density.gapAfterChevron),
                  if (spec.leading != null) ...[
                    spec.leading!,
                    SizedBox(width: density.gapLeadingLabel),
                  ] else if (spec.icon != null) ...[
                    Icon(spec.icon, size: density.iconSize, color: colors.icon),
                    SizedBox(width: density.gapLeadingLabel),
                  ],
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        LdText.l(
                          spec.label,
                          color: colors.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (spec.subtitle != null)
                          LdText.ps(
                            spec.subtitle!,
                            color: colors.muted,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  for (final trailing in [...spec.trailing, if (spec.showHandle) const _Trailing.handle()])
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: _TrailingView(
                        trailing: trailing,
                        colors: colors,
                        density: density,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (spec.drop == _DropPos.before)
            const Positioned(left: 0, right: 0, top: 0, height: 2, child: _DropLine()),
          if (spec.drop == _DropPos.after)
            const Positioned(left: 0, right: 0, bottom: 0, height: 2, child: _DropLine()),
          if (spec.drop == _DropPos.inside && spec.autoExpandProgress != null)
            Positioned(
              left: density.edgeInset,
              right: density.edgeInset,
              bottom: 0,
              height: 2,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: constraints.maxWidth * spec.autoExpandProgress!.clamp(0.0, 1.0),
                      height: 2,
                      decoration: BoxDecoration(
                        color: theme.primaryColor,
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );

    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: row,
    );

    return spec.dragging ? Opacity(opacity: 0.38, child: content) : content;
  }

  _RowColors _resolveColors(LdTheme theme, _Density density) {
    if (spec.disabled) {
      final muted = theme.textMuted.withAlpha(170);
      return _RowColors(
        label: muted,
        icon: muted.withAlpha(155),
        chevron: muted.withAlpha(135),
        muted: muted.withAlpha(190),
        selected: false,
      );
    }
    if (spec.selected) {
      final status = LdTouchableStatus(active: true, hovering: spec.hovered, onSurface: true);
      final bundle = ghostColor(theme.primary, theme, status);
      return _RowColors(
        label: bundle.text,
        icon: bundle.icon,
        chevron: bundle.icon,
        muted: bundle.text.withAlpha(190),
        selected: true,
      );
    }
    return _RowColors(
      label: theme.text,
      icon: spec.hovered || spec.focused || spec.pressed ? theme.text : theme.textMuted,
      chevron: spec.hovered || spec.focused || spec.pressed ? theme.text : theme.textMuted,
      muted: theme.textMuted,
      selected: false,
    );
  }

  BoxDecoration? _resolveDecoration(LdTheme theme, _RowColors colors) {
    if (spec.disabled) return null;
    if (spec.dragging) {
      return BoxDecoration(
        color: theme.surface,
        borderRadius: theme.radius(LdSize.s),
        border: Border.all(color: theme.border, width: theme.borderWidth),
      );
    }
    if (spec.drop == _DropPos.inside) {
      return BoxDecoration(
        color: theme.primaryColor.withAlpha(theme.isDark ? 38 : 26),
        borderRadius: theme.radius(LdSize.s),
        border: Border.all(color: theme.primaryColor, width: 2),
      );
    }
    if (spec.selected) {
      final status = LdTouchableStatus(active: true, hovering: spec.hovered, onSurface: true);
      final bundle = ghostColor(theme.primary, theme, status);
      return BoxDecoration(
        color: bundle.surface,
        borderRadius: theme.radius(LdSize.s),
        border: Border.all(
          color: spec.focused ? theme.primaryColor : bundle.border,
          width: spec.focused ? 2 : theme.borderWidth,
        ),
      );
    }
    if (spec.focused) {
      final bundle = neutralGhostColor(
        theme,
        LdTouchableStatus(focus: true, onSurface: true),
      );
      return BoxDecoration(
        color: bundle.surface,
        borderRadius: theme.radius(LdSize.s),
        border: Border.all(color: theme.primaryColor, width: 2),
      );
    }
    if (spec.pressed) {
      final bundle = neutralGhostColor(
        theme,
        LdTouchableStatus(pressed: true, onSurface: true),
      );
      return BoxDecoration(
        color: bundle.surface,
        borderRadius: theme.radius(LdSize.s),
      );
    }
    if (spec.hovered) {
      final bundle = neutralGhostColor(
        theme,
        LdTouchableStatus(hovering: true, onSurface: true),
      );
      return BoxDecoration(
        color: bundle.surface,
        borderRadius: theme.radius(LdSize.s),
      );
    }
    return null;
  }
}

class _Chevron extends StatelessWidget {
  const _Chevron({required this.spec, required this.colors, required this.density});

  final _RowSpec spec;
  final _RowColors colors;
  final _Density density;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return switch (spec.branch) {
      _Branch.leaf => const SizedBox.shrink(),
      _Branch.collapsed => Transform.rotate(
          angle: 0,
          child: Icon(LucideIcons.chevronRight, size: density.chevronSize, color: colors.chevron),
        ),
      _Branch.expanded => Transform.rotate(
          angle: pi / 2,
          child: Icon(LucideIcons.chevronRight, size: density.chevronSize, color: colors.chevron),
        ),
      _Branch.loading => LdLoader(
          size: density.chevronSize,
          neutral: false,
          speed: const Duration(seconds: 2),
        ),
      _Branch.error => Icon(
          LucideIcons.triangleAlert,
          size: density.chevronSize,
          color: spec.disabled ? colors.chevron : theme.errorColor,
        ),
    };
  }
}

class _DepthOverflowChip extends StatelessWidget {
  const _DepthOverflowChip({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: theme.neutralShade(2),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: theme.border, width: 1),
      ),
      child: Text(
        '+$count',
        style: ldBuildTextStyle(
          theme,
          LdTextType.label,
          LdSize.xs,
          color: theme.textMuted,
          lineHeight: 1,
        ),
      ),
    );
  }
}

class _DropLine extends StatelessWidget {
  const _DropLine();

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Row(
      children: [
        SizedBox(width: 12),
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: theme.primaryColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Container(
            height: 2,
            decoration: BoxDecoration(
              color: theme.primaryColor,
              borderRadius: BorderRadius.circular(1),
            ),
          ),
        ),
        const SizedBox(width: 12),
      ],
    );
  }
}

class _TrailingView extends StatelessWidget {
  const _TrailingView({required this.trailing, required this.colors, required this.density});

  final _Trailing trailing;
  final _RowColors colors;
  final _Density density;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return switch (trailing.kind) {
      _TrailingKind.icon => Icon(
          trailing.icon,
          size: density.iconSize,
          color: colors.muted,
        ),
      _TrailingKind.handle => SizedBox(
          width: density.iconSize + 8,
          height: density.iconSize + 8,
          child: Icon(
            LucideIcons.gripVertical,
            size: density.iconSize,
            color: colors.muted.withAlpha(colors.selected ? 200 : 150),
          ),
        ),
      _TrailingKind.check => Icon(
          LucideIcons.check,
          size: density.iconSize,
          color: colors.selected ? colors.icon : theme.primaryColor,
        ),
      _TrailingKind.badge => Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: colors.selected ? theme.primaryColor.withAlpha(32) : theme.neutralShade(2),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            trailing.text!,
            style: ldBuildTextStyle(
              theme,
              LdTextType.label,
              LdSize.s,
              color: colors.selected ? colors.label : theme.textMuted,
              lineHeight: 1,
            ),
          ),
        ),
      _TrailingKind.meta => LdText.ls(
          trailing.text!,
          color: colors.muted,
          maxLines: 1,
        ),
    };
  }
}

// ---------------------------------------------------------------------------
// Status rows (lazy loading, error/retry, empty branch)
// ---------------------------------------------------------------------------

enum _StatusKind { loading, error, empty }

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.depth, required this.kind});

  final int depth;
  final _StatusKind kind;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final density = _Density.of(theme);
    final visualDepth = min(depth, _maxIndentDepth);
    final guideCount = min(depth, _maxIndentDepth);
    final height = switch (kind) {
      _StatusKind.error => density.comfortable ? 48.0 : 36.0,
      _StatusKind.loading => density.statusHeight,
      _StatusKind.empty => density.statusHeight,
    };
    final contentLeft = density.edgeInset + (visualDepth + 1) * density.indentStep;

    final content = switch (kind) {
      _StatusKind.loading => Row(
          children: [
            const _Skeleton(width: 12, height: 12, radius: 3),
            const SizedBox(width: 8),
            const _Skeleton(width: 108, height: 8),
            const SizedBox(width: 6),
            const _Skeleton(width: 42, height: 8),
          ],
        ),
      _StatusKind.error => Row(
          children: [
            Icon(LucideIcons.triangleAlert, size: density.iconSize, color: theme.errorColor),
            const SizedBox(width: 6),
            Expanded(
              child: LdText.ps(
                "Couldn't load children",
                color: theme.errorColor,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            LdButton.vague(
              size: LdSize.xs,
              color: theme.error,
              onPressed: () {},
              child: const Text('Retry'),
            ),
          ],
        ),
      _StatusKind.empty => Row(
          children: [
            Icon(LucideIcons.inbox, size: density.iconSize * 0.9, color: theme.textMuted.withAlpha(170)),
            const SizedBox(width: 6),
            LdText.ps('No items', color: theme.textMuted),
          ],
        ),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            if (kind == _StatusKind.error)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.errorColor.withAlpha(theme.isDark ? 30 : 18),
                    borderRadius: theme.radius(LdSize.s),
                    border: Border.all(
                      color: theme.errorColor.withAlpha(theme.isDark ? 100 : 70),
                      width: theme.borderWidth,
                    ),
                  ),
                ),
              ),
            for (var k = 0; k < guideCount; k++)
              Positioned(
                left: density.edgeInset + k * density.indentStep + density.indentStep / 2 - 0.5,
                top: 0,
                bottom: 0,
                width: 1,
                child: ColoredBox(color: theme.border),
              ),
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.only(left: contentLeft, right: density.edgeInset),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: content,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Boards
// ---------------------------------------------------------------------------

class _FoundationsBoard extends StatelessWidget {
  const _FoundationsBoard();

  @override
  Widget build(BuildContext context) {
    return const _Page(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _Header(
            title: 'LdTree — row anatomy, indentation & density',
            subtitle:
                'Prototype v0.1  ·  compact / pointer density (LdThemeSize.s, desktop default)  ·  light theme  ·  rows are injected in states for inspection',
            tag: '#287  ->  foundations',
          ),
          SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 55,
                child: _Panel(
                  title: 'File tree — indentation guides, chevrons, deep nesting',
                  subtitle:
                      '1px guides sit at ancestor slot centres  ·  guide step = 20px  ·  visual depth capped at 6 (+N chip for deeper rows)',
                  child: _FoundationsTree(),
                ),
              ),
              SizedBox(width: 16),
              Expanded(
                flex: 45,
                child: Column(
                  children: [
                    _SpecCard(
                      title: 'Row metrics — compact / pointer',
                      lines: [
                        ('Row height', '32px minimum (44px with subtitle); no row dividers'),
                        ('Outer inset', '4px left/right around the rounded row surface'),
                        ('Content padding', '8px left/right inside the row surface'),
                        ('Radius', 'theme.radius(LdSize.s) = 8px  ·  surface only on hover/selected/focus'),
                        ('Indent step', '20px per level (24px in comfortable/touch density)'),
                        ('Slot layout', 'chevron slot 20px  ->  2px gap  ->  leading 16px  ->  8px gap  ->  label'),
                        ('Chevron', 'LucideIcons.chevronRight 16px, textMuted; rotates 90 deg when expanded'),
                        ('Leading', '16px Lucide icon or LdAvatar (24px); optional, builder-owned'),
                        ('Trailing', '6px gap between items; badges/meta/actions/handle, 16px icons'),
                        ('Typography', 'label: LdText.l (label/m); subtitle + meta: LdText.ps / LdText.ls muted'),
                      ],
                    ),
                    SizedBox(height: 12),
                    _SpecCard(
                      title: 'Guides, depth cap & motion',
                      lines: [
                        ('Guide line', '1px theme.border at slot centre (edgeInset + k·step + step/2), full row height'),
                        ('Depth cap', 'maxIndentDepth = 6 -> 6 guides max (120px) + chevron slot = 140px; deeper rows align at slot 6'),
                        ('Overflow chip', 'small +N pill (label/xs, textMuted, neutralShade(2) fill) before the leading icon'),
                        ('Chevron motion', '0 to 90 deg over 150ms easeOutCubic; instant when ldDisableAnimations / reduced motion'),
                        ('Row motion', 'none in v1 — expansion inserts/removes rows instantly (no height animation)'),
                        ('Density switch', 'theme.themeSize == s -> compact; m/l -> comfortable: 44px rows, 24px indent, 12px inset'),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FoundationsTree extends StatelessWidget {
  const _FoundationsTree();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const _ProtoRow(
          spec: _RowSpec(
            label: 'Program',
            depth: 0,
            branch: _Branch.expanded,
            icon: LucideIcons.folderOpen,
            trailing: [_Trailing.badge('18')],
          ),
        ),
        const _ProtoRow(
          spec: _RowSpec(label: 'Research', depth: 1, branch: _Branch.expanded, icon: LucideIcons.folderOpen),
        ),
        const _ProtoRow(
          spec: _RowSpec(label: '2026', depth: 2, branch: _Branch.expanded, icon: LucideIcons.folderOpen),
        ),
        const _ProtoRow(
          spec: _RowSpec(label: 'Q4', depth: 3, branch: _Branch.expanded, icon: LucideIcons.folderOpen),
        ),
        const _ProtoRow(
          spec: _RowSpec(label: 'Analysis', depth: 4, branch: _Branch.expanded, icon: LucideIcons.folderOpen),
        ),
        const _ProtoRow(
          spec: _RowSpec(
            label: 'Interviews',
            depth: 5,
            branch: _Branch.expanded,
            icon: LucideIcons.folderOpen,
            trailing: [_Trailing.badge('12')],
          ),
        ),
        const _ProtoRow(
          spec: _RowSpec(label: 'Transcripts', depth: 6, branch: _Branch.expanded, icon: LucideIcons.folderOpen),
        ),
        const _ProtoRow(
          spec: _RowSpec(label: 'Participant 01', depth: 7, branch: _Branch.expanded, icon: LucideIcons.folderOpen),
        ),
        const _ProtoRow(
          spec: _RowSpec(label: 'session-notes.md', depth: 8, icon: LucideIcons.fileText, trailing: [_Trailing.meta('8 KB')]),
        ),
        const _ProtoRow(
          spec: _RowSpec(label: 'Synthesis.md', depth: 4, icon: LucideIcons.fileText, trailing: [_Trailing.meta('24 KB')]),
        ),
        const _ProtoRow(
          spec: _RowSpec(
            label: 'Budget.xlsx',
            depth: 3,
            icon: LucideIcons.fileSpreadsheet,
            selected: true,
            trailing: [_Trailing.meta('2.4 MB'), _Trailing.handle()],
          ),
        ),
        const _ProtoRow(
          spec: _RowSpec(label: 'Roadmap.md', depth: 2, icon: LucideIcons.fileText),
        ),
        const _ProtoRow(
          spec: _RowSpec(
            label: 'Guidelines',
            depth: 1,
            branch: _Branch.collapsed,
            icon: LucideIcons.folder,
            hovered: true,
            showHandle: true,
          ),
        ),
        const _ProtoRow(
          spec: _RowSpec(
            label: 'Shared drive',
            depth: 1,
            branch: _Branch.error,
            icon: LucideIcons.cloud,
          ),
        ),
        const _StatusRow(depth: 2, kind: _StatusKind.error),
        const _ProtoRow(
          spec: _RowSpec(
            label: 'Archive',
            depth: 1,
            branch: _Branch.expanded,
            icon: LucideIcons.folderOpen,
          ),
        ),
        const _StatusRow(depth: 2, kind: _StatusKind.empty),
        const _ProtoRow(
          spec: _RowSpec(
            label: 'External drive',
            depth: 1,
            branch: _Branch.loading,
            icon: LucideIcons.hardDrive,
          ),
        ),
        const _StatusRow(depth: 2, kind: _StatusKind.loading),
        const _ProtoRow(
          spec: _RowSpec(
            label: 'Legacy export',
            depth: 1,
            icon: LucideIcons.lock,
            disabled: true,
          ),
        ),
      ],
    );
  }
}

class _StatesBoard extends StatelessWidget {
  const _StatesBoard();

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return _Page(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _Header(
            title: 'LdTree — row & branch states',
            subtitle:
                'Prototype v0.1  ·  ${theme.isDark ? 'dark' : 'light'} theme  ·  compact / pointer density  ·  state colors reuse neutralGhostColor / ghostColor so the real LdTouchableSurface matches',
            tag: '#287  ->  states',
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 55,
                child: _Panel(
                  title: 'Row states',
                  subtitle: 'Each candidate is shown at depth 1 inside a parent guide so guides and trailing affordances stay visible',
                  child: Column(
                    children: [
                      const _StateRow(
                        title: 'Default',
                        description: 'Transparent surface, theme.text label, textMuted icon + chevron.',
                        spec: _RowSpec(
                          label: 'Design',
                          depth: 1,
                          branch: _Branch.expanded,
                          icon: LucideIcons.folderOpen,
                        ),
                      ),
                      const _StateRow(
                        title: 'Hover / pointer',
                        description: 'neutralShade(2) surface (onSurface), text + textMuted icons, handle + actions reveal.',
                        spec: _RowSpec(
                          label: 'Guidelines',
                          depth: 1,
                          branch: _Branch.collapsed,
                          icon: LucideIcons.folder,
                          hovered: true,
                          showHandle: true,
                          trailing: [_Trailing.icon(LucideIcons.ellipsis)],
                        ),
                      ),
                      const _StateRow(
                        title: 'Pressed',
                        description: 'neutralShade(3) surface (same as neutralGhostColor pressed).',
                        spec: _RowSpec(
                          label: 'Product',
                          depth: 1,
                          branch: _Branch.expanded,
                          icon: LucideIcons.folderOpen,
                          pressed: true,
                        ),
                      ),
                      const _StateRow(
                        title: 'Selected',
                        description: 'ghostColor(primary) active: primary-tinted surface + 1px primary border + primary text/icon.',
                        spec: _RowSpec(
                          label: 'Budget.xlsx',
                          depth: 1,
                          icon: LucideIcons.fileSpreadsheet,
                          selected: true,
                          trailing: [_Trailing.meta('2.4 MB'), _Trailing.handle()],
                        ),
                      ),
                      const _StateRow(
                        title: 'Focus visible',
                        description: 'neutralShade(3) surface + 2px theme.primaryColor ring; label stays theme.text.',
                        spec: _RowSpec(
                          label: 'Interviews',
                          depth: 1,
                          branch: _Branch.expanded,
                          icon: LucideIcons.folderOpen,
                          focused: true,
                        ),
                      ),
                      const _StateRow(
                        title: 'Selected + focus',
                        description: 'Selected style + 2px primary ring so keyboard focus reads on top of selection.',
                        spec: _RowSpec(
                          label: 'Synthesis.md',
                          depth: 1,
                          icon: LucideIcons.fileText,
                          selected: true,
                          focused: true,
                        ),
                      ),
                      const _StateRow(
                        title: 'Disabled',
                        description: 'No surface, no chevron action, textMuted @ 60%, focus/drag/drop blocked by the row widget.',
                        spec: _RowSpec(
                          label: 'Legacy export',
                          depth: 1,
                          icon: LucideIcons.lock,
                          disabled: true,
                        ),
                      ),
                      const _StateRow(
                        title: 'Dragging source',
                        description: 'Row drops to 38% opacity, keeps its surface outline; ghost floats in overlay (see drag board).',
                        spec: _RowSpec(
                          label: 'Logo.svg',
                          depth: 1,
                          icon: LucideIcons.image,
                          dragging: true,
                          showHandle: true,
                        ),
                      ),
                      const _StateRow(
                        title: 'Drop into (auto-expand)',
                        description: '2px primary border + primary @ 10-15% fill; 2px fill bar along the bottom hints auto-expand progress.',
                        spec: _RowSpec(
                          label: 'Archive',
                          depth: 1,
                          branch: _Branch.collapsed,
                          icon: LucideIcons.folder,
                          drop: _DropPos.inside,
                          autoExpandProgress: 0.65,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                flex: 45,
                child: Column(
                  children: [
                    const _Panel(
                      title: 'Branch states',
                      subtitle: 'Branch status rows are non-interactive children at depth + 1 and share the guide grid',
                      child: _BranchStatesTree(),
                    ),
                    const SizedBox(height: 12),
                    _Panel(
                      title: 'Root states',
                      subtitle: 'The same empty / error language is reused for the root branch',
                      child: Column(
                        children: [
                          Container(
                            height: 150,
                            decoration: BoxDecoration(
                              color: theme.background,
                              borderRadius: theme.radius(LdSize.s),
                              border: Border.all(color: theme.border, width: theme.borderWidth),
                            ),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const LdAvatar(
                                    size: LdSize.s,
                                    circular: true,
                                    child: Icon(LucideIcons.folderOpen, size: 16),
                                  ),
                                  const SizedBox(height: 8),
                                  LdText.p('No items yet'),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          const _Annotation(
                            title: 'Notes',
                            text:
                                'No load-more row in v1: #286 resolved full ordered children per parent (no child paging). Root empty/error use the current LdListEmpty / retry language, centred in the tree viewport.',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StateRow extends StatelessWidget {
  const _StateRow({required this.title, required this.description, required this.spec});

  final String title;
  final String description;
  final _RowSpec spec;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 282,
            child: _ProtoRow(spec: spec),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _Annotation(title: title, text: description),
          ),
        ],
      ),
    );
  }
}

class _BranchStatesTree extends StatelessWidget {
  const _BranchStatesTree();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: const [
        _ProtoRow(
          spec: _RowSpec(
            label: 'Design',
            depth: 0,
            branch: _Branch.expanded,
            icon: LucideIcons.folderOpen,
          ),
        ),
        _ProtoRow(
          spec: _RowSpec(
            label: 'Brand',
            depth: 1,
            branch: _Branch.expanded,
            icon: LucideIcons.folderOpen,
          ),
        ),
        _ProtoRow(
          spec: _RowSpec(label: 'Logo.svg', depth: 2, icon: LucideIcons.image),
        ),
        _ProtoRow(
          spec: _RowSpec(
            label: 'Syncing...',
            depth: 1,
            branch: _Branch.loading,
            icon: LucideIcons.folderOpen,
          ),
        ),
        _StatusRow(depth: 2, kind: _StatusKind.loading),
        _ProtoRow(
          spec: _RowSpec(
            label: 'Shared drive',
            depth: 1,
            branch: _Branch.error,
            icon: LucideIcons.cloud,
          ),
        ),
        _StatusRow(depth: 2, kind: _StatusKind.error),
        _ProtoRow(
          spec: _RowSpec(
            label: 'Archive',
            depth: 1,
            branch: _Branch.expanded,
            icon: LucideIcons.folderOpen,
          ),
        ),
        _StatusRow(depth: 2, kind: _StatusKind.empty),
        _ProtoRow(
          spec: _RowSpec(
            label: 'Guidelines',
            depth: 0,
            branch: _Branch.collapsed,
            icon: LucideIcons.folder,
          ),
        ),
      ],
    );
  }
}

class _UseCasesBoard extends StatelessWidget {
  const _UseCasesBoard();

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return _Page(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _Header(
            title: 'LdTree — representative use cases',
            subtitle:
                'Prototype v0.1  ·  ${theme.isDark ? 'dark' : 'light'} theme  ·  compact / pointer density  ·  one shared row primitive, consumer-supplied leading/trailing/builder',
            tag: '#287  ->  use cases',
          ),
          const SizedBox(height: 18),
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 34,
                child: Column(
                  children: [
                    _UseCaseFileBrowser(),
                  ],
                ),
              ),
              SizedBox(width: 14),
              Expanded(
                flex: 33,
                child: Column(
                  children: [
                    _UseCaseNavigation(),
                    SizedBox(height: 12),
                    _UseCaseOrgHierarchy(),
                  ],
                ),
              ),
              SizedBox(width: 14),
              Expanded(
                flex: 33,
                child: Column(
                  children: [
                    _UseCaseCategoryPicker(),
                    SizedBox(height: 12),
                    _UseCaseInspector(),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UseCaseFileBrowser extends StatelessWidget {
  const _UseCaseFileBrowser();

  @override
  Widget build(BuildContext context) {
    return const _Panel(
      title: 'File / folder browser',
      subtitle: 'Mixed leading icons, metadata, badges, lazy loading, error retry, empty folder & selection.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _ProtoRow(
            spec: _RowSpec(
              label: 'Design',
              depth: 0,
              branch: _Branch.expanded,
              icon: LucideIcons.folderOpen,
              trailing: [_Trailing.badge('12')],
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Brand',
              depth: 1,
              branch: _Branch.expanded,
              icon: LucideIcons.folderOpen,
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Assets',
              depth: 2,
              branch: _Branch.expanded,
              icon: LucideIcons.folderOpen,
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Logo.svg',
              depth: 3,
              icon: LucideIcons.image,
              selected: true,
              trailing: [_Trailing.meta('48 KB'), _Trailing.handle()],
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Moodboard.png',
              depth: 3,
              icon: LucideIcons.image,
              hovered: true,
              showHandle: true,
              trailing: [_Trailing.icon(LucideIcons.ellipsis)],
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Brand guide.pdf',
              depth: 3,
              icon: LucideIcons.fileText,
              trailing: [_Trailing.meta('2.4 MB')],
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Product',
              depth: 0,
              branch: _Branch.expanded,
              icon: LucideIcons.folderOpen,
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Specs',
              depth: 1,
              branch: _Branch.expanded,
              icon: LucideIcons.folderOpen,
              trailing: [_Trailing.badge('6')],
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'api.yaml',
              depth: 2,
              icon: LucideIcons.fileCode,
              trailing: [_Trailing.meta('8 KB')],
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Research',
              depth: 1,
              branch: _Branch.collapsed,
              icon: LucideIcons.folder,
              trailing: [_Trailing.badge('24')],
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Shared drive',
              depth: 0,
              branch: _Branch.error,
              icon: LucideIcons.cloud,
            ),
          ),
          _StatusRow(depth: 1, kind: _StatusKind.error),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Archive',
              depth: 0,
              branch: _Branch.expanded,
              icon: LucideIcons.folderOpen,
            ),
          ),
          _StatusRow(depth: 1, kind: _StatusKind.empty),
          _ProtoRow(
            spec: _RowSpec(
              label: 'External drive',
              depth: 0,
              branch: _Branch.loading,
              icon: LucideIcons.hardDrive,
            ),
          ),
          _StatusRow(depth: 1, kind: _StatusKind.loading),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Legacy export',
              depth: 0,
              icon: LucideIcons.lock,
              disabled: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _UseCaseNavigation extends StatelessWidget {
  const _UseCaseNavigation();

  @override
  Widget build(BuildContext context) {
    return const _Panel(
      title: 'Navigation tree',
      subtitle: 'Current destination selected; compact rows with gaps between top-level groups.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _ProtoRow(
            spec: _RowSpec(
              label: 'Workspace',
              depth: 0,
              branch: _Branch.expanded,
              icon: LucideIcons.building2,
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Dashboards',
              depth: 1,
              branch: _Branch.expanded,
              icon: LucideIcons.layoutGrid,
              selected: true,
              trailing: [_Trailing.badge('3')],
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(label: 'Overview', depth: 2, icon: LucideIcons.globe),
          ),
          _ProtoRow(
            spec: _RowSpec(label: 'Reports', depth: 2, icon: LucideIcons.fileText),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Settings',
              depth: 1,
              branch: _Branch.expanded,
              icon: LucideIcons.settings,
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Members',
              depth: 2,
              icon: LucideIcons.users,
              trailing: [_Trailing.badge('8')],
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Billing',
              depth: 2,
              icon: LucideIcons.hash,
            ),
          ),
        ],
      ),
    );
  }
}

class _UseCaseOrgHierarchy extends StatelessWidget {
  const _UseCaseOrgHierarchy();

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return _Panel(
      title: 'Org / hierarchy browser',
      subtitle: 'LdAvatar leading + subtitle (role / report count); 44px rows for two-line density.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _ProtoRow(
            spec: _RowSpec(
              label: 'Elena Rossi',
              subtitle: 'CEO · 248 reports',
              depth: 0,
              branch: _Branch.expanded,
              leading: LdAvatar(
                size: LdSize.s,
                circular: true,
                color: theme.primary,
                child: const Text('ER'),
              ),
              trailing: [_Trailing.badge('248')],
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Marco Bianchi',
              subtitle: 'VP Engineering · 4 teams',
              depth: 1,
              branch: _Branch.expanded,
              leading: LdAvatar(
                size: LdSize.s,
                circular: true,
                color: theme.success,
                child: const Text('MB'),
              ),
              trailing: [_Trailing.badge('4')],
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Sofia Chen',
              subtitle: 'Engineering Manager',
              depth: 2,
              branch: _Branch.expanded,
              leading: LdAvatar(
                size: LdSize.s,
                circular: true,
                color: theme.warning,
                child: const Text('SC'),
              ),
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Luca Park',
              subtitle: 'Staff Engineer · Platform',
              depth: 3,
              leading: LdAvatar(
                size: LdSize.s,
                circular: true,
                color: theme.secondary,
                child: const Text('LP'),
              ),
              selected: true,
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Aisha Khan',
              subtitle: 'Senior Engineer · Data',
              depth: 3,
              leading: LdAvatar(
                size: LdSize.s,
                circular: true,
                color: theme.primary,
                child: const Text('AK'),
              ),
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Jonas Weber',
              subtitle: 'Senior Engineer · Web',
              depth: 2,
              leading: LdAvatar(
                size: LdSize.s,
                circular: true,
                color: theme.success,
                child: const Text('JW'),
              ),
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Priya Nair',
              subtitle: 'VP Product · 32 people',
              depth: 1,
              branch: _Branch.collapsed,
              leading: LdAvatar(
                size: LdSize.s,
                circular: true,
                color: theme.error,
                child: const Text('PN'),
              ),
              trailing: [_Trailing.badge('32')],
            ),
          ),
        ],
      ),
    );
  }
}

class _UseCaseCategoryPicker extends StatelessWidget {
  const _UseCaseCategoryPicker();

  @override
  Widget build(BuildContext context) {
    return const _Panel(
      title: 'Category picker',
      subtitle: 'Single-select tree picker (Monkey): row highlight + trailing check, disabled category, leaf-only / any-node configurable.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _ProtoRow(
            spec: _RowSpec(
              label: 'Hardware',
              depth: 0,
              branch: _Branch.expanded,
              icon: LucideIcons.folderOpen,
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Laptops',
              depth: 1,
              icon: LucideIcons.tag,
              selected: true,
              trailing: [_Trailing.check()],
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(label: 'Desktops', depth: 1, icon: LucideIcons.tag),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Peripherals',
              depth: 1,
              branch: _Branch.collapsed,
              icon: LucideIcons.folder,
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Accessories',
              depth: 1,
              icon: LucideIcons.tag,
              disabled: true,
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Software',
              depth: 0,
              branch: _Branch.expanded,
              icon: LucideIcons.folderOpen,
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(label: 'Productivity', depth: 1, icon: LucideIcons.tag),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Developer tools',
              depth: 1,
              branch: _Branch.collapsed,
              icon: LucideIcons.folder,
              trailing: [_Trailing.badge('9')],
            ),
          ),
        ],
      ),
    );
  }
}

class _UseCaseInspector extends StatelessWidget {
  const _UseCaseInspector();

  @override
  Widget build(BuildContext context) {
    return const _Panel(
      title: 'Inspector / layers',
      subtitle: 'Trailing visibility actions, selected layer, hover-revealed handle and a dragging layer.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _ProtoRow(
            spec: _RowSpec(
              label: 'Page',
              depth: 0,
              branch: _Branch.expanded,
              icon: LucideIcons.layers,
              trailing: [_Trailing.icon(LucideIcons.eye)],
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Hero section',
              depth: 1,
              branch: _Branch.expanded,
              icon: LucideIcons.square,
              selected: true,
              trailing: [_Trailing.icon(LucideIcons.eye)],
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Headline',
              depth: 2,
              icon: LucideIcons.type,
              hovered: true,
              showHandle: true,
              trailing: [_Trailing.icon(LucideIcons.eye), _Trailing.icon(LucideIcons.ellipsis)],
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'CTA Button',
              depth: 2,
              icon: LucideIcons.component,
              trailing: [_Trailing.icon(LucideIcons.eyeOff)],
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Body copy',
              depth: 2,
              icon: LucideIcons.type,
              trailing: [_Trailing.icon(LucideIcons.eye)],
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Footer',
              depth: 1,
              branch: _Branch.collapsed,
              icon: LucideIcons.square,
              trailing: [_Trailing.icon(LucideIcons.eye)],
            ),
          ),
          _ProtoRow(
            spec: _RowSpec(
              label: 'Grid overlay',
              depth: 1,
              icon: LucideIcons.layoutGrid,
              dragging: true,
              showHandle: true,
              trailing: [_Trailing.icon(LucideIcons.eye)],
            ),
          ),
        ],
      ),
    );
  }
}

class _DragDropBoard extends StatelessWidget {
  const _DragDropBoard();

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return _Page(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _Header(
            title: 'LdTree — drag & drop affordances',
            subtitle:
                'Prototype v0.1  ·  ${theme.isDark ? 'dark' : 'light'} theme  ·  compact / pointer density  ·  visual surfaces only (gesture thresholds live in #290)',
            tag: '#287  ->  drag & drop',
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 58,
                child: Column(
                  children: const [
                    _Panel(
                      title: 'A · Drop between siblings',
                      subtitle: '2px primary insertion line sits in the seam at the target edge; source row fades to 38%; ghost stays under the pointer.',
                      child: _DropBetweenTree(),
                    ),
                    SizedBox(height: 12),
                    _Panel(
                      title: 'B · Drop into a folder + auto-expand hint',
                      subtitle: 'Primary-tinted row with 2px primary border; a 2px progress bar along the bottom fills over the 600ms hold before expanding.',
                      child: _DropInsideTree(),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                flex: 42,
                child: _Panel(
                  title: 'Drag visuals & rules',
                  subtitle: 'Tokens for the shared overlay + row decorations',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _DragGhostDemo(),
                      const SizedBox(height: 14),
                      const _Annotation(
                        title: 'Handle',
                        text:
                            'Trailing gripVertical (16px in a 24px hit area), revealed on row hover / focus / selected and while dragging on pointer platforms. Touch: long-press the row (or an always-visible handle in explicit reorder mode).',
                      ),
                      const SizedBox(height: 10),
                      const _Annotation(
                        title: 'Ghost',
                        text:
                            'Snapshot of the row (label + leading only, no guides), max 240px wide, opacity 95%, theme.surface, floatingBorder and ldShadowHover, radius s; ignores pointer + semantics.',
                      ),
                      const SizedBox(height: 10),
                      const _Annotation(
                        title: 'Drop indicators',
                        text:
                            'Between siblings: 2px primary line + 6px dot, inset 12px, drawn at the seam of the target row (before/after). Inside an expandable branch: primary @ 12% fill + 2px primary border + auto-expand progress bar. Leaves never show "inside".',
                      ),
                      const SizedBox(height: 10),
                      const _Annotation(
                        title: 'Invalid & auto-expand',
                        text:
                            'Self, descendants and disabled rows show no target indicator. Hold over a collapsed expandable branch for 600ms: the bottom bar fills, then the branch expands (chevron rotates 90 deg) and the inside target stays active. Leaving resets the bar.',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DropBetweenTree extends StatelessWidget {
  const _DropBetweenTree();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: const [
        _ProtoRow(
          spec: _RowSpec(
            label: 'Design',
            depth: 0,
            branch: _Branch.expanded,
            icon: LucideIcons.folderOpen,
          ),
        ),
        _ProtoRow(
          spec: _RowSpec(
            label: 'Brand',
            depth: 1,
            branch: _Branch.expanded,
            icon: LucideIcons.folderOpen,
          ),
        ),
        _ProtoRow(
          spec: _RowSpec(
            label: 'Logo.svg',
            depth: 2,
            icon: LucideIcons.image,
            dragging: true,
            showHandle: true,
            trailing: [_Trailing.meta('48 KB')],
          ),
        ),
        _ProtoRow(
          spec: _RowSpec(
            label: 'Color tokens',
            depth: 2,
            icon: LucideIcons.palette,
            drop: _DropPos.before,
          ),
        ),
        _ProtoRow(
          spec: _RowSpec(
            label: 'Typography',
            depth: 2,
            icon: LucideIcons.type,
          ),
        ),
        _ProtoRow(
          spec: _RowSpec(
            label: 'Guidelines',
            depth: 1,
            branch: _Branch.collapsed,
            icon: LucideIcons.folder,
          ),
        ),
      ],
    );
  }
}

class _DropInsideTree extends StatelessWidget {
  const _DropInsideTree();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: const [
        _ProtoRow(
          spec: _RowSpec(
            label: 'Design',
            depth: 0,
            branch: _Branch.expanded,
            icon: LucideIcons.folderOpen,
          ),
        ),
        _ProtoRow(
          spec: _RowSpec(
            label: 'Brand',
            depth: 1,
            branch: _Branch.expanded,
            icon: LucideIcons.folderOpen,
          ),
        ),
        _ProtoRow(
          spec: _RowSpec(
            label: 'Logo.svg',
            depth: 2,
            icon: LucideIcons.image,
            dragging: true,
            showHandle: true,
          ),
        ),
        _ProtoRow(
          spec: _RowSpec(
            label: 'Archive',
            depth: 1,
            branch: _Branch.collapsed,
            icon: LucideIcons.folder,
            drop: _DropPos.inside,
            autoExpandProgress: 0.65,
          ),
        ),
        _ProtoRow(
          spec: _RowSpec(
            label: 'Guidelines',
            depth: 1,
            branch: _Branch.collapsed,
            icon: LucideIcons.folder,
          ),
        ),
      ],
    );
  }
}

class _DragGhostDemo extends StatelessWidget {
  const _DragGhostDemo();

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.background,
        borderRadius: theme.radius(LdSize.s),
        border: Border.all(color: theme.border, width: theme.borderWidth),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          LdText.caption('Ghost feedback', size: LdSize.xs, color: theme.textMuted),
          const SizedBox(height: 10),
          Container(
            constraints: const BoxConstraints(maxWidth: 240),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: theme.surface,
              borderRadius: theme.radius(LdSize.s),
              border: Border.all(color: theme.floatingBorder, width: theme.borderWidth),
              boxShadow: [ldShadowHover],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.image, size: 16, color: theme.textMuted),
                const SizedBox(width: 8),
                Flexible(child: LdText.l('Logo.svg', maxLines: 1, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 10),
                LdText.ls('48 KB', color: theme.textMuted),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: theme.primaryColor, shape: BoxShape.circle),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Container(
                  height: 2,
                  decoration: BoxDecoration(color: theme.primaryColor, borderRadius: BorderRadius.circular(1)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LdText.caption('Insertion line · 2px primary', size: LdSize.xs, color: theme.textMuted),
        ],
      ),
    );
  }
}

class _TouchPickerBoard extends StatelessWidget {
  const _TouchPickerBoard();

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Container(
      color: theme.background,
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Container(
          width: 438,
          height: 898,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: theme.surface,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: theme.border, width: theme.borderWidth),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LdText.h('Move to folder', color: theme.text),
                    const SizedBox(height: 4),
                    LdText.ps(
                      'Comfortable / touch density  ·  LdThemeSize.m  ·  44px rows, 24px indent, 12px inset  ·  single-select picker',
                      color: theme.textMuted,
                    ),
                  ],
                ),
              ),
              Container(height: 1, color: theme.border),
              const Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ProtoRow(
                        spec: _RowSpec(
                          label: 'Hardware',
                          depth: 0,
                          branch: _Branch.expanded,
                          icon: LucideIcons.folderOpen,
                          trailing: [_Trailing.badge('12')],
                        ),
                      ),
                      _ProtoRow(
                        spec: _RowSpec(
                          label: 'Laptops',
                          depth: 1,
                          icon: LucideIcons.tag,
                          selected: true,
                          trailing: [_Trailing.check()],
                        ),
                      ),
                      _ProtoRow(
                        spec: _RowSpec(
                          label: 'Desktops',
                          depth: 1,
                          icon: LucideIcons.tag,
                        ),
                      ),
                      _ProtoRow(
                        spec: _RowSpec(
                          label: 'Peripherals',
                          depth: 1,
                          branch: _Branch.collapsed,
                          icon: LucideIcons.folder,
                        ),
                      ),
                      _ProtoRow(
                        spec: _RowSpec(
                          label: 'Accessories',
                          depth: 1,
                          icon: LucideIcons.tag,
                          disabled: true,
                        ),
                      ),
                      _ProtoRow(
                        spec: _RowSpec(
                          label: 'Software',
                          depth: 0,
                          branch: _Branch.expanded,
                          icon: LucideIcons.folderOpen,
                        ),
                      ),
                      _ProtoRow(
                        spec: _RowSpec(
                          label: 'Productivity',
                          depth: 1,
                          icon: LucideIcons.tag,
                        ),
                      ),
                      _ProtoRow(
                        spec: _RowSpec(
                          label: 'Developer tools',
                          depth: 1,
                          branch: _Branch.collapsed,
                          icon: LucideIcons.folder,
                          trailing: [_Trailing.badge('9')],
                        ),
                      ),
                      _ProtoRow(
                        spec: _RowSpec(
                          label: 'Network & cloud',
                          depth: 0,
                          branch: _Branch.loading,
                          icon: LucideIcons.cloud,
                        ),
                      ),
                      _StatusRow(depth: 1, kind: _StatusKind.loading),
                      _ProtoRow(
                        spec: _RowSpec(
                          label: 'Legacy archive',
                          depth: 0,
                          branch: _Branch.error,
                          icon: LucideIcons.archive,
                        ),
                      ),
                      _StatusRow(depth: 1, kind: _StatusKind.error),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: theme.border, width: theme.borderWidth)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    LdButton.outline(
                      size: LdSize.m,
                      onPressed: () {},
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    LdButton(
                      size: LdSize.m,
                      onPressed: () {},
                      child: const Text('Move here'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
