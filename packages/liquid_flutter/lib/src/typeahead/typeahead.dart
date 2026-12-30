import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

/// Callback emitted by [LdTypeahead] with both raw Query text and its parsed
/// [LdQuery].
typedef LdTypeaheadQueryCallback = void Function(String text, LdQuery query);

/// A token-aware Typeahead field built on [LdInput] and
/// [LdQueryEditingController].
///
/// The field's editable text stays the canonical flat Query while Tokens are
/// highlighted by the controller's spans. On change and submit the host
/// receives both the raw [String] text and the parsed [LdQuery]. Core does not
/// evaluate Queries against app data.
///
/// While the field is focused, a field-anchored [LdTypeaheadMenu] suggests
/// matching Qualifiers at fresh Tokens and their static Values after `key:`.
/// Accepting a Qualifier inserts `key:` and immediately shows its Values;
/// accepting a Value inserts `value ` and keeps the menu open for chaining.
class LdTypeahead extends StatefulWidget {
  const LdTypeahead({
    super.key,
    this.controller,
    this.qualifiers,
    this.hint = '',
    this.label,
    this.onChanged,
    this.onSubmitted,
    this.onCleared,
    this.leading,
    this.trailing,
    this.trailingHint,
    this.autofocus = false,
    this.disabled = false,
    this.focusNode,
    this.textInputAction,
    this.showClear = false,
    this.size = LdSize.m,
    this.allowTapOutside = false,
    this.padding,
    this.textInputCapture,
    this.logEvents,
    this.captureValue,
    this.eventKey,
    this.qualifierGroupTitle = 'Qualifiers',
    this.qualifierGroupHint,
  });

  /// Optional external controller. When omitted the field creates and owns one.
  final LdQueryEditingController? controller;

  /// Qualifiers used to parse, highlight, and complete Tokens.
  ///
  /// When non-null this list is assigned to the active controller. When null
  /// an external controller keeps its own qualifiers.
  final List<LdTypeaheadQualifier>? qualifiers;

  final String hint;
  final String? label;

  /// Called when the raw Query text changes, with the raw text and parsed
  /// [LdQuery].
  final LdTypeaheadQueryCallback? onChanged;

  /// Called on submit, with the raw Query text and parsed [LdQuery].
  final LdTypeaheadQueryCallback? onSubmitted;

  final VoidCallback? onCleared;
  final Widget? leading;
  final Widget? trailing;
  final Widget? trailingHint;
  final bool autofocus;
  final bool disabled;
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;
  final bool showClear;
  final LdSize size;
  final bool allowTapOutside;
  final EdgeInsets? padding;
  final LdTextInputCapture? textInputCapture;
  final bool? logEvents;
  final bool? captureValue;
  final String? eventKey;

  /// Title of the fresh-token Qualifier Suggestion Group.
  final String qualifierGroupTitle;

  /// Optional hint header of the fresh-token Qualifier Suggestion Group.
  final String? qualifierGroupHint;

  @override
  State<LdTypeahead> createState() => _LdTypeaheadState();
}

class _LdTypeaheadState extends State<LdTypeahead> {
  late LdQueryEditingController _controller;
  late bool _ownsController;
  late String _lastNotifiedText;

  late FocusNode _focusNode;
  late bool _ownsFocusNode;
  KeyEventResult Function(FocusNode, KeyEvent)? _previousOnKeyEvent;
  KeyEventResult Function(FocusNode, KeyEvent)? _installedKeyHandler;

  final GlobalKey _anchorKey = GlobalKey();
  final ValueNotifier<Rect?> _anchorRectNotifier = ValueNotifier(null);
  final FocusScopeNode _suggestionsFocusNode = FocusScopeNode();
  OverlayEntry? _overlayEntry;

  List<LdTypeaheadSuggestionGroup> _groups = const [];
  LdTypeaheadCompletionContext? _context;
  int _highlightedIndex = 0;
  bool _isDismissed = false;
  String _lastText = '';

  @override
  void initState() {
    super.initState();
    _attachFocusNode(widget.focusNode);
    _attachController(widget.controller);
  }

  void _attachController(LdQueryEditingController? controller) {
    if (controller != null) {
      _controller = controller;
      _ownsController = false;
      final qualifiers = widget.qualifiers;
      if (qualifiers != null) {
        _controller.qualifiers = qualifiers;
      }
    } else {
      _controller = LdQueryEditingController(
        qualifiers: widget.qualifiers ?? const [],
      );
      _ownsController = true;
    }
    _controller.addListener(_handleControllerChanged);
    _lastNotifiedText = _controller.text;
    _lastText = _controller.text;
    _recomputeCompletion(resetHighlight: true);
  }

  void _detachController(LdQueryEditingController controller) {
    controller.removeListener(_handleControllerChanged);
    if (_ownsController) {
      controller.dispose();
    }
  }

  void _attachFocusNode(FocusNode? external) {
    _ownsFocusNode = external == null;
    _focusNode = external ?? FocusNode();
    _previousOnKeyEvent = _focusNode.onKeyEvent;
    _installedKeyHandler = _handleFieldKeyEvent;
    _focusNode.onKeyEvent = _installedKeyHandler;
    _focusNode.addListener(_handleFocusChanged);
  }

  void _detachFocusNode(FocusNode node) {
    node.removeListener(_handleFocusChanged);
    if (identical(node.onKeyEvent, _installedKeyHandler)) {
      node.onKeyEvent = _previousOnKeyEvent;
    }
    _installedKeyHandler = null;
    _previousOnKeyEvent = null;
    if (_ownsFocusNode) {
      node.dispose();
    }
  }

  @override
  void didUpdateWidget(covariant LdTypeahead oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      final oldController = _controller;
      _detachController(oldController);
      _attachController(widget.controller);
      return;
    }
    final qualifiers = widget.qualifiers;
    if (qualifiers != null && qualifiers != oldWidget.qualifiers) {
      _controller.qualifiers = qualifiers;
    } else if (qualifiers == null &&
        _ownsController &&
        oldWidget.qualifiers != null) {
      _controller.qualifiers = const [];
    }
    if (widget.qualifierGroupTitle != oldWidget.qualifierGroupTitle ||
        widget.qualifierGroupHint != oldWidget.qualifierGroupHint) {
      _recomputeCompletion(resetHighlight: true);
    }
  }

  @override
  void dispose() {
    _closeOverlay();
    _detachController(_controller);
    _detachFocusNode(_focusNode);
    _anchorRectNotifier.dispose();
    _suggestionsFocusNode.dispose();
    super.dispose();
  }

  void _handleChanged(String text) {
    if (text == _lastNotifiedText) return;
    _lastNotifiedText = text;
    widget.onChanged?.call(text, _controller.query);
  }

  void _handleSubmitted(String text) {
    if (_overlayEntry != null && _groups.isNotEmpty) {
      _acceptHighlighted();
      return;
    }
    _lastNotifiedText = text;
    widget.onSubmitted?.call(text, _controller.query);
  }

  void _handleControllerChanged() {
    if (!mounted) return;
    final text = _controller.text;
    final textChanged = text != _lastText;
    if (textChanged) {
      _lastText = text;
      _isDismissed = false;
    }
    _recomputeCompletion(resetHighlight: textChanged);
  }

  void _handleFocusChanged() {
    if (!mounted) return;
    if (_focusNode.hasFocus) {
      _isDismissed = false;
      _recomputeCompletion(resetHighlight: true);
    } else {
      _closeOverlay();
    }
  }

  void _recomputeCompletion({bool resetHighlight = false}) {
    final text = _controller.text;
    final selection = _controller.selection;
    final caret = selection.isValid
        ? selection.extentOffset.clamp(0, text.length)
        : text.length;
    final qualifiers = _controller.qualifiers;
    final context = LdTypeaheadCompletionContext.resolve(
      text: text,
      caret: caret,
      qualifiers: qualifiers,
    );
    final groups = ldBuildTypeaheadSuggestionGroups(
      context: context,
      query: _controller.query,
      qualifiers: qualifiers,
      qualifierGroupTitle: widget.qualifierGroupTitle,
      qualifierGroupHint: widget.qualifierGroupHint,
    );
    final count = ldFlattenTypeaheadSuggestions(groups).length;
    _context = context;
    _groups = groups;
    if (resetHighlight || count == 0) {
      _highlightedIndex = 0;
    } else if (_highlightedIndex >= count) {
      _highlightedIndex = count - 1;
    }
    _syncOverlay();
  }

  bool get _isMenuVisible => _overlayEntry != null && _groups.isNotEmpty;

  void _syncOverlay() {
    final shouldShow =
        _focusNode.hasFocus && !widget.disabled && !_isDismissed && _groups.isNotEmpty;
    if (!shouldShow) {
      _closeOverlay();
      return;
    }
    if (_overlayEntry == null) {
      final overlay = Overlay.maybeOf(context);
      if (overlay == null) return;
      final rect = _computeAnchorRect();
      if (rect != null) {
        _anchorRectNotifier.value = rect;
      }
      _overlayEntry = OverlayEntry(builder: _buildOverlay);
      overlay.insert(_overlayEntry!);
    } else {
      final rect = _computeAnchorRect();
      if (rect != null) {
        _anchorRectNotifier.value = rect;
      }
      _overlayEntry!.markNeedsBuild();
    }
  }

  void _closeOverlay() {
    final entry = _overlayEntry;
    if (entry == null) return;
    _overlayEntry = null;
    entry.remove();
  }

  Rect? _computeAnchorRect() {
    final box = _anchorKey.currentContext?.findRenderObject() as RenderBox?;
    return ldRectInOverlay(context, box);
  }

  Widget _buildOverlay(BuildContext overlayContext) {
    return LdSuggestionOverlay(
      anchorRectListenable: _anchorRectNotifier,
      anchor: LdSuggestionAnchor.field,
      onBarrierDismiss: _dismissMenu,
      suggestionsFocusNode: _suggestionsFocusNode,
      builder: (context) => TextFieldTapRegion(
        child: LdTypeaheadMenu(
          groups: _groups,
          highlightedIndex: _highlightedIndex,
          onSuggestionAccepted: _acceptSuggestion,
          onSuggestionHighlighted: _setHighlighted,
          onClose: _dismissMenu,
        ),
      ),
    );
  }

  void _dismissMenu() {
    _isDismissed = true;
    _closeOverlay();
  }

  void _setHighlighted(int index) {
    final count = ldFlattenTypeaheadSuggestions(_groups).length;
    if (count == 0) return;
    final next = index.clamp(0, count - 1);
    if (next == _highlightedIndex) return;
    _highlightedIndex = next;
    _overlayEntry?.markNeedsBuild();
  }

  void _moveHighlight(int delta) {
    final count = ldFlattenTypeaheadSuggestions(_groups).length;
    if (count == 0) return;
    _highlightedIndex = (_highlightedIndex + delta) % count;
    if (_highlightedIndex < 0) _highlightedIndex += count;
    _overlayEntry?.markNeedsBuild();
  }

  void _acceptHighlighted() {
    final suggestions = ldFlattenTypeaheadSuggestions(_groups);
    if (suggestions.isEmpty) return;
    final index = _highlightedIndex.clamp(0, suggestions.length - 1);
    _acceptSuggestion(suggestions[index]);
  }

  LdTypeaheadQualifier? _qualifierForSuggestion(LdTypeaheadSuggestion suggestion) {
    final value = suggestion.value;
    if (value is LdTypeaheadQualifier) return value;
    for (final qualifier in _controller.qualifiers) {
      if (qualifier.displayLabel == suggestion.title) return qualifier;
    }
    return null;
  }

  void _acceptSuggestion(LdTypeaheadSuggestion suggestion) {
    final context = _context;
    if (context == null) return;
    final text = _controller.text;
    final rangeStart = context.start.clamp(0, text.length);
    final rangeEnd = context.end.clamp(rangeStart, text.length);
    final String replacement;
    switch (context.type) {
      case LdTypeaheadCompletionType.qualifier:
        final qualifier = _qualifierForSuggestion(suggestion);
        if (qualifier == null) return;
        replacement = '${context.isNegated ? '-' : ''}${qualifier.id}:';
      case LdTypeaheadCompletionType.qualifierValue:
        final qualifier = context.qualifier;
        if (qualifier == null) return;
        final rawValue = qualifier.formatSuggestionValue(suggestion);
        replacement =
            '${context.isNegated ? '-' : ''}${qualifier.id}:${LdQuery.serializeValue(rawValue)} ';
      case LdTypeaheadCompletionType.trigger:
        return;
    }
    final newText = text.replaceRange(rangeStart, rangeEnd, replacement);
    final caret = rangeStart + replacement.length;
    _isDismissed = false;
    _controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: caret),
      composing: TextRange.empty,
    );
  }

  KeyEventResult _handleFieldKeyEvent(FocusNode node, KeyEvent event) {
    final result = _handleKeyEvent(node, event);
    if (result == KeyEventResult.handled) return result;
    return _previousOnKeyEvent?.call(node, event) ?? KeyEventResult.ignored;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (!_isMenuVisible) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    if (key == LogicalKeyboardKey.arrowDown ||
        (key == LogicalKeyboardKey.tab && !shift)) {
      _moveHighlight(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp ||
        (key == LogicalKeyboardKey.tab && shift)) {
      _moveHighlight(-1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _acceptHighlighted();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      _dismissMenu();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_overlayEntry != null) {
        final rect = _computeAnchorRect();
        if (rect != null) {
          _anchorRectNotifier.value = rect;
        }
      } else if (_focusNode.hasFocus &&
          !_isDismissed &&
          _groups.isNotEmpty &&
          !widget.disabled) {
        _syncOverlay();
      }
    });

    return KeyedSubtree(
      key: _anchorKey,
      child: LdInput(
        key: ObjectKey(_controller),
        hint: widget.hint,
        label: widget.label,
        controller: _controller,
        onChanged: _handleChanged,
        onSubmitted: _handleSubmitted,
        onCleared: widget.onCleared,
        leading: widget.leading,
        trailing: widget.trailing,
        trailingHint: widget.trailingHint,
        autofocus: widget.autofocus,
        disabled: widget.disabled,
        focusNode: _focusNode,
        textInputAction: widget.textInputAction,
        showClear: widget.showClear,
        size: widget.size,
        allowTapOutside: widget.allowTapOutside,
        padding: widget.padding,
        textInputCapture: widget.textInputCapture,
        logEvents: widget.logEvents,
        captureValue: widget.captureValue,
        eventKey: widget.eventKey,
      ),
    );
  }
}
