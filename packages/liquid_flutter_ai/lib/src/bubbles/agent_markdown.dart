import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/src/bubbles/stream_reveal.dart';
import 'package:liquid_flutter_ai/src/references/ld_reference_capture.dart';
import 'package:liquid_flutter_ai/src/references/ld_reference_chip.dart';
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

  /// Builds a widget for parsed references in [markdown].
  ///
  /// Defaults to [LdReferenceChip] when null.
  final Widget? Function(BuildContext context, LdReference reference)?
  referenceBuilder;

  /// Called when a rendered reference in [markdown] is tapped.
  final void Function(LdReference reference)? onReferenceTap;

  /// Called when a text selection in [markdown] is captured as a quoted-text
  /// reference.
  ///
  /// When set, the reply renders [LdReferenceCapture] instead of its own
  /// [SelectionArea].
  final ValueChanged<LdTextReference>? onAddReference;

  /// Message id embedded in references captured from this reply.
  ///
  /// Used when [onAddReference] is set; defaults to an empty id when omitted.
  final String? messageId;

  const LdAgentMarkdownReply({
    super.key,
    required this.markdown,
    this.isStreaming = false,
    this.animateAppear = true,
    this.referenceBuilder,
    this.onReferenceTap,
    this.onAddReference,
    this.messageId,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final animate = animateAppear || isStreaming;
    final content = LdMarkdown(
      data: markdown,
      parseReferences: true,
      referenceBuilder:
          referenceBuilder ??
          (context, reference) => LdReferenceChip(reference: reference),
      onReferenceTap: onReferenceTap,
    );
    final selectable = switch (onAddReference) {
      final onAdd? => LdReferenceCapture(
        messageId: messageId ?? '',
        onAddReference: onAdd,
        child: content,
      ),
      null => SelectionArea(child: content),
    };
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
              child: SizedBox(width: double.infinity, child: selectable),
            ).insetBottom(size: LdSize.s),
          ),
      ],
    );
  }
}
