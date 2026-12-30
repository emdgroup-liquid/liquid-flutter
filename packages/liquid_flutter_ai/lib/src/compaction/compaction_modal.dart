import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/src/compaction/compaction_view.dart';
import 'package:liquid_flutter_ai/src/models/conversation_item.dart';
import 'package:material_ui/material_ui.dart';

const _kCompactionDialogSize = Size(520, 560);

/// Shows the conversation compaction modal over [stream].
///
/// The stream emits conversation snapshots containing the summary piece as an
/// [LdCompactionSummaryItem]. Its `content` is rendered into the summary card
/// as it arrives; once an emitted item has `complete: true`, the modal waits
/// for the animation to finish and closes itself.
///
/// [items] are the conversation pieces rendered as falling into the press. If
/// omitted, the non-summary items from the stream's first emission are used.
///
/// [barrierDismissible] controls whether tapping the barrier dismisses the
/// modal, and [useRootNavigator] selects the navigator used to present it.
///
/// Returns `true` when the compaction animation finished and closed itself, or
/// `false` when the user dismissed the modal early or the stream failed or
/// closed without a completed summary. A dismissed modal does not cancel
/// [stream] — hosts can keep updating their transcript independently.
///
/// ```dart
/// final completed = await showLdCompaction(
///   context,
///   summaryStream, // Stream<List<LdConversationItem>>
///   items: oldItems,
/// );
/// ```
Future<bool> showLdCompaction(
  BuildContext context,
  Stream<List<LdConversationItem>> stream, {
  List<LdConversationItem> items = const [],
  bool barrierDismissible = true,
  bool useRootNavigator = true,
}) async {
  var poppedByCompletion = false;
  void finish(BuildContext modalContext, bool completed) {
    if (poppedByCompletion) return;
    poppedByCompletion = true;
    if (!modalContext.mounted) return;
    final route = ModalRoute.of(modalContext);
    if (route == null || !route.isCurrent) return;
    Navigator.of(modalContext).pop(completed);
  }

  final result = await LdModalRoute<bool>(
    context: context,
    modalTypeMode: LdModalTypeMode.auto,
    fixedDialogSize: _kCompactionDialogSize,
    barrierDismissible: barrierDismissible,
    pageBuilder: (modalContext) => LdCompactionView(
      stream: stream,
      items: items,
      onCompleted: () => finish(modalContext, true),
      onFailed: () => finish(modalContext, false),
    ),
  ).show(context, useRootNavigator: useRootNavigator);
  return result ?? false;
}
