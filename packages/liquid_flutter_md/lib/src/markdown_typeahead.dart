import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

import 'markdown_editing_controller.dart';
import 'markdown_trigger_scanning.dart';

/// Drives opt-in inline Trigger completion for [LdMarkdownEditor].
///
/// Reuses the shared Typeahead completion context, Suggestion Group builder,
/// Suggestion Menu, caret-anchored overlay, Trigger formatter, and async
/// Suggestion pipeline. The Markdown controller text remains the canonical
/// source; the session only opens a menu and applies accepted replacements
/// through the controller.
class LdMarkdownTriggerSession {
  LdMarkdownTriggerSession({
    required this.controller,
    required this.focusNode,
    required this.anchorKey,
    required this.isEnabled,
    this.loadingLabel,
    this.retryLabel,
    this.errorMessage,
  }) {
    controller.addListener(_handleControllerChanged);
    _lastText = controller.text;
    _recomputeCompletion(resetHighlight: true);
  }

  static const Duration _asyncDebounce = Duration(milliseconds: 200);

  final LdMarkdownEditingController controller;
  final FocusNode focusNode;
  final GlobalKey anchorKey;
  final bool Function() isEnabled;

  /// Optional label override for the async loading indicator row.
  String? loadingLabel;

  /// Optional label override for the async error retry action.
  String? retryLabel;

  /// Optional inline error message override for failed async Suggestions.
  String? errorMessage;

  final ValueNotifier<Rect?> _anchorRectNotifier = ValueNotifier(null);
  final FocusScopeNode _suggestionsFocusNode = FocusScopeNode();
  OverlayEntry? _overlayEntry;

  LdTypeaheadCompletionContext? _context;
  List<LdTypeaheadSuggestionGroup> _groups = const [];
  int _highlightedIndex = 0;
  bool _isDismissed = false;
  bool _accepting = false;
  bool _usesAsyncSuggestions = false;
  bool _syncOverlayScheduled = false;
  String _lastText = '';

  Timer? _asyncDebounceTimer;
  int _asyncGeneration = 0;
  bool _disposed = false;
  String? _asyncKey;
  String? _asyncFragment;
  LdTypeaheadAsyncSuggestionGroupSource? _asyncLoader;
  List<LdTypeaheadSuggestionGroup> _asyncGroups = const [];
  bool _asyncLoading = false;
  Object? _asyncError;

  bool get _showsAsyncStatus {
    if (!_usesAsyncSuggestions) return false;
    return _asyncLoading || _asyncError != null;
  }

  bool get _hasMenuContent => _groups.isNotEmpty || _showsAsyncStatus;

  bool get _isMenuVisible => _overlayEntry != null && _hasMenuContent;

  void _handleControllerChanged() {
    final text = controller.text;
    final textChanged = text != _lastText;
    if (textChanged) {
      _lastText = text;
      if (!_accepting) _isDismissed = false;
    }
    _recomputeCompletion(resetHighlight: textChanged);
  }

  /// Recomputes completion state, for example after the editor is enabled or
  /// disabled.
  void refresh() {
    _recomputeCompletion(resetHighlight: true);
  }

  /// Updates localized label overrides and rebuilds an open menu.
  void updateLabels({
    String? loadingLabel,
    String? retryLabel,
    String? errorMessage,
  }) {
    this.loadingLabel = loadingLabel;
    this.retryLabel = retryLabel;
    this.errorMessage = errorMessage;
    _overlayEntry?.markNeedsBuild();
  }

  void _requestAsync({
    required String key,
    required String fragment,
    required LdTypeaheadAsyncSuggestionGroupSource loader,
  }) {
    if (_disposed) return;
    if (_asyncKey == key &&
        _asyncFragment == fragment &&
        _asyncLoader == loader) {
      return;
    }
    final sameKey = _asyncKey == key;
    if (!sameKey) {
      _asyncGroups = const [];
    }
    _asyncDebounceTimer?.cancel();
    final generation = ++_asyncGeneration;
    _asyncKey = key;
    _asyncFragment = fragment;
    _asyncLoader = loader;
    _asyncLoading = true;
    _asyncError = null;
    _asyncDebounceTimer = Timer(_asyncDebounce, () {
      if (_disposed || generation != _asyncGeneration) return;
      _runAsync(generation, fragment, loader);
    });
  }

  Future<void> _runAsync(
    int generation,
    String fragment,
    LdTypeaheadAsyncSuggestionGroupSource loader,
  ) async {
    try {
      final groups = List<LdTypeaheadSuggestionGroup>.unmodifiable(
        await loader(fragment),
      );
      if (_disposed || generation != _asyncGeneration) return;
      _asyncGroups = groups;
      _asyncLoading = false;
      _asyncError = null;
    } catch (error) {
      if (_disposed || generation != _asyncGeneration) return;
      _asyncLoading = false;
      _asyncError = error;
    }
    _recomputeCompletion();
  }

  void _retryAsyncSuggestions() {
    if (_disposed) return;
    final loader = _asyncLoader;
    final fragment = _asyncFragment;
    if (loader == null || fragment == null) return;
    _asyncDebounceTimer?.cancel();
    final generation = ++_asyncGeneration;
    _asyncLoading = true;
    _asyncError = null;
    _recomputeCompletion();
    _runAsync(generation, fragment, loader);
  }

  void _clearAsync() {
    if (_asyncKey == null &&
        !_asyncLoading &&
        _asyncError == null &&
        _asyncGroups.isEmpty) {
      return;
    }
    _asyncDebounceTimer?.cancel();
    _asyncGeneration++;
    _asyncKey = null;
    _asyncFragment = null;
    _asyncLoader = null;
    _asyncGroups = const [];
    _asyncLoading = false;
    _asyncError = null;
  }

  /// Handles focus changes reported by the editor.
  void handleFocusChanged() {
    if (focusNode.hasFocus) {
      _isDismissed = false;
      _recomputeCompletion(resetHighlight: true);
    } else {
      _closeOverlay();
      _recomputeCompletion();
    }
  }

  void _recomputeCompletion({bool resetHighlight = false}) {
    final text = controller.text;
    final selection = controller.selection;
    final caret = selection.isValid
        ? selection.extentOffset.clamp(0, text.length)
        : text.length;
    final triggers = controller.triggers;
    final context = ldResolveMarkdownTriggerCompletion(
      text: text,
      caret: caret,
      triggers: triggers,
    );

    String? asyncKey;
    String? asyncFragment;
    LdTypeaheadAsyncSuggestionGroupSource? asyncLoader;
    if (context != null) {
      final trigger = context.trigger;
      final source = trigger?.asyncSuggestionGroups;
      if (trigger != null && source != null) {
        asyncKey =
            'trigger:${trigger.characters.join('|')}:${context.triggerCharacter}';
        asyncFragment = context.fragment;
        asyncLoader = source;
      }
    }

    final hasAsyncRequest =
        asyncKey != null && asyncFragment != null && asyncLoader != null;
    if (hasAsyncRequest && focusNode.hasFocus && isEnabled()) {
      _requestAsync(
        key: asyncKey,
        fragment: asyncFragment,
        loader: asyncLoader,
      );
    } else {
      _clearAsync();
    }

    final usesAsync =
        hasAsyncRequest &&
        _asyncKey == asyncKey &&
        _asyncFragment == asyncFragment;
    _usesAsyncSuggestions = usesAsync;
    final groups = ldBuildTypeaheadSuggestionGroups(
      context: context,
      query: controller.query,
      qualifiers: const [],
      asyncTriggerGroups: usesAsync
          ? _asyncGroups
          : const <LdTypeaheadSuggestionGroup>[],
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

  void _syncOverlay() {
    if (_disposed) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      if (_syncOverlayScheduled) return;
      _syncOverlayScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _syncOverlayScheduled = false;
        if (!_disposed) _syncOverlay();
      });
      return;
    }
    final shouldShow =
        focusNode.hasFocus &&
        isEnabled() &&
        !_isDismissed &&
        _context != null &&
        _hasMenuContent;
    if (!shouldShow) {
      _closeOverlay();
      return;
    }
    final anchorContext = anchorKey.currentContext;
    if (anchorContext == null) return;
    if (_overlayEntry == null) {
      final overlay = Overlay.maybeOf(anchorContext);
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
    _scheduleAnchorRectSync();
  }

  void _scheduleAnchorRectSync() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed || _overlayEntry == null) return;
      final rect = _computeAnchorRect();
      if (rect != null) {
        _anchorRectNotifier.value = rect;
      }
    });
  }

  /// Schedules a post-frame anchor sync from the editor's build phase.
  void scheduleAnchorSync() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed) return;
      if (_overlayEntry == null) {
        if (focusNode.hasFocus &&
            isEnabled() &&
            !_isDismissed &&
            _context != null &&
            _hasMenuContent) {
          _syncOverlay();
        }
        return;
      }
      final rect = _computeAnchorRect();
      if (rect != null) {
        _anchorRectNotifier.value = rect;
      }
    });
  }

  void _closeOverlay() {
    final entry = _overlayEntry;
    if (entry == null) return;
    _overlayEntry = null;
    entry.remove();
  }

  Rect? _computeAnchorRect() {
    final anchorContext = anchorKey.currentContext;
    if (anchorContext == null) return null;
    final editable = _findRenderEditable(
      anchorKey.currentContext?.findRenderObject(),
    );
    if (editable == null || !editable.hasSize) {
      return ldRectInOverlay(
        anchorContext,
        anchorContext.findRenderObject() as RenderBox?,
      );
    }
    final text = controller.text;
    final selection = controller.selection;
    final caret = (selection.isValid ? selection.extentOffset : text.length)
        .clamp(0, text.length);
    final local = editable.getLocalRectForCaret(TextPosition(offset: caret));
    final overlay = Overlay.maybeOf(anchorContext);
    final overlayBox = overlay?.context.findRenderObject() as RenderBox?;
    if (overlayBox == null) return null;
    final topLeft = editable.localToGlobal(local.topLeft, ancestor: overlayBox);
    return Rect.fromLTWH(topLeft.dx, topLeft.dy, local.width, local.height);
  }

  LdSuggestionMenuPosition _caretPosition(
    BuildContext overlayContext,
    Rect caretRect,
  ) {
    final screenWidth = MediaQuery.maybeOf(overlayContext)?.size.width ?? 360.0;
    const margin = 8.0;
    final maxWidth = math.max(120.0, screenWidth - 2 * margin);
    final box = anchorKey.currentContext?.findRenderObject() as RenderBox?;
    final fieldWidth = box != null && box.hasSize ? box.size.width : 320.0;
    final width = math.min(fieldWidth.clamp(200.0, 320.0).toDouble(), maxWidth);
    final maxLeft = math.max(margin, screenWidth - width - margin);
    final left = math.max(margin, math.min(caretRect.left, maxLeft));
    return LdSuggestionMenuPosition.caret(
      caretRect: caretRect,
      width: width,
      left: left,
    );
  }

  RenderEditable? _findRenderEditable(RenderObject? root) {
    if (root == null) return null;
    if (root is RenderEditable) return root;
    RenderEditable? found;
    root.visitChildren((child) {
      found ??= _findRenderEditable(child);
    });
    return found;
  }

  Widget _buildOverlay(BuildContext overlayContext) {
    final showsError = _usesAsyncSuggestions && _asyncError != null;
    final showsLoading = _usesAsyncSuggestions && _asyncLoading;
    return LdSuggestionOverlay(
      anchorRectListenable: _anchorRectNotifier,
      anchor: LdSuggestionAnchor.caret,
      positionBuilder: _caretPosition,
      onBarrierDismiss: _dismissMenu,
      suggestionsFocusNode: _suggestionsFocusNode,
      builder: (context) {
        final localizations = LiquidLocalizations.of(context);
        return TextFieldTapRegion(
          child: LdTypeaheadMenu(
            groups: _groups,
            highlightedIndex: _highlightedIndex,
            isLoading: showsLoading,
            errorMessage: showsError
                ? (errorMessage ?? localizations.couldNotLoadSuggestions)
                : null,
            loadingLabel: loadingLabel,
            retryLabel: retryLabel,
            onRetry: showsError ? _retryAsyncSuggestions : null,
            onSuggestionAccepted: _acceptSuggestion,
            onSuggestionHighlighted: _setHighlighted,
            onClose: _dismissMenu,
          ),
        );
      },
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

  void _acceptSuggestion(LdTypeaheadSuggestion suggestion) {
    final context = _context;
    if (context == null) return;
    final trigger = context.trigger;
    final character = context.triggerCharacter;
    if (trigger == null || character == null) return;
    final text = controller.text;
    final rangeStart = context.start.clamp(0, text.length);
    final rangeEnd = context.end.clamp(rangeStart, text.length);
    final formatted = trigger.formatSuggestion(suggestion, character);
    final trimmed = formatted.trimRight();
    if (trimmed.isEmpty) return;
    // Keep a trailing space outside any following closing emphasis delimiter
    // so the delimiter remains right-flanking and Markdown emphasis stays
    // intact, for example `**@ali**` becomes `**@alice** ` rather than
    // `**@alice **`.
    final closingEnd = _closingEmphasisDelimiterEnd(text, rangeEnd);
    final closingDelimiters = text.substring(rangeEnd, closingEnd);
    final rest = text.substring(closingEnd);
    final needsTrailingSpace = rest.isEmpty || rest[0].trim().isNotEmpty;
    final replacement =
        '$trimmed$closingDelimiters${needsTrailingSpace ? ' ' : ''}';
    final newText = text.replaceRange(rangeStart, closingEnd, replacement);
    final caret = rangeStart + replacement.length;
    _isDismissed = true;
    _accepting = true;
    try {
      controller.applyProgrammaticValue(
        TextEditingValue(
          text: newText,
          selection: TextSelection.collapsed(offset: caret),
          composing: TextRange.empty,
        ),
      );
    } finally {
      _accepting = false;
    }
    _syncOverlay();
  }

  /// Handles a text-input submit action from the editor.
  ///
  /// When the Suggestion Menu is visible this accepts the highlighted
  /// Suggestion, or retries a failed async request when the menu only shows an
  /// error, and returns `true` so the host does not treat the action as a
  /// submission. Returns `false` when the menu is closed so the host can submit.
  bool handleSubmitted() {
    if (!_isMenuVisible) return false;
    if (ldFlattenTypeaheadSuggestions(_groups).isNotEmpty) {
      _acceptHighlighted();
    } else if (_usesAsyncSuggestions && _asyncError != null) {
      _retryAsyncSuggestions();
    }
    return true;
  }

  /// Handles menu keyboard interaction before Markdown editor shortcuts.
  KeyEventResult handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (!_isMenuVisible) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      _dismissMenu();
      return KeyEventResult.handled;
    }
    if (ldFlattenTypeaheadSuggestions(_groups).isEmpty) {
      if (key == LogicalKeyboardKey.enter ||
          key == LogicalKeyboardKey.numpadEnter) {
        if (_usesAsyncSuggestions && _asyncError != null) {
          _retryAsyncSuggestions();
        }
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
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
    return KeyEventResult.ignored;
  }

  int _closingEmphasisDelimiterEnd(String text, int offset) {
    if (offset >= text.length) return offset;
    final character = text[offset];
    if (character != '*' && character != '_' && character != '~') {
      return offset;
    }
    var end = offset;
    while (end < text.length && text[end] == character) {
      end++;
    }
    if (end < text.length && _isDelimiterWordCharacter(text[end])) {
      return offset;
    }
    return end;
  }

  bool _isDelimiterWordCharacter(String character) {
    final code = character.codeUnitAt(0);
    final isDigit = code >= 0x30 && code <= 0x39;
    final isUnderscore = code == 0x5F;
    final isLetter = character.toLowerCase() != character.toUpperCase();
    return isDigit || isUnderscore || isLetter;
  }

  void dispose() {
    _disposed = true;
    _asyncDebounceTimer?.cancel();
    _asyncDebounceTimer = null;
    _asyncGeneration++;
    _closeOverlay();
    controller.removeListener(_handleControllerChanged);
    _anchorRectNotifier.dispose();
    _suggestionsFocusNode.dispose();
  }
}
