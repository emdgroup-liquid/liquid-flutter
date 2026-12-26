import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_md/src/markdown_editing_controller.dart';
import 'package:liquid_flutter_md/src/markdown_insert_dialogs.dart';
import 'package:liquid_flutter_md/src/markdown_platform.dart';
import 'package:liquid_flutter_md/src/markdown_toolbar.dart';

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

  /// Whether to show the formatting toolbar around the editor field.
  ///
  /// When enabled, the field is wrapped in an adaptive [LdRawAppBar] with a
  /// [LdMarkdownToolbar] content: top-pinned and wrapping on desktop, and a
  /// bottom bar that scrolls horizontally above the soft keyboard on mobile.
  /// Defaults to `false`, leaving the editor unchanged.
  final bool toolbar;

  /// Custom widgets rendered before the built-in toolbar groups.
  final List<Widget> toolbarLeading;

  /// Custom widgets rendered after the built-in toolbar groups.
  final List<Widget> toolbarTrailing;

  /// Optional builder that can wrap or replace the generated toolbar content.
  final LdMarkdownToolbarBuilder? toolbarBuilder;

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
  });

  @override
  State<LdMarkdownEditor> createState() => _LdMarkdownEditorState();
}

class _LdMarkdownEditorState extends State<LdMarkdownEditor> {
  late LdMarkdownEditingController _controller;
  bool _ownsController = false;
  late FocusNode _focusNode;
  bool _ownsFocusNode = false;
  TextSelection? _lastValidSelection;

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
    _syncControllerCallbacks();
    _recordValidSelection();
    _controller.addListener(_recordValidSelection);

    if (widget.focusNode == null) {
      _focusNode = FocusNode();
      _ownsFocusNode = true;
    } else {
      _focusNode = widget.focusNode!;
    }

    _focusNode.onKeyEvent = _handleKeyEvent;
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(LdMarkdownEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != null &&
        widget.controller != oldWidget.controller) {
      _controller.removeListener(_recordValidSelection);
      if (_ownsController) {
        _controller.dispose();
        _ownsController = false;
      }
      _controller = widget.controller!;
      _lastValidSelection = null;
      _recordValidSelection();
      _controller.addListener(_recordValidSelection);
    }
    _syncControllerCallbacks();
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
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _controller.removeListener(_recordValidSelection);
    if (_ownsController) _controller.dispose();
    if (_ownsFocusNode) _focusNode.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    _controller.isEditing = _focusNode.hasFocus;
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

    final textField = TextField(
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
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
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
    );

    final field =
        !widget.enableSwipeToIndent ||
            widget.disabled ||
            !theme.platform.isMobile
        ? textField
        : Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: _handlePointerDown,
            onPointerMove: _handlePointerMove,
            onPointerUp: _handlePointerUp,
            onPointerCancel: _handlePointerCancel,
            child: textField,
          );

    if (!widget.toolbar) return field;

    final toolbarContent = Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _prepareEditorForToolbarAction(),
      child: LdMarkdownToolbar(
        controller: _controller,
        leading: widget.toolbarLeading,
        trailing: widget.toolbarTrailing,
        builder: widget.toolbarBuilder,
        disabled: widget.disabled,
      ),
    );

    return LdRawAppBar(
      positionMode: LdAppBarPositionMode.adaptive,
      avoidViewInsets: true,
      attached: true,
      content: toolbarContent,
      child: Builder(
        builder: (context) {
          final padding = MediaQuery.paddingOf(context);
          return Padding(
            padding: EdgeInsets.only(top: padding.top, bottom: padding.bottom),
            child: field,
          );
        },
      ),
    );
  }
}
