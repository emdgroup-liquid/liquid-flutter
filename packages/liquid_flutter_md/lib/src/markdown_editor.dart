import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_md/src/markdown_editing_controller.dart';
import 'package:liquid_flutter_md/src/markdown_insert_dialogs.dart';
import 'package:liquid_flutter_md/src/markdown_platform.dart';
import 'package:liquid_flutter_md/src/markdown_toolbar.dart';
import 'package:liquid_flutter_md/src/markdown_typeahead.dart';
import 'package:provider/provider.dart';

int? _headingLevelForKey(LogicalKeyboardKey key) => switch (key) {
  LogicalKeyboardKey.digit1 || LogicalKeyboardKey.numpad1 => 1,
  LogicalKeyboardKey.digit2 || LogicalKeyboardKey.numpad2 => 2,
  LogicalKeyboardKey.digit3 || LogicalKeyboardKey.numpad3 => 3,
  LogicalKeyboardKey.digit4 || LogicalKeyboardKey.numpad4 => 4,
  LogicalKeyboardKey.digit5 || LogicalKeyboardKey.numpad5 => 5,
  LogicalKeyboardKey.digit6 || LogicalKeyboardKey.numpad6 => 6,
  _ => null,
};

/// A live WYSIWYG markdown editor in the style of Typora / Obsidian.
///
/// Renders markdown inline as the user types using a [TextField] with
/// [StrutStyle.forceStrutHeight] set to `false`, which allows [WidgetSpan]s
/// (tables, images, HR, blockquote bars, etc.) to size correctly inside
/// [EditableText].
///
/// ## Usage
/// ```dart
/// LdMarkdownEditor(
///   controller: LdMarkdownEditingController(text: '# Hello\n\nWorld'),
///   onLinkTap: (url, title) => launchUrl(Uri.parse(url)),
/// )
/// ```
class LdMarkdownEditor extends StatefulWidget {
  /// The controller that owns the text and drives the WYSIWYG rendering.
  /// If null, an internal controller is created.
  final LdMarkdownEditingController? controller;

  /// Initial text (used only when [controller] is null).
  final String? initialValue;

  /// Called when the text changes.
  final ValueChanged<String>? onChanged;

  /// Called when the user submits the field (e.g. presses the action key on
  /// the keyboard). Only fired when [textInputAction] is set to an action
  /// that triggers submission (e.g. [TextInputAction.done]).
  final ValueChanged<String>? onSubmitted;

  /// Called when the user taps a link.
  final void Function(String url, String title)? onLinkTap;

  /// Called when the user taps a hashtag (e.g. `#flutter`).
  /// `tag` is the text without the `#` prefix.
  final void Function(String tag)? onHashtagTap;

  /// Resolves images; return null to fall back to [Image.network].
  final Widget? Function(String src, String alt)? imageBuilder;

  /// Minimum number of lines to show.
  final int? minLines;

  /// Maximum number of lines before the editor scrolls.
  final int? maxLines;

  /// Hint text shown when the editor is empty.
  final String? hintText;

  /// Focus node.
  final FocusNode? focusNode;

  /// Whether the field is disabled.
  ///
  /// A disabled field does not respond to user input. Defaults to `false`.
  final bool disabled;

  /// Whether the field should be focused automatically when the widget is
  /// inserted into the tree. Defaults to `false`.
  final bool autofocus;

  /// The type of action button to show on the soft keyboard.
  ///
  /// Defaults to [TextInputAction.newline], which inserts a newline on press
  /// and is appropriate for a multiline markdown editor.
  final TextInputAction textInputAction;

  /// Optional input formatters applied to every text change.
  final List<TextInputFormatter>? inputFormatters;

  /// Whether to enable autocorrect. Defaults to `false` to avoid mangling
  /// markdown syntax such as `**bold**` or backtick code spans.
  final bool autocorrect;

  /// Whether to show input suggestions (e.g. mobile keyboard autocomplete).
  /// Defaults to `true`.
  final bool enableSuggestions;

  /// Whether this field should expand to fill its parent.
  ///
  /// When `true`, [maxLines] must be `null` (unbounded). Defaults to `false`.
  final bool expands;

  /// Whether horizontal swipes on mobile indent (swipe right) or unindent
  /// (swipe left) the current line or selection. Defaults to `true`.
  final bool enableSwipeToIndent;

  /// Optional undo history controller forwarded to the underlying text field.
  ///
  /// Hosts can use it to wire undo/redo UI and to observe the editor's undo
  /// stack. When null the text field manages its own undo history.
  final UndoHistoryController? undoController;

  /// Whether to show the formatting toolbar for the editor field.
  ///
  /// When enabled, the field is paired with [LdMarkdownToolbar] content: on
  /// desktop it is a top-pinned wrapping [LdRawAppBar] inside the editor; on
  /// mobile it is a bottom bar in a viewport overlay that scrolls horizontally
  /// and stays above the soft keyboard, even inside a scrolling page.
  /// Defaults to `false`, leaving the editor unchanged.
  final bool toolbar;

  /// Custom widgets rendered before the built-in toolbar groups.
  final List<Widget> toolbarLeading;

  /// Custom widgets rendered after the built-in toolbar groups.
  final List<Widget> toolbarTrailing;

  /// Optional builder that can wrap or replace the generated toolbar content.
  final LdMarkdownToolbarBuilder? toolbarBuilder;

  /// Opt-in inline Typeahead Triggers (for example `@` mentions).
  ///
  /// When omitted the editor keeps any Triggers configured on its controller
  /// (or none for a managed controller). Typing a Trigger opens the shared
  /// caret-anchored Suggestion Menu; accepting inserts formatted text plus a
  /// trailing space into the canonical Markdown source.
  final List<LdTypeaheadTrigger>? triggers;

  /// Optional opt-in hook that renders Trigger Tokens as inline chips.
  ///
  /// When omitted the editor keeps any chip builder configured on its
  /// controller. Return `null` from the builder to keep the default styled
  /// span for a Token.
  final LdQueryChipBuilder? chipBuilder;

  /// Optional label override for the async loading indicator row.
  ///
  /// Defaults to the localized loading suggestions text from
  /// [LiquidLocalizations].
  final String? loadingLabel;

  /// Optional label override for the async error retry action.
  ///
  /// Defaults to the localized retry action from [LiquidLocalizations].
  final String? retryLabel;

  /// Optional inline error message override for failed async Suggestions.
  ///
  /// Defaults to the localized failure message from [LiquidLocalizations].
  final String? errorMessage;

  const LdMarkdownEditor({
    super.key,
    this.controller,
    this.initialValue,
    this.onChanged,
    this.onSubmitted,
    this.onLinkTap,
    this.onHashtagTap,
    this.imageBuilder,
    this.minLines,
    this.maxLines,
    this.hintText,
    this.focusNode,
    this.disabled = false,
    this.autofocus = false,
    this.textInputAction = TextInputAction.newline,
    this.inputFormatters,
    this.autocorrect = false,
    this.enableSuggestions = true,
    this.expands = false,
    this.enableSwipeToIndent = true,
    this.undoController,
    this.toolbar = false,
    this.toolbarLeading = const <Widget>[],
    this.toolbarTrailing = const <Widget>[],
    this.toolbarBuilder,
    this.triggers,
    this.chipBuilder,
    this.loadingLabel,
    this.retryLabel,
    this.errorMessage,
  });

  @override
  State<LdMarkdownEditor> createState() => _LdMarkdownEditorState();
}

class _MarkdownControllerCallbacks {
  const _MarkdownControllerCallbacks({
    required this.onLinkTap,
    required this.onHashtagTap,
    required this.imageBuilder,
    required this.onCheckboxChanged,
    required this.onChanged,
    required this.triggers,
    required this.chipBuilder,
  });

  final void Function(String url, String title)? onLinkTap;
  final void Function(String tag)? onHashtagTap;
  final Widget? Function(String src, String alt)? imageBuilder;
  final ValueChanged<String>? onCheckboxChanged;
  final ValueChanged<String>? onChanged;
  final List<LdTypeaheadTrigger> triggers;
  final LdQueryChipBuilder? chipBuilder;
}

class _LdMarkdownEditorState extends State<LdMarkdownEditor> {
  late LdMarkdownEditingController _controller;
  bool _ownsController = false;
  _MarkdownControllerCallbacks? _controllerCallbackSnapshot;
  late FocusNode _focusNode;
  bool _ownsFocusNode = false;
  TextSelection? _lastValidSelection;
  final GlobalKey _anchorKey = GlobalKey();
  LdMarkdownTriggerSession? _triggerSession;

  // Command-owned undo history. Flutter's EditableText UndoHistory throttles
  // pushes by 500ms and coalesces changes, which cannot represent one distinct
  // undo entry per formatting command. The editor therefore tracks its own
  // snapshot history and mirrors its state through the host's
  // UndoHistoryController.
  final List<TextEditingValue> _undoEntries = <TextEditingValue>[];
  int _undoCursor = -1;
  int _seenProgrammaticMutationRevision = 0;
  DateTime? _lastTypingUndoTime;
  bool _lastEditWasTyping = false;
  bool _applyingHistory = false;
  bool _historyRequestActive = false;
  int? _historyRequestDirection;
  String? _historyRequestStartText;
  bool _syncingHostUndoValue = false;
  UndoHistoryController? _boundUndoController;
  bool _hostApplyListenersAttached = false;

  static const int _undoDirection = 1;
  static const int _redoDirection = 2;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _controller = LdMarkdownEditingController(
        text: widget.initialValue ?? '',
      );
      _ownsController = true;
    } else {
      _controller = widget.controller!;
    }
    if (widget.focusNode == null) {
      _focusNode = FocusNode();
      _ownsFocusNode = true;
    } else {
      _focusNode = widget.focusNode!;
    }
    _focusNode.onKeyEvent = _handleKeyEvent;
    _focusNode.addListener(_onFocusChange);
    _attachController();
    _bindUndoController(widget.undoController);
  }

  @override
  void didUpdateWidget(LdMarkdownEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      _detachController();
      if (_ownsController) {
        _controller.dispose();
        _ownsController = false;
      }
      if (widget.controller == null) {
        _controller = LdMarkdownEditingController(
          text: widget.initialValue ?? '',
        );
        _ownsController = true;
      } else {
        _controller = widget.controller!;
      }
      _attachController();
    }
    if (widget.undoController != oldWidget.undoController) {
      _bindUndoController(widget.undoController);
    }
    _syncControllerCallbacks();
    if (widget.loadingLabel != oldWidget.loadingLabel ||
        widget.retryLabel != oldWidget.retryLabel ||
        widget.errorMessage != oldWidget.errorMessage) {
      _triggerSession?.updateLabels(
        loadingLabel: widget.loadingLabel,
        retryLabel: widget.retryLabel,
        errorMessage: widget.errorMessage,
      );
    }
    if (widget.disabled != oldWidget.disabled) {
      _triggerSession?.refresh();
    }
  }

  void _attachController() {
    _controllerCallbackSnapshot = _MarkdownControllerCallbacks(
      onLinkTap: _controller.onLinkTap,
      onHashtagTap: _controller.onHashtagTap,
      imageBuilder: _controller.imageBuilder,
      onCheckboxChanged: _controller.onCheckboxChanged,
      onChanged: _controller.onChanged,
      triggers: _controller.triggers,
      chipBuilder: _controller.chipBuilder,
    );
    _lastValidSelection = null;
    _syncControllerCallbacks();
    _recordValidSelection();
    _controller.addListener(_recordValidSelection);
    _resetUndoHistoryForController();
    _controller.addListener(_handleControllerHistoryChanged);
    _attachTriggerSession();
  }

  void _attachTriggerSession() {
    _triggerSession?.dispose();
    _triggerSession = LdMarkdownTriggerSession(
      controller: _controller,
      focusNode: _focusNode,
      anchorKey: _anchorKey,
      isEnabled: () => !widget.disabled,
      loadingLabel: widget.loadingLabel,
      retryLabel: widget.retryLabel,
      errorMessage: widget.errorMessage,
    );
  }

  void _detachTriggerSession() {
    _triggerSession?.dispose();
    _triggerSession = null;
  }

  void _detachController() {
    _detachTriggerSession();
    _controller.removeListener(_recordValidSelection);
    _controller.removeListener(_handleControllerHistoryChanged);
    final snapshot = _controllerCallbackSnapshot;
    _controllerCallbackSnapshot = null;
    _controller.onLinkTap = snapshot?.onLinkTap;
    _controller.onHashtagTap = snapshot?.onHashtagTap;
    _controller.imageBuilder = snapshot?.imageBuilder;
    _controller.onCheckboxChanged = snapshot?.onCheckboxChanged;
    _controller.onChanged = snapshot?.onChanged;
    if (snapshot != null) {
      _controller.triggers = snapshot.triggers;
      _controller.chipBuilder = snapshot.chipBuilder;
    }
  }

  static bool _isSelectionWithinText(TextSelection selection, int length) {
    return selection.isValid &&
        selection.baseOffset >= 0 &&
        selection.extentOffset >= 0 &&
        selection.baseOffset <= length &&
        selection.extentOffset <= length;
  }

  void _recordValidSelection() {
    final value = _controller.value;
    if (_isSelectionWithinText(value.selection, value.text.length)) {
      _lastValidSelection = value.selection;
    }
  }

  TextSelection _effectiveToolbarSelection() {
    final value = _controller.value;
    if (_isSelectionWithinText(value.selection, value.text.length)) {
      return value.selection;
    }
    final last = _lastValidSelection;
    if (last != null && _isSelectionWithinText(last, value.text.length)) {
      return last;
    }
    return TextSelection.collapsed(offset: value.text.length);
  }

  void _prepareEditorForToolbarAction() {
    if (widget.disabled) return;
    if (_focusNode.hasFocus) return;
    final selection = _effectiveToolbarSelection();
    if (_controller.selection != selection) {
      _controller.selection = selection;
    }
    _focusNode.requestFocus();
  }

  /// Keeps the controller's interaction callbacks in sync with the widget.
  void _syncControllerCallbacks() {
    _controller.onLinkTap = widget.onLinkTap;
    _controller.onHashtagTap = widget.onHashtagTap;
    _controller.imageBuilder = widget.imageBuilder;
    _controller.onCheckboxChanged = widget.onChanged;
    _controller.onChanged = widget.onChanged;
    final triggers = widget.triggers;
    if (triggers != null) {
      _controller.triggers = triggers;
    } else if (_ownsController) {
      _controller.triggers = const [];
    } else {
      _controller.triggers = _controllerCallbackSnapshot?.triggers ?? const [];
    }
    final chipBuilder = widget.chipBuilder;
    if (chipBuilder != null) {
      _controller.chipBuilder = chipBuilder;
    } else if (_ownsController) {
      _controller.chipBuilder = null;
    } else {
      _controller.chipBuilder = _controllerCallbackSnapshot?.chipBuilder;
    }
  }

  void _resetUndoHistoryForController() {
    _undoEntries
      ..clear()
      ..add(_controller.value);
    _undoCursor = 0;
    _seenProgrammaticMutationRevision =
        _controller.programmaticMutationRevision;
    _lastTypingUndoTime = null;
    _lastEditWasTyping = false;
    _syncHostUndoValue();
  }

  void _bindUndoController(UndoHistoryController? controller) {
    if (_boundUndoController == controller) return;
    _unbindUndoController();
    _boundUndoController = controller;
    if (controller == null) return;
    // The request listener is registered before the subtree's UndoHistory
    // listener, so it can mark the host undo/redo transaction first.
    controller.onUndo.addListener(_handleHostUndoRequest);
    controller.onRedo.addListener(_handleHostRedoRequest);
    controller.addListener(_handleHostUndoValueChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _boundUndoController != controller) return;
      // Registered after EditableText's UndoHistory listener so our snapshot
      // is applied last and wins over Flutter's throttled history.
      controller.onUndo.addListener(_handleHostUndoApply);
      controller.onRedo.addListener(_handleHostRedoApply);
      _hostApplyListenersAttached = true;
      _syncHostUndoValue();
      if (_historyRequestActive) {
        final direction = _historyRequestDirection;
        final startText = _historyRequestStartText;
        _historyRequestActive = false;
        _historyRequestDirection = null;
        _historyRequestStartText = null;
        if (direction == _undoDirection) {
          _performUndo(originalText: startText);
        } else if (direction == _redoDirection) {
          _performRedo(originalText: startText);
        }
      }
    });
  }

  void _unbindUndoController() {
    final controller = _boundUndoController;
    if (controller == null) return;
    controller.onUndo.removeListener(_handleHostUndoRequest);
    controller.onRedo.removeListener(_handleHostRedoRequest);
    controller.removeListener(_handleHostUndoValueChanged);
    if (_hostApplyListenersAttached) {
      controller.onUndo.removeListener(_handleHostUndoApply);
      controller.onRedo.removeListener(_handleHostRedoApply);
      _hostApplyListenersAttached = false;
    }
    _boundUndoController = null;
    _historyRequestActive = false;
    _historyRequestDirection = null;
    _historyRequestStartText = null;
  }

  bool get _canUndoHistory => _undoCursor > 0;
  bool get _canRedoHistory =>
      _undoCursor >= 0 && _undoCursor < _undoEntries.length - 1;

  void _syncHostUndoValue() {
    final controller = _boundUndoController;
    if (controller == null || _syncingHostUndoValue) return;
    final expected = UndoHistoryValue(
      canUndo: _canUndoHistory,
      canRedo: _canRedoHistory,
    );
    if (controller.value == expected) return;
    _syncingHostUndoValue = true;
    try {
      controller.value = expected;
    } finally {
      _syncingHostUndoValue = false;
    }
  }

  void _handleHostUndoValueChanged() {
    _syncHostUndoValue();
  }

  void _handleHostUndoRequest() {
    _historyRequestActive = true;
    _historyRequestDirection = _undoDirection;
    _historyRequestStartText = _controller.text;
  }

  void _handleHostRedoRequest() {
    _historyRequestActive = true;
    _historyRequestDirection = _redoDirection;
    _historyRequestStartText = _controller.text;
  }

  void _handleHostUndoApply() {
    if (!_historyRequestActive || _historyRequestDirection != _undoDirection) {
      return;
    }
    final originalText = _historyRequestStartText;
    _historyRequestActive = false;
    _historyRequestDirection = null;
    _historyRequestStartText = null;
    _performUndo(originalText: originalText);
  }

  void _handleHostRedoApply() {
    if (!_historyRequestActive || _historyRequestDirection != _redoDirection) {
      return;
    }
    final originalText = _historyRequestStartText;
    _historyRequestActive = false;
    _historyRequestDirection = null;
    _historyRequestStartText = null;
    _performRedo(originalText: originalText);
  }

  void _handleControllerHistoryChanged() {
    if (_applyingHistory || _historyRequestActive) return;
    final current = _controller.value;
    final revision = _controller.programmaticMutationRevision;
    final isCommand = revision != _seenProgrammaticMutationRevision;
    _seenProgrammaticMutationRevision = revision;
    if (_undoEntries.isEmpty) {
      _undoEntries.add(current);
      _undoCursor = 0;
      _syncHostUndoValue();
      return;
    }
    final currentEntry = _undoEntries[_undoCursor];
    if (current.text == currentEntry.text) {
      _undoEntries[_undoCursor] = current;
      return;
    }

    final now = DateTime.now();
    final canCoalesceTyping =
        !isCommand &&
        _lastEditWasTyping &&
        _undoCursor == _undoEntries.length - 1 &&
        _lastTypingUndoTime != null &&
        now.difference(_lastTypingUndoTime!) <
            const Duration(milliseconds: 500);
    if (canCoalesceTyping) {
      _undoEntries[_undoCursor] = current;
    } else {
      if (_undoCursor < _undoEntries.length - 1) {
        _undoEntries.removeRange(_undoCursor + 1, _undoEntries.length);
      }
      _undoEntries.add(current);
      _undoCursor = _undoEntries.length - 1;
    }
    _lastEditWasTyping = !isCommand;
    _lastTypingUndoTime = isCommand ? null : now;
    _syncHostUndoValue();
  }

  void _performUndo({String? originalText}) =>
      _applyHistoryMove(direction: _undoDirection, originalText: originalText);

  void _performRedo({String? originalText}) =>
      _applyHistoryMove(direction: _redoDirection, originalText: originalText);

  void _applyHistoryMove({required int direction, String? originalText}) {
    final targetCursor = direction == _undoDirection
        ? _undoCursor - 1
        : _undoCursor + 1;
    if (targetCursor < 0 || targetCursor >= _undoEntries.length) return;
    final beforeText = originalText ?? _controller.text;
    final target = _undoEntries[targetCursor];
    _applyingHistory = true;
    try {
      _controller.applyHistoryValue(target);
      _undoCursor = targetCursor;
    } finally {
      _applyingHistory = false;
    }
    _lastEditWasTyping = false;
    _lastTypingUndoTime = null;
    _syncHostUndoValue();
    if (_controller.text != beforeText) {
      _controller.onChanged?.call(_controller.text);
    }
  }

  void _handleTextFieldChanged(String value) {
    // Flutter's built-in UndoHistory responds to the same host controller; its
    // intermediate value during host undo/redo must not leak to onChanged.
    if (_historyRequestActive) return;
    widget.onChanged?.call(value);
  }

  @override
  void dispose() {
    _unbindUndoController();
    _focusNode.removeListener(_onFocusChange);
    _detachController();
    if (_ownsController) _controller.dispose();
    if (_ownsFocusNode) _focusNode.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    _controller.isEditing = _focusNode.hasFocus;
    _triggerSession?.handleFocusChanged();
    setState(() {});
  }

  // -------------------------------------------------------------------------
  // Keyboard shortcuts
  // -------------------------------------------------------------------------

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (widget.disabled) return KeyEventResult.ignored;

    final triggerResult =
        _triggerSession?.handleKeyEvent(event) ?? KeyEventResult.ignored;
    if (triggerResult == KeyEventResult.handled) return triggerResult;

    final keyboard = HardwareKeyboard.instance;
    final isApple = isAppleMarkdownPlatform(LdTheme.of(context).platform);
    final primary = isApple
        ? keyboard.isMetaPressed
        : keyboard.isControlPressed;
    final shift = keyboard.isShiftPressed;
    final alt = keyboard.isAltPressed;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.tab) {
      if (shift) {
        _controller.unindent();
      } else {
        _controller.indent();
      }
      return KeyEventResult.handled;
    }

    if (!primary) return KeyEventResult.ignored;

    if (key == LogicalKeyboardKey.keyZ) {
      if (shift) {
        _performRedo();
      } else {
        _performUndo();
      }
      return KeyEventResult.handled;
    }

    if (!isApple && key == LogicalKeyboardKey.keyY) {
      _performRedo();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.keyB) {
      _controller.toggleBold();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.keyI) {
      _controller.toggleItalic();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.keyE) {
      _controller.toggleInlineCode();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.keyK) {
      unawaited(openLinkInsertDialog(context, _controller));
      return KeyEventResult.handled;
    }

    if (shift) {
      if (key == LogicalKeyboardKey.keyX) {
        _controller.toggleStrikethrough();
        return KeyEventResult.handled;
      }

      if (key == LogicalKeyboardKey.digit7 ||
          key == LogicalKeyboardKey.numpad7 ||
          key == LogicalKeyboardKey.ampersand) {
        _controller.toggleOrderedList();
        return KeyEventResult.handled;
      }

      if (key == LogicalKeyboardKey.digit8 ||
          key == LogicalKeyboardKey.numpad8 ||
          key == LogicalKeyboardKey.asterisk) {
        _controller.toggleBulletList();
        return KeyEventResult.handled;
      }

      if (key == LogicalKeyboardKey.digit9 ||
          key == LogicalKeyboardKey.numpad9 ||
          key == LogicalKeyboardKey.parenthesisLeft) {
        _controller.toggleTaskList();
        return KeyEventResult.handled;
      }

      if (key == LogicalKeyboardKey.period ||
          key == LogicalKeyboardKey.greater) {
        _controller.toggleBlockquote();
        return KeyEventResult.handled;
      }
    }

    if (alt) {
      final level = _headingLevelForKey(key);
      if (level != null) {
        _controller.setHeading(level);
        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.ignored;
  }

  // -------------------------------------------------------------------------
  // Swipe to indent (mobile)
  // -------------------------------------------------------------------------

  static const double _swipeMinDistance = 48;
  static const Duration _swipeMaxDuration = Duration(milliseconds: 500);

  int? _swipePointer;
  Offset _swipeDelta = Offset.zero;
  Duration _swipeStartTimestamp = Duration.zero;
  bool _swipeCancelled = false;

  void _handlePointerDown(PointerDownEvent event) {
    if (!_focusNode.hasFocus || _swipePointer != null) {
      _swipeCancelled = true;
      return;
    }
    _swipePointer = event.pointer;
    _swipeDelta = Offset.zero;
    _swipeStartTimestamp = event.timeStamp;
    _swipeCancelled = false;
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _swipePointer) return;
    _swipeDelta += event.delta;
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (event.pointer != _swipePointer) return;
    _swipePointer = null;
    _swipeCancelled = false;
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (event.pointer != _swipePointer) return;
    final delta = _swipeDelta;
    final elapsed = event.timeStamp - _swipeStartTimestamp;
    final cancelled = _swipeCancelled;
    _swipePointer = null;
    _swipeCancelled = false;

    if (cancelled || !_focusNode.hasFocus) return;
    if (elapsed > _swipeMaxDuration) return;
    if (delta.dx.abs() < _swipeMinDistance) return;
    if (delta.dx.abs() <= delta.dy.abs() * 1.5) return;

    if (delta.dx > 0) {
      _controller.indent();
    } else {
      _controller.unindent();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context);
    final textStyle = ldBuildTextStyle(
      theme,
      LdTextType.paragraph,
      LdSize.m,
    ).copyWith(letterSpacing: 0, wordSpacing: 0);

    final textField = KeyedSubtree(
      key: _anchorKey,
      child: TextField(
        controller: _controller,
        focusNode: _focusNode,
        undoController: widget.undoController,
        decoration: InputDecoration(
          border: InputBorder.none,
          focusedBorder: InputBorder.none,
          enabledBorder: InputBorder.none,
          hintText: widget.hintText,
          hintStyle: TextStyle(color: theme.palette.neutral.relative(false, 5)),
          isCollapsed: true,
          contentPadding: EdgeInsets.zero,
        ),
        maxLines: widget.expands ? null : widget.maxLines,
        minLines: widget.minLines,
        expands: widget.expands,
        keyboardType: TextInputType.multiline,
        textInputAction: widget.textInputAction,
        enabled: !widget.disabled,
        autofocus: widget.autofocus,
        inputFormatters: widget.inputFormatters,
        autocorrect: widget.autocorrect,
        enableSuggestions: widget.enableSuggestions,
        style: textStyle,
        strutStyle: StrutStyle(forceStrutHeight: false),
        readOnly: !_focusNode.hasFocus,
        onChanged: _handleTextFieldChanged,
        onSubmitted: (value) {
          if (_triggerSession?.handleSubmitted() ?? false) return;
          widget.onSubmitted?.call(value);
        },
        cursorColor: theme.primaryColor,
        contextMenuBuilder: !widget.disabled
            ? (context, editableTextState) {
                final selection = editableTextState.textEditingValue.selection;
                final baseOffset = selection.baseOffset;

                final url = _controller.linkAtOffset(baseOffset);
                final tag = _controller.hashtagAtOffset(baseOffset);

                final buttons = <ContextMenuButtonItem>[
                  ...editableTextState.contextMenuButtonItems,
                ];

                if (url != null && widget.onLinkTap != null) {
                  buttons.insert(
                    0,
                    ContextMenuButtonItem(
                      label: 'Open link',
                      onPressed: () => widget.onLinkTap?.call(url, ''),
                    ),
                  );
                }
                if (tag != null && widget.onHashtagTap != null) {
                  buttons.insert(
                    0,
                    ContextMenuButtonItem(
                      label: 'Search tag',
                      onPressed: () => widget.onHashtagTap?.call(tag),
                    ),
                  );
                }

                return AdaptiveTextSelectionToolbar.buttonItems(
                  buttonItems: buttons,
                  anchors: editableTextState.contextMenuAnchors,
                );
              }
            : null,
      ),
    );

    final field = LdWrapConditional(
      condition:
          widget.enableSwipeToIndent &&
          !widget.disabled &&
          theme.platform.isMobile,
      child: textField,
      builder: (context, child) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _handlePointerDown,
        onPointerMove: _handlePointerMove,
        onPointerUp: _handlePointerUp,
        onPointerCancel: _handlePointerCancel,
        child: child,
      ),
    );

    _triggerSession?.scheduleAnchorSync();

    if (!widget.toolbar) return field;

    if (theme.platform.isMobile) {
      return _ToolbarOverlayHost(
        overlayBuilder: _buildMobileOverlay,
        child: field,
      );
    }

    return _buildDesktopToolbar(context, field, theme);
  }

  Widget _buildToolbarContent(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Provider<LdSurfaceInfo>.value(
      value: LdSurfaceInfo(isSurface: true),
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _prepareEditorForToolbarAction(),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: theme.paddingSize(size: LdSize.s),
            vertical: theme.paddingSize(size: LdSize.xs),
          ),
          child: LdMarkdownToolbar(
            controller: _controller,
            leading: widget.toolbarLeading,
            trailing: widget.toolbarTrailing,
            builder: widget.toolbarBuilder,
            disabled: widget.disabled,
          ),
        ),
      ),
    );
  }

  BoxDecoration _toolbarDecoration(LdTheme theme, {required bool top}) {
    final border = BorderSide(color: theme.border, width: theme.borderWidth);
    return BoxDecoration(
      color: theme.surface,
      border: Border(
        top: top ? BorderSide.none : border,
        bottom: top ? border : BorderSide.none,
      ),
    );
  }

  /// Top-pinned wrapping toolbar for desktop, laid out inside the editor.
  ///
  /// Nested [LdRawAppBar]s inherit safe-area padding and metrics from an
  /// ancestor [LdAppBar]. That is wrong for a toolbar embedded inside page
  /// content (the editor already sits below the page app bar), so isolate the
  /// bar from an ancestor app bar when present.
  Widget _buildDesktopToolbar(
    BuildContext context,
    Widget field,
    LdTheme theme,
  ) {
    final hasAncestorAppBar = ldAppBarParentMetrics(context) != null;
    final bar = LdRawAppBar(
      positionMode: LdAppBarPositionMode.adaptive,
      avoidViewInsets: true,
      attached: true,
      outsideDecoration: _toolbarDecoration(theme, top: true),
      content: _buildToolbarContent(context),
      child: Builder(
        builder: (context) {
          final metrics = ldAppBarParentMetrics(context);
          final topInset = metrics?.maximumSize.top ?? 0;
          return Padding(
            padding: EdgeInsets.only(top: topInset),
            child: field,
          );
        },
      ),
    );
    if (!hasAncestorAppBar) return bar;
    final mediaQuery = MediaQuery.of(context);
    return MediaQuery(
      data: mediaQuery.copyWith(
        padding: mediaQuery.padding.copyWith(top: 0, bottom: 0),
      ),
      child: Provider<LdAppBarMetrics?>.value(value: null, child: bar),
    );
  }

  /// Bottom-pinned toolbar for mobile, rendered in the overlay so it stays
  /// attached to the viewport and above the soft keyboard even when the editor
  /// sits inside a scrolling page.
  Widget _buildMobileOverlay(BuildContext overlayContext) {
    final theme = LdTheme.of(overlayContext, listen: true);
    return Positioned.fill(
      child: LdRawAppBar(
        positionMode: LdAppBarPositionMode.bottom,
        avoidViewInsets: true,
        attached: true,
        outsideDecoration: _toolbarDecoration(theme, top: false),
        content: _buildToolbarContent(overlayContext),
        child: const SizedBox.shrink(),
      ),
    );
  }
}

class _ToolbarOverlayHost extends StatefulWidget {
  const _ToolbarOverlayHost({
    required this.child,
    required this.overlayBuilder,
  });

  final Widget child;
  final WidgetBuilder overlayBuilder;

  @override
  State<_ToolbarOverlayHost> createState() => _ToolbarOverlayHostState();
}

class _ToolbarOverlayHostState extends State<_ToolbarOverlayHost> {
  final OverlayPortalController _controller = OverlayPortalController();

  @override
  void initState() {
    super.initState();
    _controller.show();
  }

  @override
  Widget build(BuildContext context) {
    return OverlayPortal(
      controller: _controller,
      overlayChildBuilder: (context) => widget.overlayBuilder(context),
      child: widget.child,
    );
  }
}
