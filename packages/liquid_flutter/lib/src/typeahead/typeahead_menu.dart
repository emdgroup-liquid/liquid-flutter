import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

/// Flattens [groups] into their Suggestions in display order.
List<LdTypeaheadSuggestion> ldFlattenTypeaheadSuggestions(
  Iterable<LdTypeaheadSuggestionGroup> groups,
) {
  return [
    for (final group in groups) ...group.suggestions,
  ];
}

/// The rich Suggestion Menu for a Typeahead.
///
/// Renders titled [LdTypeaheadSuggestionGroup]s with optional hint headers and
/// rich [LdTypeaheadSuggestion] rows inside the shared [LdSuggestionMenu]
/// surface. Each Suggestion supports a leading widget, title, subtitle,
/// trailing widget (such as a badge), and a custom row builder. The highlighted
/// Suggestion is scrolled into view whenever [highlightedIndex] changes.
/// Optional loading and inline error rows (with retry) support async sources
/// while keeping Suggestions usable.
class LdTypeaheadMenu extends StatefulWidget {
  /// Maximum height of the compact keyboard-anchored Suggestion card.
  ///
  /// Sized to show about four Suggestion rows before scrolling.
  static const double keyboardMaxHeight = 240;

  const LdTypeaheadMenu({
    super.key,
    required this.groups,
    required this.highlightedIndex,
    required this.onSuggestionAccepted,
    this.onClose,
    this.onSuggestionHighlighted,
    this.isLoading = false,
    this.errorMessage,
    this.onRetry,
    this.loadingLabel,
    this.retryLabel,
    this.hintHeader,
    this.maxHeight = LdSuggestionMenu.defaultMaxHeight,
    this.padding = EdgeInsets.zero,
  });

  /// Groups to render, in order.
  final List<LdTypeaheadSuggestionGroup> groups;

  /// Flat index of the highlighted Suggestion across [groups].
  final int highlightedIndex;

  /// Called when a Suggestion is tapped, activated, or accepted.
  final ValueChanged<LdTypeaheadSuggestion> onSuggestionAccepted;

  /// Called when the user requests closing the menu via semantics.
  final VoidCallback? onClose;

  /// Called when the pointer hovers a Suggestion.
  final ValueChanged<int>? onSuggestionHighlighted;

  /// Whether an async Suggestion request is pending.
  ///
  /// Shows a loading indicator while any stale or matching Suggestions remain
  /// visible and usable.
  final bool isLoading;

  /// Inline error message shown when an async Suggestion request failed.
  final String? errorMessage;

  /// Called when the inline error's retry action is pressed.
  final VoidCallback? onRetry;

  /// Optional label of the loading indicator row.
  ///
  /// Defaults to the localized loading suggestions text from
  /// [LiquidLocalizations].
  final String? loadingLabel;

  /// Optional label of the inline error retry action.
  ///
  /// Defaults to the localized retry action from [LiquidLocalizations].
  final String? retryLabel;

  /// Optional hint header rendered above the menu content, for example
  /// `Tagging friends...` on the keyboard-anchored card.
  final String? hintHeader;

  /// Maximum menu height.
  final double maxHeight;

  /// Padding around the menu content.
  final EdgeInsetsGeometry padding;

  @override
  State<LdTypeaheadMenu> createState() => _LdTypeaheadMenuState();
}

class _LdTypeaheadMenuState extends State<LdTypeaheadMenu> {
  final Map<int, GlobalKey> _rowKeys = {};
  int _previousHighlightedIndex = 0;

  @override
  void initState() {
    super.initState();
    _previousHighlightedIndex = widget.highlightedIndex;
  }

  @override
  void didUpdateWidget(covariant LdTypeaheadMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previous = _previousHighlightedIndex;
    _previousHighlightedIndex = widget.highlightedIndex;
    if (previous != widget.highlightedIndex || oldWidget.groups != widget.groups) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _ensureHighlightedVisible(
          movingForward: widget.highlightedIndex >= previous,
        );
      });
    }
  }

  GlobalKey _rowKey(int index) => _rowKeys.putIfAbsent(index, GlobalKey.new);

  void _ensureHighlightedVisible({required bool movingForward}) {
    final context = _rowKeys[widget.highlightedIndex]?.currentContext;
    if (context == null) return;
    Scrollable.ensureVisible(
      context,
      duration: Duration.zero,
      alignmentPolicy: movingForward
          ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
          : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalSuggestions = ldFlattenTypeaheadSuggestions(widget.groups).length;
    // Drop stale keys when the suggestion list shrinks.
    _rowKeys.removeWhere((index, _) => index >= totalSuggestions);

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Suggestions',
      hint: 'Use arrow keys to navigate, Enter to accept, Escape to close',
      onDismiss: widget.onClose,
      customSemanticsActions: widget.onClose == null
          ? null
          : {
              const CustomSemanticsAction(label: 'Close suggestions'):
                  widget.onClose!,
            },
      child: LdSuggestionMenu(
        maxHeight: widget.maxHeight,
        padding: widget.padding,
        header: widget.hintHeader == null
            ? null
            : _KeyboardHintHeader(hint: widget.hintHeader!),
        child: SingleChildScrollView(
          primary: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _buildGroupChildren(context),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildGroupChildren(BuildContext context) {
    final children = <Widget>[];
    final theme = LdTheme.of(context, listen: true);
    final localizations = LiquidLocalizations.of(context);
    final loadingLabel = widget.loadingLabel ?? localizations.loadingSuggestions;
    final retryLabel = widget.retryLabel ?? localizations.retry;
    if (widget.errorMessage != null) {
      children.add(
        _StatusRow(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: LdText.ps(
                  widget.errorMessage!,
                  color: theme.errorColor,
                ),
              ),
              if (widget.onRetry != null) ...[
                ldHSpacerM,
                LdButton.vague(
                  size: LdSize.s,
                  noFocusOnTap: true,
                  onPressed: () => widget.onRetry!(),
                  child: Text(retryLabel),
                ),
              ],
            ],
          ),
        ),
      );
    }
    if (widget.isLoading) {
      children.add(
        _StatusRow(
          liveRegion: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const LdLoader(size: 16, neutral: true),
              ldHSpacerM,
              Expanded(
                child: LdText.ps(
                  loadingLabel,
                  color: theme.textMuted,
                ),
              ),
            ],
          ),
        ),
      );
    }
    var flatIndex = 0;
    for (var groupIndex = 0; groupIndex < widget.groups.length; groupIndex++) {
      final group = widget.groups[groupIndex];
      final groupChildren = <Widget>[
        ExcludeSemantics(child: _GroupHeader(group: group)),
      ];
      for (final suggestion in group.suggestions) {
        final index = flatIndex++;
        final isHighlighted = index == widget.highlightedIndex;
        groupChildren.add(
          KeyedSubtree(
            key: _rowKey(index),
            child: _SuggestionRow(
              suggestion: suggestion,
              isHighlighted: isHighlighted,
              onAccept: () => widget.onSuggestionAccepted(suggestion),
              onHighlighted: widget.onSuggestionHighlighted == null
                  ? null
                  : () => widget.onSuggestionHighlighted!(index),
            ),
          ),
        );
      }
      children.add(
        Semantics(
          container: true,
          explicitChildNodes: true,
          header: true,
          label: group.title,
          hint: group.hint,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: groupChildren,
          ),
        ),
      );
    }
    return children;
  }
}

class _KeyboardHintHeader extends StatelessWidget {
  const _KeyboardHintHeader({required this.hint});

  final String hint;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final horizontal = theme.paddingSize(size: LdSize.m);
    final vertical = theme.paddingSize(size: LdSize.s);
    return Container(
      key: const ValueKey('typeaheadKeyboardHintHeader'),
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        horizontal,
        vertical,
        horizontal,
        vertical,
      ),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: theme.border, width: theme.borderWidth),
        ),
      ),
      child: LdText.ls(
        hint,
        color: theme.textMuted,
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.child,
    this.liveRegion = false,
  });

  final Widget child;
  final bool liveRegion;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Semantics(
      container: true,
      liveRegion: liveRegion,
      child: Padding(
        padding: theme.balPad(LdSize.m),
        child: child,
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.group});

  final LdTypeaheadSuggestionGroup group;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final padding = theme.paddingSize(size: LdSize.m);
    final hint = group.hint;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        padding,
        theme.paddingSize(size: LdSize.s) / 2,
        padding,
        theme.paddingSize(size: LdSize.xs) / 2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          LdText.ls(
            group.title,
            color: theme.textMuted,
          ),
          if (hint != null) ...[
            ldSpacerXS,
            LdText.ps(
              hint,
              color: theme.textMuted,
            ),
          ],
        ],
      ),
    );
  }
}

class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({
    required this.suggestion,
    required this.isHighlighted,
    required this.onAccept,
    this.onHighlighted,
  });

  final LdTypeaheadSuggestion suggestion;
  final bool isHighlighted;
  final VoidCallback onAccept;
  final VoidCallback? onHighlighted;

  String get _semanticsLabel {
    final subtitle = suggestion.subtitle;
    return subtitle == null ? suggestion.title : '${suggestion.title}, $subtitle';
  }

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Semantics(
      container: true,
      button: true,
      selected: isHighlighted,
      liveRegion: isHighlighted,
      label: _semanticsLabel,
      hint: 'Press Enter to accept, Escape to close',
      onTap: onAccept,
      child: ExcludeSemantics(
        child: ExcludeFocus(
          child: LdTouchableSurface(
            noFocusOnTap: true,
            active: isHighlighted,
            onPressed: onAccept,
            onHover: (hovering) {
              if (hovering) onHighlighted?.call();
            },
            builder: (context, status, _) {
              final colors = neutralGhostColor(theme, status);
              final rowContent = suggestion.rowBuilder?.call(
                    context,
                    suggestion,
                    isHighlighted,
                  ) ??
                  _buildDefaultContent(theme, colors);
              return Container(
                color: colors.surface,
                padding: theme.balPad(LdSize.m),
                child: rowContent,
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildDefaultContent(LdTheme theme, LdColorBundle colors) {
    final leading = suggestion.leading;
    final trailing = suggestion.trailing;
    final subtitle = suggestion.subtitle;
    final iconTheme = IconThemeData(
      color: colors.icon,
      size: theme.labelSize(LdSize.l),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (leading != null) ...[
          IconTheme(data: iconTheme, child: leading),
          ldSpacerM,
        ],
        Flexible(
          fit: FlexFit.tight,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              LdText.l(
                suggestion.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                color: colors.text,
              ),
              if (subtitle != null)
                LdText.ps(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  lineHeight: 1.5,
                  color: theme.textMuted,
                ),
            ],
          ),
        ),
        if (trailing != null) ...[
          ldSpacerM,
          IconTheme(data: iconTheme, child: trailing),
        ],
      ],
    );
  }
}
