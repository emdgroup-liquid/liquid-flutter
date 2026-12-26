import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Shared collapsible transcript section.
///
/// Follows the [LdAgentActivityGroup] pattern: the collapsed header has no
/// background, hover/pressed/focus tints the header text and icons with the
/// primary color, expanding reveals the body inside an animated surface card
/// with rounded corners and padding, and the chevron rotates smoothly.
class LdCollapsibleSection extends StatefulWidget {
  const LdCollapsibleSection({
    super.key,
    required this.title,
    required this.child,
    this.leading,
    this.trailing,
    this.initiallyExpanded = false,
    this.animateAppear = true,
    this.onExpandedChanged,
  });

  /// Header title.
  final String title;

  /// Body revealed below the header when expanded.
  final Widget child;

  /// Optional leading icon or indicator. Icons without an explicit color
  /// inherit the header interaction color.
  final Widget? leading;

  /// Optional widget placed between the title and the chevron (e.g. a badge).
  final Widget? trailing;

  /// When true, the body is visible on first mount.
  final bool initiallyExpanded;

  /// Whether the section reveals on mount. Pass false for restored content.
  final bool animateAppear;

  /// Called whenever the user expands or collapses the section.
  final ValueChanged<bool>? onExpandedChanged;

  @override
  State<LdCollapsibleSection> createState() => _LdCollapsibleSectionState();
}

class _LdCollapsibleSectionState extends State<LdCollapsibleSection> {
  late var _expanded = widget.initiallyExpanded;

  @override
  void didUpdateWidget(covariant LdCollapsibleSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initiallyExpanded != widget.initiallyExpanded &&
        widget.initiallyExpanded &&
        !_expanded) {
      _expanded = true;
    }
  }

  void _toggle() {
    setState(() => _expanded = !_expanded);
    widget.onExpandedChanged?.call(_expanded);
  }

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);

    return LdReveal.quick(
      revealed: true,
      initialRevealed: !widget.animateAppear,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: _expanded ? theme.paddingSize(size: LdSize.s) : 0,
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: _expanded ? theme.surface : theme.background,
            borderRadius: theme.radius(LdSize.s),
          ),
          padding: _expanded ? theme.pad(size: LdSize.s) : EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              LdTouchableSurface(
                onPressed: _toggle,
                active: _expanded,
                builder: (context, status, _) => _buildHeader(
                  theme,
                  status.hovering ? theme.primaryColor : theme.textMuted,
                ),
              ),
              LdReveal(
                revealed: _expanded,
                initialRevealed: _expanded,
                child: ldSpacerS,
              ),
              LdReveal(
                revealed: _expanded,
                initialRevealed: _expanded,
                child: widget.child,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(LdTheme theme, Color textColor) {
    final iconSize = theme.labelSize(LdSize.s);

    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.leading != null)
            IconTheme(
              data: IconThemeData(color: textColor, size: iconSize),
              child: widget.leading!,
            ),
          Flexible(
            child: LdText.l(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              color: textColor,
            ),
          ),
          if (widget.trailing != null) Flexible(child: widget.trailing!),
          AnimatedRotation(
            turns: _expanded ? 0.5 : 0,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            child: Icon(
              LucideIcons.chevronDown,
              size: iconSize,
              color: textColor,
            ),
          ),
        ],
      ).spaceS(),
    ).insetBottom();
  }
}
