import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

import 'async_suggestions.dart';

/// Callback emitted by [LdTypeahead] with both raw Query text and its parsed
/// [LdQuery].
typedef LdTypeaheadQueryCallback = void Function(String text, LdQuery query);

/// Anchor mode for the [LdTypeahead] Suggestion Menu.
enum LdTypeaheadAnchor {
  /// Selects the anchor by completion context and viewport.
  ///
  /// When a soft keyboard is visible, or on a compact desktop viewport, the
  /// Suggestion Menu renders as a floating card above the keyboard area.
  /// Otherwise inline Triggers anchor to the caret and Qualifier contexts
  /// anchor below the field.
  auto,

  /// Positions the Suggestion Menu below the field.
  field,

  /// Positions the Suggestion Menu from the caret's line box.
  caret,

  /// Positions the Suggestion Menu as a floating card above the soft keyboard.
  keyboard,
}

/// A token-aware Typeahead field built on [LdInput] and
/// [LdQueryEditingController].
///
/// The field's editable text stays the canonical flat Query while Tokens are
/// highlighted by the controller's spans. On change and submit the host
/// receives both the raw [String] text and the parsed [LdQuery]. Core does not
/// evaluate Queries against app data.
///
/// While the field is focused, a [LdTypeaheadMenu] suggests matching
/// Qualifiers at fresh Tokens and their Values after `key:`. Values come from a
/// Qualifier's static list filtered locally or from its async source, which
/// receives the typed fragment and owns matching. Async requests debounce
/// (~200 ms), cancel stale responses, keep the previous list visible while
/// revalidating, and show a loading indicator plus an inline error with retry.
/// Accepting a Qualifier inserts `key:` and immediately shows its Values;
/// accepting a Value inserts `value ` and keeps the menu open for chaining.
/// An optional component-level free-text Suggestion Group renders as a
/// trailing group after matching Qualifiers and is hidden during an active
/// Qualifier context.
///
/// Inline [triggers] (for example `@`, `/`, or `#`) open a caret-anchored
/// Suggestion Menu positioned from the caret's line box. Accepting a Trigger
/// Suggestion inserts its formatted text plus a trailing space and closes the
/// menu; deleting the Trigger closes the menu and Backspace edits normally.
///
/// [anchor] defaults to [LdTypeaheadAnchor.auto], which anchors to a compact
/// floating card above the soft keyboard when a soft keyboard is visible or
/// the viewport is compact, and otherwise to the caret for inline Triggers or
/// below the field for Qualifiers. Hosts can force
/// [LdTypeaheadAnchor.field], [LdTypeaheadAnchor.caret], or
/// [LdTypeaheadAnchor.keyboard].
class LdTypeahead extends StatefulWidget {
  const LdTypeahead({
    super.key,
    this.controller,
    this.qualifiers,
    this.triggers,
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
    this.freeTextSuggestions,
    this.freeTextGroupTitle = 'Suggestions',
    this.freeTextGroupHint,
    this.anchor = LdTypeaheadAnchor.auto,
    this.keyboardHintHeader,
    this.loadingLabel,
    this.retryLabel,
    this.errorMessage,
  });

  /// Optional external controller. When omitted the field creates and owns one.
  final LdQueryEditingController? controller;

  /// Qualifiers used to parse, highlight, and complete Tokens.
  ///
  /// When non-null this list is assigned to the active controller. When null
  /// an external controller keeps its own qualifiers.
  final List<LdTypeaheadQualifier>? qualifiers;

  /// Inline Triggers that open a caret-anchored Suggestion Menu.
  ///
  /// When non-null this list is assigned to the active controller. When null
  /// an external controller keeps its own triggers.
  final List<LdTypeaheadTrigger>? triggers;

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

  /// Optional async source of Free text Suggestions.
  ///
  /// The source receives the typed fragment and owns matching. Its Suggestions
  /// render as a trailing Suggestion Group after matching Qualifiers at a
  /// fresh Token and are hidden during an active Qualifier context. Requests
  /// use the shared async pipeline: debounce (~200 ms), stale cancellation,
  /// stale-while-revalidate, loading indicator, and inline error with retry.
  final LdTypeaheadAsyncSuggestionSource? freeTextSuggestions;

  /// Title of the Free text Suggestion Group.
  final String freeTextGroupTitle;

  /// Optional hint header of the Free text Suggestion Group.
  final String? freeTextGroupHint;

  /// Anchor mode for the Suggestion Menu.
  ///
  /// Defaults to [LdTypeaheadAnchor.auto], which selects by completion context
  /// and viewport: keyboard-anchored when a soft keyboard is visible or the
  /// viewport is compact, otherwise caret-anchored for inline Triggers and
  /// field-anchored for Qualifiers. Set [LdTypeaheadAnchor.field],
  /// [LdTypeaheadAnchor.caret], or [LdTypeaheadAnchor.keyboard] to override
  /// the automatic choice.
  final LdTypeaheadAnchor anchor;

  /// Optional hint header shown above the keyboard-anchored Suggestion card.
  ///
  /// Ignored for other anchor modes.
  final String? keyboardHintHeader;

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

  @override
  State<LdTypeahead> createState() => _LdTypeaheadState();
}

class _LdTypeaheadState extends State<LdTypeahead> {
  late LdQueryEditingController _controller;
  late bool _ownsController;
  List<LdTypeaheadQualifier>? _externalControllerQualifiers;
  List<LdTypeaheadTrigger>? _externalControllerTriggers;
  late String _lastNotifiedText;

  late FocusNode _focusNode;
  late bool _ownsFocusNode;
  KeyEventResult Function(FocusNode, KeyEvent)? _previousOnKeyEvent;
  KeyEventResult Function(FocusNode, KeyEvent)? _installedKeyHandler;

  final GlobalKey _anchorKey = GlobalKey();
  final ValueNotifier<Rect?> _anchorRectNotifier = ValueNotifier(null);
  final FocusScopeNode _suggestionsFocusNode = FocusScopeNode();
  OverlayEntry? _overlayEntry;

  late final LdTypeaheadAsyncSuggestionController _asyncSuggestionsController;
  bool _usesAsyncSuggestions = false;

  List<LdTypeaheadSuggestionGroup> _groups = const [];
  LdTypeaheadCompletionContext? _context;
  int _highlightedIndex = 0;
  bool _isDismissed = false;
  bool _syncOverlayScheduled = false;
  String _lastText = '';
  Size? _lastMediaSize;
  EdgeInsets? _lastMediaViewInsets;

  @override
  void initState() {
    super.initState();
    _asyncSuggestionsController = LdTypeaheadAsyncSuggestionController();
    _asyncSuggestionsController.addListener(_handleAsyncSuggestionsChanged);
    _attachFocusNode(widget.focusNode);
    _attachController(widget.controller);
  }

  void _attachController(LdQueryEditingController? controller) {
    if (controller != null) {
      _controller = controller;
      _ownsController = false;
      _externalControllerQualifiers = controller.qualifiers;
      _externalControllerTriggers = controller.triggers;
      final qualifiers = widget.qualifiers;
      if (qualifiers != null) {
        _controller.qualifiers = qualifiers;
      }
      final triggers = widget.triggers;
      if (triggers != null) {
        _controller.triggers = triggers;
      }
    } else {
      _controller = LdQueryEditingController(
        qualifiers: widget.qualifiers ?? const [],
        triggers: widget.triggers ?? const [],
      );
      _ownsController = true;
      _externalControllerQualifiers = null;
      _externalControllerTriggers = null;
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
    } else {
      final qualifiers = _externalControllerQualifiers;
      if (qualifiers != null) {
        controller.qualifiers = qualifiers;
      }
      final triggers = _externalControllerTriggers;
      if (triggers != null) {
        controller.triggers = triggers;
      }
    }
    _externalControllerQualifiers = null;
    _externalControllerTriggers = null;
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
    var needsRecompute = false;
    if (widget.focusNode != oldWidget.focusNode) {
      _detachFocusNode(_focusNode);
      _attachFocusNode(widget.focusNode);
      needsRecompute = true;
    }
    if (widget.controller != oldWidget.controller) {
      final oldController = _controller;
      _detachController(oldController);
      _attachController(widget.controller);
    } else {
      final qualifiers = widget.qualifiers;
      if (qualifiers != oldWidget.qualifiers) {
        if (qualifiers != null) {
          _controller.qualifiers = qualifiers;
        } else if (_ownsController) {
          _controller.qualifiers = const [];
        } else {
          _controller.qualifiers = _externalControllerQualifiers ?? const <LdTypeaheadQualifier>[];
        }
      }
      final triggers = widget.triggers;
      if (triggers != oldWidget.triggers) {
        if (triggers != null) {
          _controller.triggers = triggers;
        } else if (_ownsController) {
          _controller.triggers = const [];
        } else {
          _controller.triggers = _externalControllerTriggers ?? const <LdTypeaheadTrigger>[];
        }
      }
    }
    if (widget.qualifierGroupTitle != oldWidget.qualifierGroupTitle ||
        widget.qualifierGroupHint != oldWidget.qualifierGroupHint ||
        widget.freeTextSuggestions != oldWidget.freeTextSuggestions ||
        widget.freeTextGroupTitle != oldWidget.freeTextGroupTitle ||
        widget.freeTextGroupHint != oldWidget.freeTextGroupHint) {
      needsRecompute = true;
    }
    if (needsRecompute) {
      _recomputeCompletion(resetHighlight: true);
    }
    if (widget.anchor != oldWidget.anchor ||
        widget.keyboardHintHeader != oldWidget.keyboardHintHeader ||
        widget.loadingLabel != oldWidget.loadingLabel ||
        widget.retryLabel != oldWidget.retryLabel ||
        widget.errorMessage != oldWidget.errorMessage) {
      _syncOverlay();
    }
  }

  @override
  void dispose() {
    _closeOverlay();
    _asyncSuggestionsController.removeListener(
      _handleAsyncSuggestionsChanged,
    );
    _asyncSuggestionsController.dispose();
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
    if (_isMenuVisible) {
      if (ldFlattenTypeaheadSuggestions(_groups).isNotEmpty) {
        _acceptHighlighted();
      } else if (_showsAsyncError) {
        _retryAsyncSuggestions();
      }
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
    _recomputeCompletion(
      resetHighlight: textChanged,
      textChanged: textChanged,
    );
  }

  void _handleFocusChanged() {
    if (!mounted) return;
    if (_focusNode.hasFocus) {
      _isDismissed = false;
      _recomputeCompletion(resetHighlight: true);
    } else {
      _closeOverlay();
      _recomputeCompletion();
    }
  }

  void _handleAsyncSuggestionsChanged() {
    if (!mounted) return;
    _recomputeCompletion();
  }

  void _recomputeCompletion({
    bool resetHighlight = false,
    bool textChanged = false,
  }) {
    final text = _controller.text;
    final selection = _controller.selection;
    final caret = selection.isValid
        ? selection.extentOffset.clamp(0, text.length)
        : text.length;
    final qualifiers = _controller.qualifiers;
    final triggers = _controller.triggers;
    final previousContext = _context;
    final context = LdTypeaheadCompletionContext.resolve(
      text: text,
      caret: caret,
      qualifiers: qualifiers,
      triggers: triggers,
    );
    if (textChanged &&
        previousContext?.type == LdTypeaheadCompletionType.trigger &&
        context?.type != LdTypeaheadCompletionType.trigger) {
      _isDismissed = true;
    }

    final freeTextSource = widget.freeTextSuggestions;
    String? asyncKey;
    String? asyncFragment;
    LdTypeaheadAsyncSuggestionSource? asyncLoader;
    LdTypeaheadAsyncSuggestionGroupSource? asyncGroupLoader;
    if (context != null) {
      switch (context.type) {
        case LdTypeaheadCompletionType.qualifier:
          if (freeTextSource != null) {
            asyncKey = 'freeText';
            asyncFragment = context.fragment;
            asyncLoader = freeTextSource;
          }
        case LdTypeaheadCompletionType.qualifierValue:
          final qualifier = context.qualifier;
          final source = qualifier?.asyncValueSuggestions;
          if (qualifier != null && source != null) {
            asyncKey = 'value:${qualifier.id}';
            asyncFragment = context.fragment;
            asyncLoader = source;
          }
        case LdTypeaheadCompletionType.trigger:
          final trigger = context.trigger;
          final source = trigger?.asyncSuggestionGroups;
          if (trigger != null && source != null) {
            asyncKey =
                'trigger:${trigger.characters.join('|')}:${context.triggerCharacter}';
            asyncFragment = context.fragment;
            asyncGroupLoader = source;
          }
      }
    }

    final hasAsyncRequest =
        asyncKey != null &&
        asyncFragment != null &&
        (asyncLoader != null || asyncGroupLoader != null);
    if (hasAsyncRequest && _focusNode.hasFocus && !widget.disabled) {
      if (asyncGroupLoader != null) {
        _asyncSuggestionsController.requestGroups(
          key: asyncKey,
          fragment: asyncFragment,
          loader: asyncGroupLoader,
        );
      } else {
        _asyncSuggestionsController.request(
          key: asyncKey,
          fragment: asyncFragment,
          loader: asyncLoader!,
        );
      }
    } else {
      _asyncSuggestionsController.clear();
    }

    final asyncState = _asyncSuggestionsController.state;
    final usesAsync =
        asyncKey != null &&
        asyncFragment != null &&
        _asyncSuggestionsController.isActiveFor(
          key: asyncKey,
          fragment: asyncFragment,
        );
    _usesAsyncSuggestions = usesAsync;
    final asyncSuggestions = usesAsync
        ? asyncState.suggestions
        : const <LdTypeaheadSuggestion>[];
    final showFreeText =
        context?.type == LdTypeaheadCompletionType.qualifier &&
        freeTextSource != null &&
        usesAsync;
    final groups = ldBuildTypeaheadSuggestionGroups(
      context: context,
      query: _controller.query,
      qualifiers: qualifiers,
      qualifierGroupTitle: widget.qualifierGroupTitle,
      qualifierGroupHint: widget.qualifierGroupHint,
      freeTextSuggestions: showFreeText ? asyncSuggestions : const [],
      freeTextGroupTitle: widget.freeTextGroupTitle,
      freeTextGroupHint: widget.freeTextGroupHint,
      asyncValueSuggestions:
          context?.type == LdTypeaheadCompletionType.qualifierValue &&
                  usesAsync
              ? asyncSuggestions
              : const [],
      asyncTriggerGroups:
          context?.type == LdTypeaheadCompletionType.trigger && usesAsync
              ? asyncState.groups
              : const [],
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

  bool get _showsAsyncError {
    if (!_usesAsyncSuggestions) return false;
    return _asyncSuggestionsController.state.hasError;
  }

  bool get _showsAsyncStatus {
    if (!_usesAsyncSuggestions) return false;
    final state = _asyncSuggestionsController.state;
    return state.isLoading || state.hasError;
  }

  bool get _hasMenuContent => _groups.isNotEmpty || _showsAsyncStatus;

  bool get _isMenuVisible => _overlayEntry != null && _hasMenuContent;

  void _syncOverlay() {
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      if (_syncOverlayScheduled) return;
      _syncOverlayScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _syncOverlayScheduled = false;
        if (mounted) _syncOverlay();
      });
      return;
    }
    final shouldShow =
        _focusNode.hasFocus && !widget.disabled && !_isDismissed && _hasMenuContent;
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
    _scheduleAnchorRectSync();
  }

  void _scheduleAnchorRectSync() {
    if (_anchorMode != LdSuggestionAnchor.caret) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _overlayEntry == null) return;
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

  static const double _compactViewportBreakpoint = 600;

  LdSuggestionAnchor get _anchorMode => _anchorModeFor(context);

  LdSuggestionAnchor _anchorModeFor(BuildContext context) {
    switch (widget.anchor) {
      case LdTypeaheadAnchor.auto:
        final mobile = LdTheme.maybeOf(context)?.platform.isMobile ?? false;
        final media = MediaQuery.maybeOf(context);
        if (media != null) {
          final keyboardVisible = media.viewInsets.bottom > 0;
          final compactViewport =
              media.size.shortestSide < _compactViewportBreakpoint;
          if (keyboardVisible || (!mobile && compactViewport)) {
            return LdSuggestionAnchor.keyboard;
          }
        } else if (mobile) {
          return LdSuggestionAnchor.keyboard;
        }
        return _context?.type == LdTypeaheadCompletionType.trigger
            ? LdSuggestionAnchor.caret
            : LdSuggestionAnchor.field;
      case LdTypeaheadAnchor.field:
        return LdSuggestionAnchor.field;
      case LdTypeaheadAnchor.caret:
        return LdSuggestionAnchor.caret;
      case LdTypeaheadAnchor.keyboard:
        return LdSuggestionAnchor.keyboard;
    }
  }

  Rect? _computeAnchorRect() {
    if (_anchorMode == LdSuggestionAnchor.caret) {
      final caretRect = _computeCaretRect();
      if (caretRect != null) return caretRect;
    }
    final box = _anchorKey.currentContext?.findRenderObject() as RenderBox?;
    return ldRectInOverlay(context, box);
  }

  Rect? _computeCaretRect() {
    final editable = _findRenderEditable(
      _anchorKey.currentContext?.findRenderObject(),
    );
    if (editable == null || !editable.hasSize) return null;
    final text = _controller.text;
    final selection = _controller.selection;
    final caret = (selection.isValid ? selection.extentOffset : text.length)
        .clamp(0, text.length);
    final local = editable.getLocalRectForCaret(TextPosition(offset: caret));
    final overlay = Overlay.maybeOf(context);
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
    final box = _anchorKey.currentContext?.findRenderObject() as RenderBox?;
    final fieldWidth = box != null && box.hasSize ? box.size.width : 320.0;
    final width = math.min(
      fieldWidth.clamp(200.0, 320.0).toDouble(),
      maxWidth,
    );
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
    final asyncState = _asyncSuggestionsController.state;
    final showsError = _usesAsyncSuggestions && asyncState.hasError;
    final showsLoading = _usesAsyncSuggestions && asyncState.isLoading;
    final anchor = _anchorModeFor(overlayContext);
    final caretAnchor = anchor == LdSuggestionAnchor.caret;
    final keyboardAnchor = anchor == LdSuggestionAnchor.keyboard;
    final maxHeight = keyboardAnchor
        ? LdTypeaheadMenu.keyboardMaxHeight
        : LdSuggestionMenu.defaultMaxHeight;
    return LdSuggestionOverlay(
      anchorRectListenable: _anchorRectNotifier,
      anchor: anchor,
      positionBuilder: caretAnchor
          ? (context, caretRect) => _caretPosition(context, caretRect)
          : null,
      maxHeight: maxHeight,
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
                ? (widget.errorMessage ?? localizations.couldNotLoadSuggestions)
                : null,
            loadingLabel: widget.loadingLabel,
            retryLabel: widget.retryLabel,
            onRetry: showsError ? _retryAsyncSuggestions : null,
            hintHeader: keyboardAnchor ? widget.keyboardHintHeader : null,
            maxHeight: maxHeight,
            onSuggestionAccepted: _acceptSuggestion,
            onSuggestionHighlighted: _setHighlighted,
            onClose: _dismissMenu,
          ),
        );
      },
    );
  }

  void _retryAsyncSuggestions() {
    _asyncSuggestionsController.retry();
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
    if (value != null) return null;
    for (final qualifier in _controller.qualifiers) {
      if (qualifier.displayLabel == suggestion.title) return qualifier;
    }
    return null;
  }

  String _formatFreeTextSuggestion(LdTypeaheadSuggestion suggestion) {
    final value = suggestion.value;
    if (value != null) return value.toString();
    return suggestion.filterText ?? suggestion.title;
  }

  void _acceptSuggestion(LdTypeaheadSuggestion suggestion) {
    final context = _context;
    if (context == null) return;
    final text = _controller.text;
    final rangeStart = context.start.clamp(0, text.length);
    final rangeEnd = context.end.clamp(rangeStart, text.length);
    final String replacement;
    var dismissAfterAccept = false;
    switch (context.type) {
      case LdTypeaheadCompletionType.qualifier:
        final qualifier = _qualifierForSuggestion(suggestion);
        if (qualifier != null) {
          replacement = '${context.isNegated ? '-' : ''}${qualifier.id}:';
        } else {
          final rawText = _formatFreeTextSuggestion(suggestion);
          if (rawText.isEmpty) return;
          replacement = '${context.isNegated ? '-' : ''}$rawText ';
          dismissAfterAccept = true;
        }
      case LdTypeaheadCompletionType.qualifierValue:
        final qualifier = context.qualifier;
        if (qualifier == null) return;
        final rawValue = qualifier.formatSuggestionValue(suggestion);
        replacement =
            '${context.isNegated ? '-' : ''}${qualifier.id}:${LdQuery.serializeValue(rawValue)} ';
      case LdTypeaheadCompletionType.trigger:
        final trigger = context.trigger;
        final character = context.triggerCharacter;
        if (trigger == null || character == null) return;
        final formatted = trigger.formatSuggestion(suggestion, character);
        final trimmed = formatted.trimRight();
        if (trimmed.isEmpty) return;
        replacement = '$trimmed ';
        dismissAfterAccept = true;
    }
    final newText = text.replaceRange(rangeStart, rangeEnd, replacement);
    final caret = rangeStart + replacement.length;
    _isDismissed = false;
    _controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: caret),
      composing: TextRange.empty,
    );
    if (dismissAfterAccept) {
      _isDismissed = true;
      _syncOverlay();
    }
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
    if (key == LogicalKeyboardKey.escape) {
      _dismissMenu();
      return KeyEventResult.handled;
    }
    if (ldFlattenTypeaheadSuggestions(_groups).isEmpty) {
      if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
        if (_showsAsyncError) {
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

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.maybeOf(context);
    final mediaMetricsChanged = mediaQuery != null &&
        (_lastMediaSize != mediaQuery.size ||
            _lastMediaViewInsets != mediaQuery.viewInsets);
    if (mediaQuery != null) {
      _lastMediaSize = mediaQuery.size;
      _lastMediaViewInsets = mediaQuery.viewInsets;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_overlayEntry != null) {
        if (mediaMetricsChanged) {
          _syncOverlay();
        } else {
          final rect = _computeAnchorRect();
          if (rect != null) {
            _anchorRectNotifier.value = rect;
          }
        }
      } else if (_focusNode.hasFocus &&
          !_isDismissed &&
          _hasMenuContent &&
          !widget.disabled) {
        _syncOverlay();
      }
    });

    return KeyedSubtree(
      key: _anchorKey,
      child: LdInput(
        key: ValueKey((_controller, _focusNode)),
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
