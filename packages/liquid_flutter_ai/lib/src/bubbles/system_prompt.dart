import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/src/bubbles/collapsible_section.dart';
import 'package:liquid_flutter_ai/src/models/conversation_item.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Collapsed-by-default system prompt row.
class LdSystemPromptCard extends StatelessWidget {
  final LdSystemPromptItem item;

  /// When true, content is visible on first mount. Defaults to false.
  final bool initiallyExpanded;

  /// Whether the summary row reveals on mount. [LdConversation] enables it
  /// only for prompts inserted after the transcript was first shown.
  final bool animateAppear;

  const LdSystemPromptCard({
    super.key,
    required this.item,
    this.initiallyExpanded = false,
    this.animateAppear = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context);
    final rawTitle = item.title?.trim();
    final title = (rawTitle == null || rawTitle.isEmpty)
        ? 'System prompt'
        : rawTitle;
    final textStyle = ldBuildTextStyle(
      theme,
      LdTextType.paragraph,
      LdSize.s,
      color: theme.textMuted,
    );

    return LdCollapsibleSection(
      title: title,
      leading: Icon(LucideIcons.scrollText),
      initiallyExpanded: initiallyExpanded,
      animateAppear: animateAppear,
      child: SelectableText(item.content, style: textStyle),
    );
  }
}
