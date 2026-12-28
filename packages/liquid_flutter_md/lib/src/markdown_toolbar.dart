import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_md/src/markdown_editing_controller.dart';
import 'package:liquid_flutter_md/src/markdown_format_state.dart';
import 'package:liquid_flutter_md/src/markdown_insert_dialogs.dart';
import 'package:liquid_flutter_md/src/markdown_platform.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Builds custom toolbar content from the controller and the generated
/// default toolbar content.
///
/// The builder can wrap [defaultContent] or replace it entirely.
typedef LdMarkdownToolbarBuilder =
    Widget Function(
      BuildContext context,
      LdMarkdownEditingController controller,
      Widget defaultContent,
    );

/// Formats a platform-appropriate shortcut hint.
///
/// Apple platforms use the compact modifier symbols (`⌘`, `⇧`, `⌥`); other
/// platforms spell out `Ctrl`, `Shift`, and `Alt`.
String _shortcutHint(
  LdPlatform platform, {
  required String key,
  bool shift = false,
  bool alt = false,
}) {
  if (isAppleMarkdownPlatform(platform)) {
    final buffer = StringBuffer();
    if (alt) buffer.write('⌥');
    if (shift) buffer.write('⇧');
    buffer.write('⌘');
    buffer.write(key);
    return buffer.toString();
  }
  final parts = <String>['Ctrl', if (alt) 'Alt', if (shift) 'Shift', key];
  return parts.join('+');
}

String _tooltipLabel(String label, String? shortcut) {
  if (shortcut == null || shortcut.isEmpty) return label;
  return '$label ($shortcut)';
}

/// A toolbar button matching the built-in markdown toolbar controls.
///
/// Use this helper for custom tools so they share the built-in ghost styling,
/// Lucide icon sizing, tooltip/shortcut presentation, active and disabled
/// states, semantic label, and focus-preserving taps.
///
/// ```dart
/// LdMarkdownToolbarButton(
///   icon: LucideIcons.star,
///   label: 'Favorite',
///   shortcut: '⌘S',
///   onPressed: () => controller.toggleBold(),
/// )
/// ```
class LdMarkdownToolbarButton extends StatelessWidget {
  /// Lucide icon rendered inside the button.
  final IconData icon;

  /// Action label used for tooltips and as the default semantic label.
  final String label;

  /// Optional explicit tooltip message. Defaults to [label] with [shortcut]
  /// appended when present.
  final String? tooltip;

  /// Optional platform-formatted shortcut hint shown in the tooltip.
  final String? shortcut;

  /// Called when the button is tapped.
  final VoidCallback? onPressed;

  /// Whether the button is highlighted as active.
  final bool active;

  /// Prevents interaction when true.
  final bool disabled;

  /// Optional semantic label overriding [label].
  final String? semanticLabel;

  /// Button sizing forwarded to [LdButton].
  final LdSize size;

  const LdMarkdownToolbarButton({
    super.key,
    required this.icon,
    this.label = '',
    this.tooltip,
    this.shortcut,
    this.onPressed,
    this.active = false,
    this.disabled = false,
    this.semanticLabel,
    this.size = LdSize.m,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveLabel = label.isNotEmpty
        ? label
        : (semanticLabel ?? tooltip ?? '');
    final effectiveSemanticLabel =
        semanticLabel ?? (effectiveLabel.isNotEmpty ? effectiveLabel : null);
    final tooltipMessage = tooltip ?? _tooltipLabel(effectiveLabel, shortcut);
    final isDisabled = disabled || onPressed == null;

    final button = LdButton.ghost(
      onPressed: () => onPressed?.call(),
      disabled: isDisabled,
      active: active,
      size: size,
      noFocusOnTap: true,
      child: Icon(icon),
    );

    final wrapped = TextFieldTapRegion(
      child: LdWrapConditional(
        condition: effectiveSemanticLabel != null,
        child: button,
        builder: (context, child) => MergeSemantics(
          child: Semantics(
            label: effectiveSemanticLabel,
            tooltip: tooltipMessage.isEmpty ? null : tooltipMessage,
            toggled: active,
            child: child,
          ),
        ),
      ),
    );

    return LdWrapConditional(
      condition: tooltipMessage.isNotEmpty,
      child: wrapped,
      builder: (context, child) => LdTooltip(
        message: tooltipMessage,
        excludeFromSemantics: true,
        child: child,
      ),
    );
  }
}

/// Formatting toolbar for an [LdMarkdownEditingController].
///
/// Renders the built-in ghost icon controls in grouped order with vertical
/// dividers between groups, and reflects the controller's active
/// [LdMarkdownFormatState].
class LdMarkdownToolbar extends StatelessWidget {
  /// Controller whose selection and text drive the toolbar.
  final LdMarkdownEditingController controller;

  /// Custom widgets rendered as their own divider-separated group before the
  /// built-in groups.
  final List<Widget> leading;

  /// Custom widgets rendered as their own divider-separated group after the
  /// built-in groups.
  final List<Widget> trailing;

  /// Optional builder that can wrap or replace the generated toolbar content.
  final LdMarkdownToolbarBuilder? builder;

  /// Disables every built-in control when true.
  final bool disabled;

  /// Sizing forwarded to the built-in [LdMarkdownToolbarButton] controls.
  final LdSize size;

  const LdMarkdownToolbar({
    super.key,
    required this.controller,
    this.leading = const <Widget>[],
    this.trailing = const <Widget>[],
    this.builder,
    this.disabled = false,
    this.size = LdSize.m,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final defaultContent = _buildDefaultContent(context);
        final customBuilder = builder;
        if (customBuilder == null) return defaultContent;
        return customBuilder(context, controller, defaultContent);
      },
    );
  }

  Widget _buildDefaultContent(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final formatState = controller.formatState;
    final platform = theme.platform;

    final inlineGroup = <Widget>[
      LdMarkdownToolbarButton(
        icon: LucideIcons.bold,
        label: 'Bold',
        shortcut: _shortcutHint(platform, key: 'B'),
        active: formatState.bold,
        disabled: disabled,
        size: size,
        onPressed: controller.toggleBold,
      ),
      LdMarkdownToolbarButton(
        icon: LucideIcons.italic,
        label: 'Italic',
        shortcut: _shortcutHint(platform, key: 'I'),
        active: formatState.italic,
        disabled: disabled,
        size: size,
        onPressed: controller.toggleItalic,
      ),
      LdMarkdownToolbarButton(
        icon: LucideIcons.strikethrough,
        label: 'Strikethrough',
        shortcut: _shortcutHint(platform, key: 'X', shift: true),
        active: formatState.strikethrough,
        disabled: disabled,
        size: size,
        onPressed: controller.toggleStrikethrough,
      ),
      LdMarkdownToolbarButton(
        icon: LucideIcons.code,
        label: 'Inline code',
        shortcut: _shortcutHint(platform, key: 'E'),
        active: formatState.inlineCode,
        disabled: disabled,
        size: size,
        onPressed: controller.toggleInlineCode,
      ),
      LdMarkdownToolbarButton(
        icon: LucideIcons.link,
        label: 'Link',
        shortcut: _shortcutHint(platform, key: 'K'),
        disabled: disabled,
        size: size,
        onPressed: () {
          openLinkInsertDialog(context, controller);
        },
      ),
    ];

    final blockGroup = <Widget>[
      _HeadingControl(
        controller: controller,
        disabled: disabled,
        size: size,
        active: formatState.hasHeading,
      ),
      LdMarkdownToolbarButton(
        icon: LucideIcons.list,
        label: 'Bullet list',
        shortcut: _shortcutHint(platform, key: '8', shift: true),
        active: formatState.bulletList,
        disabled: disabled,
        size: size,
        onPressed: controller.toggleBulletList,
      ),
      LdMarkdownToolbarButton(
        icon: LucideIcons.listOrdered,
        label: 'Ordered list',
        shortcut: _shortcutHint(platform, key: '7', shift: true),
        active: formatState.orderedList,
        disabled: disabled,
        size: size,
        onPressed: controller.toggleOrderedList,
      ),
      LdMarkdownToolbarButton(
        icon: LucideIcons.listTodo,
        label: 'Task list',
        shortcut: _shortcutHint(platform, key: '9', shift: true),
        active: formatState.taskList,
        disabled: disabled,
        size: size,
        onPressed: controller.toggleTaskList,
      ),
      LdMarkdownToolbarButton(
        icon: LucideIcons.textQuote,
        label: 'Blockquote',
        shortcut: _shortcutHint(platform, key: '.', shift: true),
        active: formatState.blockquote,
        disabled: disabled,
        size: size,
        onPressed: controller.toggleBlockquote,
      ),
      LdMarkdownToolbarButton(
        icon: LucideIcons.squareCode,
        label: 'Code block',
        active: formatState.codeBlock,
        disabled: disabled,
        size: size,
        onPressed: controller.toggleCodeBlock,
      ),
    ];

    final insertGroup = <Widget>[
      LdMarkdownToolbarButton(
        icon: LucideIcons.table,
        label: 'Table',
        disabled: disabled,
        size: size,
        onPressed: () {
          openTableInsertDialog(context, controller);
        },
      ),
      LdMarkdownToolbarButton(
        icon: LucideIcons.image,
        label: 'Image',
        disabled: disabled,
        size: size,
        onPressed: () {
          openImageInsertDialog(context, controller);
        },
      ),
      LdMarkdownToolbarButton(
        icon: LucideIcons.minus,
        label: 'Horizontal rule',
        disabled: disabled,
        size: size,
        onPressed: controller.insertHorizontalRule,
      ),
      LdMarkdownToolbarButton(
        icon: LucideIcons.superscript,
        label: 'Footnote',
        disabled: disabled,
        size: size,
        onPressed: () {
          openFootnoteInsertDialog(context, controller);
        },
      ),
    ];

    final groups = <Widget>[
      if (leading.isNotEmpty) _buildGroup(context, leading),
      _buildGroup(context, inlineGroup),
      _buildGroup(context, blockGroup),
      _buildGroup(context, insertGroup),
      if (trailing.isNotEmpty) _buildGroup(context, trailing),
    ];

    final children = <Widget>[];
    for (var i = 0; i < groups.length; i++) {
      if (i > 0) children.add(_ToolbarDivider(theme: theme));
      children.add(groups[i]);
    }

    return LdHorizontalScroll(
      layout: LdHorizontalScrollLayout.adaptive,
      initialPeek: false,
      children: children,
    );
  }

  Widget _buildGroup(BuildContext context, List<Widget> children) {
    final theme = LdTheme.of(context, listen: true);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: theme.paddingSize(size: LdSize.xs),
      children: children,
    );
  }
}

class _HeadingControl extends StatelessWidget {
  const _HeadingControl({
    required this.controller,
    required this.disabled,
    required this.size,
    required this.active,
  });

  final LdMarkdownEditingController controller;
  final bool disabled;
  final LdSize size;
  final bool active;

  void _selectHeading(BuildContext menuContext, int? level) {
    maybePopContextMenu(menuContext);
    controller.setHeading(level);
  }

  @override
  Widget build(BuildContext context) {
    return LdContextMenu(
      disabled: disabled,
      positionMode: LdContextPositionMode.relativeTrigger,
      zoomMode: LdContextZoomMode.never,
      scaleFromTrigger: false,
      placeAboveTrigger: true,
      preserveTextFieldFocus: true,
      menuProviders: (context) => [
        Provider<LdSurfaceInfo>.value(value: LdSurfaceInfo(isSurface: true)),
      ],
      builder: (context, isShuttle, open, isOpen, child) {
        return LdMarkdownToolbarButton(
          icon: LucideIcons.heading,
          label: 'Heading',
          active: active,
          disabled: disabled,
          size: size,
          onPressed: open,
        );
      },
      menuBuilder: (menuContext) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final theme = LdTheme.of(context, listen: true);
          final current = controller.formatState.heading;
          return SizedBox(
            key: const ValueKey<String>('ld-markdown-heading-menu'),
            width: 200,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _HeadingMenuItem(
                  label: 'Paragraph',
                  headingLevel: null,
                  isCurrent: current == LdMarkdownHeadingState.none,
                  shortcut: null,
                  theme: theme,
                  onSelected: () => _selectHeading(context, null),
                ),
                for (var level = 1; level <= 6; level++)
                  _HeadingMenuItem(
                    label: 'Headline $level',
                    headingLevel: level,
                    isCurrent: current.level == level,
                    shortcut: _shortcutHint(
                      theme.platform,
                      key: '$level',
                      alt: true,
                    ),
                    theme: theme,
                    onSelected: () => _selectHeading(context, level),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HeadingMenuItem extends StatelessWidget {
  const _HeadingMenuItem({
    required this.label,
    required this.headingLevel,
    required this.isCurrent,
    required this.shortcut,
    required this.theme,
    required this.onSelected,
  });

  final String label;
  final int? headingLevel;
  final bool isCurrent;
  final String? shortcut;
  final LdTheme theme;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final item = MergeSemantics(
      child: Semantics(
        selected: isCurrent,
        child: LdButton.ghost(
          onPressed: onSelected,
          active: isCurrent,
          noFocusOnTap: true,
          width: double.infinity,
          size: LdSize.s,
          borderRadius: BorderRadius.zero,
          child: Builder(
            builder: (context) {
              final baseStyle = DefaultTextStyle.of(context).style;
              final itemStyle =
                  ldMarkdownBlockTextStyle(
                    theme,
                    baseStyle,
                    headingLevel: headingLevel,
                  ).copyWith(
                    color: baseStyle.color,
                    // Keep rows compact while previewing the editor font size.
                    height: 1,
                  );
              return Row(
                mainAxisSize: MainAxisSize.max,
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: itemStyle,
                      textAlign: TextAlign.start,
                    ),
                  ),
                  if (isCurrent) const Icon(LucideIcons.check),
                ],
              );
            },
          ),
        ),
      ),
    );

    return LdTooltip(
      message: _tooltipLabel(label, shortcut),
      excludeFromSemantics: true,
      child: item,
    );
  }
}

class _ToolbarDivider extends StatelessWidget {
  const _ToolbarDivider({required this.theme});

  final LdTheme theme;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: theme.labelSize(LdSize.m) * 2,
      child: VerticalDivider(
        width: theme.borderWidth,
        thickness: theme.borderWidth,
        color: theme.border,
        indent: 0,
        endIndent: 0,
      ),
    );
  }
}
