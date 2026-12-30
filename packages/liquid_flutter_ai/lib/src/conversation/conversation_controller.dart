import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:liquid_flutter_ai/src/models/conversation_item.dart';

/// Events emitted by [LdConversationController] as the transcript changes.
sealed class LdConversationEvent {
  const LdConversationEvent();
}

/// A piece was appended to the end of a seeded transcript.
final class LdPieceAppended extends LdConversationEvent {
  final LdConversationItem item;

  const LdPieceAppended(this.item);
}

/// The active turn ended.
///
/// [cancelled] is true when the turn was stopped or interrupted by the host
/// (for example via the compose stop button or send-now) rather than completed
/// normally.
final class LdTurnFinished extends LdConversationEvent {
  const LdTurnFinished({this.cancelled = false});

  final bool cancelled;
}

/// Host-owned state for [LdConversation].
///
/// Replaces the transcript list and exposes append/turn transitions on a
/// broadcast [events] stream so widgets can bridge them to generic feedback
/// cues.
class LdConversationController extends ChangeNotifier {
  LdConversationController({List<LdConversationItem> items = const []})
    : _currentItems = List.unmodifiable(items),
      _seeded = items.isNotEmpty;

  List<LdConversationItem> _currentItems;

  final StreamController<LdConversationEvent> _events =
      StreamController<LdConversationEvent>.broadcast(sync: true);

  bool _seeded;
  bool _turnActive = false;
  bool _disposed = false;

  /// Broadcast event stream.
  Stream<LdConversationEvent> get events => _events.stream;

  /// Current transcript items (oldest first).
  List<LdConversationItem> get items => _currentItems;

  /// Whether a turn is currently active.
  bool get isTurnActive => _turnActive;

  /// Replaces the transcript.
  ///
  /// The first non-empty list after starting empty is the silent async-load
  /// seed. Once seeded, only append-only suffix growth emits
  /// [LdPieceAppended] for each appended item, including growth after a
  /// clear; prepends, reorders, swaps, and clears themselves emit nothing.
  void setItems(List<LdConversationItem> items) {
    if (_disposed) {
      return;
    }
    final previous = _currentItems;
    final next = List<LdConversationItem>.unmodifiable(items);
    if (_sameList(previous, next)) {
      return;
    }
    _currentItems = next;

    final appended = <LdConversationItem>[];
    if (!_seeded) {
      if (next.isNotEmpty) {
        _seeded = true;
      }
    } else if (next.length > previous.length) {
      var appendOnly = true;
      for (var i = 0; i < previous.length; i++) {
        if (previous[i].id != next[i].id) {
          appendOnly = false;
          break;
        }
      }
      if (appendOnly) {
        appended.addAll(next.skip(previous.length));
      }
    }

    for (final item in appended) {
      _events.add(LdPieceAppended(item));
    }
    notifyListeners();
  }

  /// Appends [item], applying the same seed rules as [setItems].
  void appendItem(LdConversationItem item) {
    setItems([..._currentItems, item]);
  }

  /// Marks the start of an agent turn.
  void beginTurn() {
    if (_disposed || _turnActive) {
      return;
    }
    _turnActive = true;
    notifyListeners();
  }

  /// Marks the active turn as finished and emits [LdTurnFinished] once.
  ///
  /// Pass `cancelled: true` when the host stopped or interrupted the turn;
  /// lifecycle cleanup and the event are identical, but widgets can suppress
  /// completion cues for cancelled turns.
  ///
  /// Calling this again while no turn is active is a no-op.
  void finishTurn({bool cancelled = false}) {
    if (_disposed || !_turnActive) {
      return;
    }
    _turnActive = false;
    _events.add(LdTurnFinished(cancelled: cancelled));
    notifyListeners();
  }

  static bool _sameList(
    List<LdConversationItem> a,
    List<LdConversationItem> b,
  ) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) {
        return false;
      }
    }
    return true;
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    unawaited(_events.close());
    super.dispose();
  }
}
