import 'package:flutter/foundation.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/src/models/compose_attachment.dart';
import 'package:liquid_flutter_ai/src/models/outgoing.dart';

enum LdToolCallStatus { pending, running, done, error }

enum LdApprovalStatus { pending, approved, denied }

/// Flat transcript item. Apps own ordering (oldest → newest).
@immutable
sealed class LdConversationItem {
  final String id;

  const LdConversationItem({required this.id});
}

final class LdSystemPromptItem extends LdConversationItem {
  final String content;

  /// Optional short label shown in the collapsed header.
  /// Defaults to "System prompt" in [LdSystemPromptCard].
  final String? title;

  const LdSystemPromptItem({
    required super.id,
    required this.content,
    this.title,
  });
}

/// Summary produced by compacting older parts of a conversation.
///
/// Hosts can append this item to the transcript and emit it (in a list) on the
/// stream passed to `showLdCompaction`. While [complete] is false, [content]
/// is treated as the partial summary text; the compaction modal shows progress
/// and updates the summary card as new chunks arrive. Once [complete] is true,
/// the modal finishes and closes itself.
final class LdCompactionSummaryItem extends LdConversationItem {
  static const _unset = Object();

  /// Summary text (partial while [complete] is false).
  final String content;

  /// Whether the compaction and summary generation have finished.
  final bool complete;

  /// Number of conversation pieces that were compacted into this summary.
  final int? pieceCount;

  /// Optional token badge label, e.g. `12.4k › 2.1k tokens`.
  final String? tokenLabel;

  /// Optional title overriding the default progress / completed captions.
  ///
  /// Defaults to "Compacting conversation…" while in progress and
  /// "Conversation compacted" when [complete] is true.
  final String? title;

  const LdCompactionSummaryItem({
    required super.id,
    this.content = '',
    this.complete = false,
    this.pieceCount,
    this.tokenLabel,
    this.title,
  });

  LdCompactionSummaryItem copyWith({
    String? content,
    bool? complete,
    Object? pieceCount = _unset,
    Object? tokenLabel = _unset,
    Object? title = _unset,
  }) {
    return LdCompactionSummaryItem(
      id: id,
      content: content ?? this.content,
      complete: complete ?? this.complete,
      pieceCount: identical(pieceCount, _unset)
          ? this.pieceCount
          : pieceCount as int?,
      tokenLabel: identical(tokenLabel, _unset)
          ? this.tokenLabel
          : tokenLabel as String?,
      title: identical(title, _unset) ? this.title : title as String?,
    );
  }
}

final class LdUserMessageItem extends LdConversationItem {
  static const _unset = Object();

  final String text;
  final List<LdComposeAttachment> attachments;
  final LdMessageDelivery delivery;
  final LdException? deliveryError;

  const LdUserMessageItem({
    required super.id,
    required this.text,
    this.attachments = const [],
    this.delivery = LdMessageDelivery.sent,
    this.deliveryError,
  });

  LdUserMessageItem copyWith({
    String? text,
    List<LdComposeAttachment>? attachments,
    LdMessageDelivery? delivery,
    Object? deliveryError = _unset,
  }) {
    return LdUserMessageItem(
      id: id,
      text: text ?? this.text,
      attachments: attachments ?? this.attachments,
      delivery: delivery ?? this.delivery,
      deliveryError: identical(deliveryError, _unset)
          ? this.deliveryError
          : deliveryError as LdException?,
    );
  }
}

final class LdAgentMarkdownItem extends LdConversationItem {
  final String markdown;
  final bool isStreaming;

  const LdAgentMarkdownItem({
    required super.id,
    required this.markdown,
    this.isStreaming = false,
  });
}

final class LdToolCallItem extends LdConversationItem {
  final String name;
  final String toolCallId;
  final LdToolCallStatus status;
  final String? argsPreview;
  final String? resultPreview;

  /// Full tool arguments for the detail modal (may exceed [argsPreview]).
  final String? args;

  /// Full tool result for the detail modal (may exceed [resultPreview]).
  final String? result;

  const LdToolCallItem({
    required super.id,
    required this.name,
    required this.toolCallId,
    this.status = LdToolCallStatus.pending,
    this.argsPreview,
    this.resultPreview,
    this.args,
    this.result,
  });
}

final class LdApprovalItem extends LdConversationItem {
  final String title;
  final String? description;
  final String? toolCallId;
  final String? toolName;
  final Object? arguments;

  /// Optional JSON Schema for the tool input (map or JSON string).
  final Object? inputSchema;
  final LdApprovalStatus status;

  const LdApprovalItem({
    required super.id,
    required this.title,
    this.description,
    this.toolCallId,
    this.toolName,
    this.arguments,
    this.inputSchema,
    this.status = LdApprovalStatus.pending,
  });
}

final class LdReasoningItem extends LdConversationItem {
  final String content;
  final Duration? duration;
  final bool isStreaming;

  const LdReasoningItem({
    required super.id,
    required this.content,
    this.duration,
    this.isStreaming = false,
  });
}

/// Visible provider / runner failure. Never looks like a successful reply.
final class LdTurnErrorItem extends LdConversationItem {
  final String message;
  final String? code;

  const LdTurnErrorItem({required super.id, required this.message, this.code});
}

/// Inline GenUI surface placed at the transcript position where the surface
/// was last created or updated. Apps render it via their [LdConversation]
/// `itemBuilder` (the surface widget needs the surface manager).
final class LdGenuiSurfaceItem extends LdConversationItem {
  final String surfaceId;

  const LdGenuiSurfaceItem({required super.id, required this.surfaceId});
}

/// Whether [item] is tool/reasoning noise that can collapse into an activity group.
bool ldIsAgentActivityItem(LdConversationItem item) {
  return switch (item) {
    LdToolCallItem() => true,
    LdReasoningItem() => true,
    LdApprovalItem(:final status) => status == LdApprovalStatus.approved,
    _ => false,
  };
}

/// Pending approvals must stay visible and actionable.
bool ldIsPendingApproval(LdConversationItem item) {
  return item is LdApprovalItem && item.status == LdApprovalStatus.pending;
}
