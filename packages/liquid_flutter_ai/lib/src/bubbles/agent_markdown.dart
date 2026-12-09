import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/src/bubbles/stream_reveal.dart';
import 'package:liquid_flutter_md/liquid_flutter_md.dart';

/// Start-aligned agent reply rendered as markdown.
///
/// While [isStreaming] is true, content is wrapped in [LdStreamReveal] so
/// layout growth (any blocks inside) fades in at the bottom edge.
class LdAgentMarkdownReply extends StatelessWidget {
  final String markdown;
  final bool isStreaming;

  /// Whether content that is already present should reveal on mount.
  ///
  /// [LdConversation] sets this only for replies appended by a running turn;
  /// restored history renders immediately. Streaming content always reveals
  /// the first time it appears.
  final bool animateAppear;

  const LdAgentMarkdownReply({
    super.key,
    required this.markdown,
    this.isStreaming = false,
    this.animateAppear = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final animate = animateAppear || isStreaming;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LdReveal.quick(
          revealed: markdown.isEmpty,
          initialRevealed: markdown.isEmpty ? !animate : false,
          child: Row(
            children: [
              LdLoader(size: theme.labelSize(LdSize.s)),
              LdMute(child: LdText.l("Preparing response...")),
            ],
          ).spaceS(),
        ),
        if (markdown.isNotEmpty)
          LdReveal.quick(
            revealed: true,
            initialRevealed: !animate,
            child: LdStreamReveal(
              active: isStreaming,
              child: SizedBox(
                width: double.infinity,
                child: SelectionArea(child: LdMarkdown(data: markdown)),
              ),
            ).insetBottom(size: LdSize.s),
          ),
      ],
    );
  }
}
