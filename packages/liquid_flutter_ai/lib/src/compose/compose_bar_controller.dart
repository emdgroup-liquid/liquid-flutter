import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:liquid_flutter_ai/src/models/compose_attachment.dart';
import 'package:liquid_flutter_ai/src/models/outgoing.dart';

/// Events emitted by [LdComposeBarController] when a send or stop is requested.
sealed class LdComposeBarEvent {
  const LdComposeBarEvent();
}

/// A send was requested for the current draft.
final class SendRequested extends LdComposeBarEvent {
  final String text;
  final List<LdComposeAttachment> attachments;
  final LdSendIntent intent;

  const SendRequested({
    required this.text,
    required this.attachments,
    required this.intent,
  });
}

/// The running turn was asked to stop.
final class StopRequested extends LdComposeBarEvent {
  const StopRequested();
}

/// Host-owned state for [LdComposeBar].
///
/// Owns the draft text controller, focus node, attachments, busy flag, and
/// optional send/stop callbacks. State changes notify listeners; send and stop
/// requests also emit typed events on [events].
class LdComposeBarController extends ChangeNotifier {
  LdComposeBarController({
    TextEditingController? textController,
    FocusNode? focusNode,
    List<LdComposeAttachment> attachments = const [],
    bool isBusy = false,
    this.onSend,
    this.onStop,
  }) : _ownsTextController = textController == null,
       _textController = textController ?? TextEditingController(),
       _ownsFocusNode = focusNode == null,
       _focusNode = focusNode ?? FocusNode(),
       _attachments = List.unmodifiable(attachments),
       _isBusy = isBusy {
    _textController.addListener(_handleTextChanged);
    _focusNode.addListener(_handleFocusChanged);
  }

  /// Sends the current draft. While busy, this steers the running agent: the
  /// message is queued for the next turn instead of interrupting it.
  ValueChanged<String>? onSend;

  /// Stops the running turn. Enables the busy-state stop button and the
  /// hold-to-stop option on the send button.
  VoidCallback? onStop;

  final bool _ownsTextController;
  final bool _ownsFocusNode;
  final TextEditingController _textController;
  final FocusNode _focusNode;

  final StreamController<LdComposeBarEvent> _events =
      StreamController<LdComposeBarEvent>.broadcast(sync: true);

  List<LdComposeAttachment> _attachments;
  bool _isBusy;
  bool _disposed = false;
  bool _dispatchingSend = false;
  bool _sendHandled = false;
  SendRequested? _activeSend;

  /// Broadcast event stream.
  Stream<LdComposeBarEvent> get events => _events.stream;

  /// The underlying text editing controller (owned when not injected).
  TextEditingController get textController => _textController;

  /// The underlying focus node (owned when not injected).
  FocusNode get focusNode => _focusNode;

  /// Current draft text.
  String get text => _textController.text;

  set text(String value) => setText(value);

  /// Replaces the draft text.
  void setText(String value) {
    if (_disposed || _textController.text == value) {
      return;
    }
    _textController.text = value;
  }

  /// Clears the draft text.
  void clearText() {
    if (_disposed || _textController.text.isEmpty) {
      return;
    }
    _textController.clear();
  }

  /// Whether the input currently has focus.
  bool get hasFocus => _focusNode.hasFocus;

  /// Requests focus for the input.
  void requestFocus() {
    if (_disposed) {
      return;
    }
    _focusNode.requestFocus();
  }

  /// Removes focus from the input.
  void unfocus() {
    if (_disposed) {
      return;
    }
    _focusNode.unfocus();
  }

  /// Updates focus to [focused].
  void setFocus(bool focused) {
    if (focused) {
      requestFocus();
    } else {
      unfocus();
    }
  }

  /// Current draft attachments.
  List<LdComposeAttachment> get attachments => _attachments;

  set attachments(List<LdComposeAttachment> value) => setAttachments(value);

  /// Replaces the draft attachments.
  void setAttachments(List<LdComposeAttachment> attachments) {
    if (_disposed) {
      return;
    }
    final next = List<LdComposeAttachment>.unmodifiable(attachments);
    if (_sameAttachments(_attachments, next)) {
      return;
    }
    _attachments = next;
    notifyListeners();
  }

  /// Appends an attachment and notifies listeners.
  void addAttachment(LdComposeAttachment attachment) {
    if (_disposed) {
      return;
    }
    _attachments = List.unmodifiable([..._attachments, attachment]);
    notifyListeners();
  }

  /// Removes the attachment with [attachmentId] and notifies listeners.
  void removeAttachment(String attachmentId) {
    if (_disposed) {
      return;
    }
    final next = [
      for (final attachment in _attachments)
        if (attachment.id != attachmentId) attachment,
    ];
    if (next.length == _attachments.length) {
      return;
    }
    _attachments = List.unmodifiable(next);
    notifyListeners();
  }

  /// Clears all draft attachments.
  void clearAttachments() {
    if (_disposed || _attachments.isEmpty) {
      return;
    }
    _attachments = const [];
    notifyListeners();
  }

  /// Whether the agent is currently running.
  bool get isBusy => _isBusy;

  set isBusy(bool value) => setBusy(value);

  /// Updates the busy state.
  void setBusy(bool value) {
    if (_disposed || _isBusy == value) {
      return;
    }
    _isBusy = value;
    notifyListeners();
  }

  /// Whether the draft has sendable content.
  bool get hasContent =>
      _textController.text.trim().isNotEmpty || _attachments.isNotEmpty;

  /// Requests a send of the current draft.
  ///
  /// [LdSendIntent.sendNow] interrupts the running turn silently (calling
  /// [onStop] without emitting [StopRequested]) before sending. Normal sends
  /// do not emit a stop request.
  ///
  /// [onSend] is the fallback dispatch path: if a listener claims the emitted
  /// [SendRequested] event with [markSendHandled] (as [LdComposeBar] does when
  /// an `LdOutgoingScope` owns delivery), [onSend] is not called.
  void send([LdSendIntent intent = LdSendIntent.steer]) {
    if (_disposed || !hasContent) {
      return;
    }
    if (intent == LdSendIntent.sendNow) {
      onStop?.call();
    }
    final draft = _textController.text;
    final event = SendRequested(
      text: draft,
      attachments: List.unmodifiable(_attachments),
      intent: intent,
    );
    _activeSend = event;
    _dispatchingSend = true;
    _sendHandled = false;
    try {
      _events.add(event);
    } finally {
      _dispatchingSend = false;
      _activeSend = null;
    }
    if (!_sendHandled && !_disposed) {
      onSend?.call(draft);
    }
  }

  /// Marks the active [SendRequested] event as handled by another dispatcher
  /// (for example a mounted [LdComposeBar] with an `LdOutgoingScope`) so
  /// [send] does not also invoke [onSend].
  ///
  /// Calls with an event that is not currently being dispatched are ignored.
  void markSendHandled(SendRequested event) {
    if (_dispatchingSend && identical(event, _activeSend)) {
      _sendHandled = true;
    }
  }

  /// Alias for [send].
  void requestSend([LdSendIntent intent = LdSendIntent.steer]) => send(intent);

  /// Requests stopping the running turn.
  ///
  /// Emits [StopRequested] and invokes [onStop].
  void requestStop() {
    if (_disposed) {
      return;
    }
    _events.add(const StopRequested());
    onStop?.call();
  }

  void _handleTextChanged() {
    if (_disposed) {
      return;
    }
    notifyListeners();
  }

  void _handleFocusChanged() {
    if (_disposed) {
      return;
    }
    notifyListeners();
  }

  static bool _sameAttachments(
    List<LdComposeAttachment> a,
    List<LdComposeAttachment> b,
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
    _textController.removeListener(_handleTextChanged);
    _focusNode.removeListener(_handleFocusChanged);
    if (_ownsTextController) {
      _textController.dispose();
    }
    if (_ownsFocusNode) {
      _focusNode.dispose();
    }
    unawaited(_events.close());
    super.dispose();
  }
}
