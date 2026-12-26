import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/src/bubbles/collapsible_section.dart';
import 'package:liquid_flutter_ai/src/compaction/compaction_shared.dart';
import 'package:liquid_flutter_ai/src/models/conversation_item.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Collapsed-by-default transcript row for an [LdCompactionSummaryItem].
///
/// Uses [LdCollapsibleSection] so hover colors, card background and expansion
/// animations match the other collapsible transcript sections. While
/// [LdCompactionSummaryItem.complete] is false the header shows a loader and
/// progress caption; once complete it switches to the archive icon and warning
/// tag.
class LdCompactionSummaryRow extends StatelessWidget {
  const LdCompactionSummaryRow({
    super.key,
    required this.item,
    this.initiallyExpanded = false,
    this.animateAppear = true,
  });

  final LdCompactionSummaryItem item;

  /// When true, the summary content is visible on first mount.
  final bool initiallyExpanded;

  /// Whether the row reveals on mount. Pass false for seed content.
  final bool animateAppear;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context);
    final complete = item.complete;
    final iconSize = theme.labelSize(LdSize.s);
    final title =
        item.title ??
        (complete ? 'Conversation compacted' : 'Compacting conversation…');
    final pieces = item.pieceCount;
    final badge = pieces == null && item.tokenLabel == null
        ? null
        : compactionBadgeLabel(
            pieces: pieces ?? 0,
            tokenLabel: item.tokenLabel,
          );
    final textStyle = ldBuildTextStyle(
      theme,
      LdTextType.paragraph,
      LdSize.s,
      color: theme.textMuted,
    );

    return LdCollapsibleSection(
      title: title,
      leading: complete
          ? Icon(LucideIcons.archive)
          : SizedBox(
              width: iconSize,
              height: iconSize,
              child: Center(
                child: LdLoader(
                  size: iconSize,
                  speed: const Duration(seconds: 2),
                ),
              ),
            ),
      trailing: badge == null
          ? null
          : LdTag(
              size: LdSize.xs,
              color: complete ? theme.warning : null,
              child: Text(badge, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
      initiallyExpanded: initiallyExpanded,
      animateAppear: animateAppear,
      child: SelectableText(item.content, style: textStyle),
    );
  }
}
