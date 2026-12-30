import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/src/bubbles/agent_activity_group.dart';
import 'package:liquid_flutter_ai/src/bubbles/agent_markdown.dart';
import 'package:liquid_flutter_ai/src/bubbles/approval.dart';
import 'package:liquid_flutter_ai/src/bubbles/reasoning.dart';
import 'package:liquid_flutter_ai/src/bubbles/system_prompt.dart';
import 'package:liquid_flutter_ai/src/bubbles/tool_call.dart';
import 'package:liquid_flutter_ai/src/bubbles/turn_error.dart';
import 'package:liquid_flutter_ai/src/bubbles/user_bubble.dart';
import 'package:liquid_flutter_ai/src/compaction/compaction_hint.dart';
import 'package:liquid_flutter_ai/src/conversation/approval_actions.dart';
import 'package:liquid_flutter_ai/src/conversation/conversation_controller.dart';
import 'package:liquid_flutter_ai/src/conversation/appear.dart';
import 'package:liquid_flutter_ai/src/conversation/group_items.dart';
import 'package:liquid_flutter_ai/src/conversation/new_messages_indicator.dart';
import 'package:liquid_flutter_ai/src/models/conversation_item.dart';
import 'package:liquid_flutter_ai/src/models/outgoing.dart';
import 'package:liquid_flutter_ai/src/send/outgoing_scope.dart';
import 'package:liquid_flutter_md/liquid_flutter_md.dart';
import 'package:provider/provider.dart';
import 'package:scroll_velocity_notifier/scroll_velocity_notifier.dart';

typedef LdConversationItemBuilder =
    Widget Function(
      BuildContext context,
      LdConversationItem item,
      bool isSingleton,
    );

typedef LdConversationGroupBuilder =
    Widget Function(
      BuildContext context,
      LdConversationVisualGroup group,
      LdConversationItemBuilder itemBuilder,
    );

/// Builds a custom tool-call row that replaces [LdToolCallCard].
typedef LdToolCallRowBuilder = Widget Function(BuildContext context);

/// A custom tool-call row and how it participates in activity grouping.
class LdToolCallOverride {
  /// Builds the row that replaces [LdToolCallCard].
  final LdToolCallRowBuilder builder;

  /// Whether the tool call is rendered as its own row outside activity groups.
  ///
  /// Defaults to false so the tool call participates in the normal activity
  /// group, like any other tool call.
  final bool pinned;

  const LdToolCallOverride({required this.builder, this.pinned = false});
}

/// Return non-null to replace [LdToolCallCard]. The returned override's
/// [LdToolCallOverride.pinned] flag declares whether the item stays a singleton
/// row or folds into the normal activity group. Invoked for every
/// [LdToolCallItem] regardless of [LdToolCallStatus] — including pending/running
/// (e.g. inline subagents).
typedef LdToolCallOverrideResolver =
    LdToolCallOverride? Function(LdToolCallItem item);

/// Groups transcript items for display. Receives the items and the resolved
/// predicate telling whether a tool call must stay a singleton row outside
/// activity groups.
typedef LdConversationGrouper =
    List<LdConversationVisualGroup> Function(
      List<LdConversationItem> items,
      bool Function(LdToolCallItem item) pinToolCall,
    );

typedef LdToolCallPressedCallback =
    void Function(BuildContext context, LdToolCallItem item);

/// Chronological conversation list (oldest at the top, newest at the bottom).
///
/// The list auto-scrolls to the newest content while the user is at (or near)
/// the bottom, and leaves the scroll position alone once they have scrolled up.
/// This avoids the index-jump behavior of a `reverse: true` list, where new
/// content inserted near the anchor shifts whatever the user is reading.
///
/// When [dismissKeyboardOnFling] is true (default), a fast downward fling
/// (scrolling toward older messages) moves focus into an empty [FocusScope]
/// so the compose field loses focus and the soft keyboard dismisses. An
/// upward jump, such as pinning to the newest message when the keyboard
/// opens, does not dismiss.
class LdConversation extends StatefulWidget {
  /// Host-owned transcript controller. The widget listens for state changes
  /// and bridges controller events to generic feedback cues.
  final LdConversationController controller;
  final bool group;
  final LdConversationGrouper? grouper;
  final LdConversationItemBuilder? itemBuilder;
  final LdConversationGroupBuilder? groupBuilder;

  /// When non-null for a tool call, replaces [LdToolCallCard]. The override's
  /// [LdToolCallOverride.pinned] flag declares whether that item stays pinned
  /// outside activity groups or participates in the normal activity group.
  /// Resolved into the `pinToolCall` predicate passed to the grouper.
  final LdToolCallOverrideResolver? toolCallOverride;

  /// Host handlers for pending approvals. Wired into [LdApprovalCard] by
  /// [defaultItemBuilder] when [itemBuilder] is null (or when a custom
  /// [itemBuilder] forwards [approval] to [defaultItemBuilder]).
  final LdConversationApprovalActions? approval;

  /// Custom tool-call tap handler. When null, [LdToolCallCard] opens the
  /// built-in detail modal.
  final LdToolCallPressedCallback? onToolCallPressed;

  /// Builds a widget for parsed references in user and agent transcript items.
  ///
  /// Forwarded to [defaultItemBuilder] and, when [itemBuilder] is null (or
  /// forwards it), to [LdUserBubble] and [LdAgentMarkdownReply], which default
  /// to `LdReferenceChip` when this is null.
  final Widget? Function(BuildContext context, LdReference reference)?
  referenceBuilder;

  /// Called when a rendered reference in a user or agent transcript item is
  /// tapped. Forwarded alongside [referenceBuilder].
  final void Function(LdReference reference)? onReferenceTap;

  /// Called when a text selection in an agent markdown item is captured as a
  /// quoted-text reference.
  ///
  /// Agent markdown items are wired automatically with their item id as the
  /// reference's `messageId`.
  final ValueChanged<LdTextReference>? onAddReference;

  /// When set and greater than 0, items before this index are hidden until the
  /// user reveals them via the built-in control at the oldest end of the list.
  final int? hideBeforeIndex;

  final Widget? empty;
  final Widget? header;
  final Widget? footer;
  final ScrollController? scrollController;
  final EdgeInsetsGeometry? padding;

  /// Whether the floating new-messages indicator is shown. Defaults to true.
  ///
  /// When false, agent items appended while the reader is scrolled away from
  /// the bottom are not counted, and no indicator — built-in or
  /// [newMessagesBuilder] — renders in any scenario. Transcript scrolling,
  /// auto-follow, and pinning are unaffected. The tracked tail keeps
  /// advancing while disabled, so re-enabling the indicator never
  /// retroactively counts items appended during the disabled period.
  ///
  /// Turning the flag off also clears any pending count, so re-enabling the
  /// indicator never shows a stale count from before it was disabled.
  final bool showNewMessagesIndicator;

  /// Replaces the built-in new-messages pill with a custom widget.
  ///
  /// The builder is invoked only while the pending count of new agent items
  /// is greater than zero, and receives that count plus a tap callback that
  /// scrolls to the newest content, re-pins the transcript to the bottom, and
  /// clears the count — the same behavior as tapping the built-in pill.
  /// Returning an empty widget (e.g. `SizedBox.shrink()`) suppresses the
  /// indicator without affecting scrolling.
  ///
  /// Ignored while [showNewMessagesIndicator] is false. When null, the
  /// built-in pill is used.
  final LdConversationNewMessagesBuilder? newMessagesBuilder;

  /// Steal focus from the compose field on a fast downward fling.
  final bool dismissKeyboardOnFling;

  const LdConversation({
    super.key,
    required this.controller,
    this.group = true,
    this.grouper,
    this.itemBuilder,
    this.groupBuilder,
    this.toolCallOverride,
    this.approval,
    this.onToolCallPressed,
    this.referenceBuilder,
    this.onReferenceTap,
    this.onAddReference,
    this.hideBeforeIndex,
    this.empty,
    this.header,
    this.footer,
    this.scrollController,
    this.padding,
    this.showNewMessagesIndicator = true,
    this.newMessagesBuilder,
    this.dismissKeyboardOnFling = true,
  });

  /// Default item → widget mapping. Exposed so custom [groupBuilder]s can
  /// delegate singleton rendering back to the standard bubbles.
  static Widget defaultItemBuilder(
    BuildContext context,
    LdConversationItem item,
    bool isSingleton, {
    LdConversationApprovalActions? approval,
    LdToolCallOverrideResolver? toolCallOverride,
    LdToolCallPressedCallback? onToolCallPressed,
    Widget? Function(BuildContext context, LdReference reference)?
    referenceBuilder,
    void Function(LdReference reference)? onReferenceTap,
    ValueChanged<LdTextReference>? onAddReference,
  }) {
    // True only for pieces appended after the transcript was first shown.
    final isNew = LdConversationEntrance.isNewOf(context);

    return switch (item) {
      LdSystemPromptItem() => LdSystemPromptCard(
        item: item,
        animateAppear: isNew,
      ),
      LdCompactionSummaryItem() => LdCompactionSummaryRow(
        item: item,
        animateAppear: isNew,
      ),
      LdUserMessageItem() => LdUserBubble(
        text: item.text,
        attachments: item.attachments,
        delivery: item.delivery,
        deliveryError: item.deliveryError,
        onRetry: () =>
            LdOutgoingScope.maybeOf(context, listen: false)?.retry(item.id),
        onRetryAttachment: (attachmentId) => LdOutgoingScope.maybeOf(
          context,
          listen: false,
        )?.retryMessageAttachment(item.id, attachmentId),
        onSendNow: () => LdOutgoingScope.maybeOf(
          context,
          listen: false,
        )?.sendQueuedNow(item.id),
        referenceBuilder: referenceBuilder,
        onReferenceTap: onReferenceTap,
      ),
      LdAgentMarkdownItem(
        markdown: final markdown,
        isStreaming: final isStreaming,
      ) =>
        LdAgentMarkdownReply(
          markdown: markdown,
          isStreaming: isStreaming,
          animateAppear: isNew,
          referenceBuilder: referenceBuilder,
          onReferenceTap: onReferenceTap,
          onAddReference: onAddReference,
          messageId: item.id,
        ),
      LdToolCallItem() =>
        toolCallOverride?.call(item)?.builder(context) ??
            LdToolCallCard(
              item: item,
              animateAppear: isNew,
              onPressed: onToolCallPressed == null
                  ? null
                  : () => onToolCallPressed(context, item),
            ),
      LdApprovalItem() => LdApprovalCard(
        item: item,
        animateAppear: isNew,
        onApprove: approval?.onApprove == null
            ? null
            : () => approval!.onApprove!(item),
        onDeny: approval?.onDeny == null ? null : () => approval!.onDeny!(item),
        onApproveWithRule: approval?.onApproveWithRule == null
            ? null
            : (result) => approval!.onApproveWithRule!(item, result),
        seedRule: approval?.seedRuleFor?.call(item),
      ),
      LdReasoningItem() => LdReasoningCard(
        item: item,
        isSingleton: isSingleton,
      ),
      LdTurnErrorItem() => LdTurnErrorCard(item: item),
      // Apps render inline GenUI surfaces via their own itemBuilder (they own
      // the surface manager); the default is a no-op placeholder.
      LdGenuiSurfaceItem() => const SizedBox.shrink(),
    };
  }

  /// Default group → widget mapping, delegating singleton items to
  /// [defaultItemBuilder] (or a caller-provided [resolvedItemBuilder]).
  static Widget defaultGroupBuilder(
    BuildContext context,
    LdConversationVisualGroup group,
    LdConversationItemBuilder resolvedItemBuilder,
  ) {
    return switch (group) {
      LdConversationSingletonGroup(item: final item) => resolvedItemBuilder(
        context,
        item,
        true,
      ),
      LdConversationActivityGroup() => LdAgentActivityGroup(
        group: group,
        isActive: group.isActive,
        itemBuilder: (context, item, isSingleton) =>
            resolvedItemBuilder(context, item, isSingleton),
      ),
    };
  }

  @override
  State<LdConversation> createState() => _LdConversationState();
}

class _LdConversationState extends State<LdConversation> {
  /// Distance from the bottom (in logical pixels) within which the list
  /// re-pins to the newest content when it grows.
  static const _bottomPinThreshold = 80.0;

  final FocusScopeNode _focusScopeNode = FocusScopeNode();

  /// Match mo conversation list: only dismiss on a decisive fling.
  static const _flingVelocityThreshold = 20.0;
  static const _flingScrollDeltaThreshold = 30.0;

  /// Owns the new-messages tracking and indicator state, provided to the
  /// standalone [LdConversationNewMessagesIndicator] via `Provider`.
  late final LdConversationNewMessagesController _newMessages;

  /// Owns the list's [ScrollController] when the caller does not provide one.
  /// A [_BottomAnchoredScrollController] starts the non-reversed list at the
  /// bottom so a conversation opens on its newest messages without a jump.
  ScrollController? _ownedController;

  /// Whether the viewport is at (or near) the bottom and should follow new
  /// content. Cleared when the user scrolls away from the bottom.
  bool _pinnedToBottom = true;

  var _historyRevealed = false;

  /// Item ids appended by a running turn whose entrance animation should play
  /// once. Seeded transcript items and history loaded after mount stay out of
  /// this set so they render immediately.
  final Set<String> _newItemIds = <String>{};

  /// Transcript items observed at the last change, used to detect append-only
  /// suffix growth without relying on widget update diffs.
  late List<LdConversationItem> _trackedItems;

  /// Whether the transcript has shown content at least once. Everything in the
  /// first non-empty transcript is treated as existing history.
  var _itemsSeeded = false;

  StreamSubscription<LdConversationEvent>? _controllerEventsSub;

  List<LdConversationItem> get _items => widget.controller.items;

  ScrollController get _scrollController =>
      widget.scrollController ??
      (_ownedController ??= _BottomAnchoredScrollController());

  @override
  void initState() {
    super.initState();
    _trackedItems = _items;
    _itemsSeeded = _items.isNotEmpty;
    _newMessages =
        LdConversationNewMessagesController(
            attachedScrollPosition: _attachedScrollPosition,
            onAtBottom: _markAtBottom,
          )
          ..updateConfig(
            enabled: widget.showNewMessagesIndicator,
            builder: widget.newMessagesBuilder,
          )
          ..updateItems(_items, pinnedToBottom: true);
    _attachController();
  }

  @override
  void dispose() {
    _detachController();
    _focusScopeNode.dispose();
    _newMessages.dispose();
    _ownedController?.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant LdConversation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hideBeforeIndex != widget.hideBeforeIndex) {
      _historyRevealed = false;
    }
    if (oldWidget.controller != widget.controller) {
      _detachController(oldWidget.controller);
      _attachController();
      _trackNewItems(oldWidget.controller.items, _items);
      _trackedItems = _items;
    }
    _newMessages.updateConfig(
      enabled: widget.showNewMessagesIndicator,
      builder: widget.newMessagesBuilder,
    );
    _newMessages.updateItems(_items, pinnedToBottom: _pinnedToBottom);
  }

  void _attachController() {
    widget.controller.addListener(_handleControllerChanged);
    _controllerEventsSub = widget.controller.events.listen(
      _handleControllerEvent,
    );
  }

  void _detachController([LdConversationController? controller]) {
    final target = controller ?? widget.controller;
    target.removeListener(_handleControllerChanged);
    unawaited(_controllerEventsSub?.cancel());
    _controllerEventsSub = null;
  }

  void _handleControllerChanged() {
    if (!mounted) {
      return;
    }
    _trackNewItems(_trackedItems, _items);
    _trackedItems = _items;
    _newMessages.updateItems(_items, pinnedToBottom: _pinnedToBottom);
    setState(() {});
  }

  void _handleControllerEvent(LdConversationEvent event) {
    if (!mounted) {
      return;
    }
    switch (event) {
      case LdPieceAppended(:final item):
        if (item is LdApprovalItem && item.status == LdApprovalStatus.pending) {
          unawaited(LdFeedback.emit(context, LdFeedbackEvent.thump));
        }
      case LdTurnFinished(:final cancelled):
        if (!cancelled) {
          unawaited(LdFeedback.emit(context, LdFeedbackEvent.thump));
        }
    }
  }

  /// Marks pieces appended at the end of the transcript as new for one frame.
  ///
  /// Only append-only growth over a non-empty transcript animates. A first
  /// non-empty list (async load), pieces appended after a clear, history
  /// prepended above the transcript, reorders, and whole-transcript swaps all
  /// render immediately.
  void _trackNewItems(
    List<LdConversationItem> oldItems,
    List<LdConversationItem> newItems,
  ) {
    if (!_itemsSeeded) {
      if (newItems.isNotEmpty) {
        _itemsSeeded = true;
      }
      return;
    }
    if (oldItems.isEmpty || newItems.length <= oldItems.length) {
      return;
    }
    for (var i = 0; i < oldItems.length; i++) {
      if (oldItems[i].id != newItems[i].id) {
        return;
      }
    }
    final added = <String>{
      for (var i = oldItems.length; i < newItems.length; i++) newItems[i].id,
    };
    if (added.isEmpty) {
      return;
    }
    _newItemIds.addAll(added);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _newItemIds.removeAll(added);
    });
  }

  int get _effectiveHideBefore {
    final hide = widget.hideBeforeIndex;
    if (hide == null || hide <= 0 || _historyRevealed) {
      return 0;
    }
    return hide.clamp(0, _items.length);
  }

  List<LdConversationItem> get _visibleItems {
    final hide = _effectiveHideBefore;
    if (hide <= 0) {
      return _items;
    }
    return _items.sublist(hide);
  }

  int get _hiddenCount => _effectiveHideBefore;

  bool get _showRevealControl => _hiddenCount > 0;

  /// The list's live [ScrollPosition], or `null` when the controller has no
  /// attached position or that position has no content dimensions yet (e.g.
  /// before the first layout).
  ScrollPosition? _attachedScrollPosition() {
    final controller = _scrollController;
    if (!controller.hasClients) {
      return null;
    }
    final position = controller.position;
    if (!position.hasContentDimensions) {
      return null;
    }
    return position;
  }

  /// Jumps to the newest content when the list is pinned to the bottom.
  ///
  /// Called after the list's dimensions change (new items, streaming text, or
  /// a viewport resize such as the keyboard opening) so the viewport follows
  /// content growth the way a reversed list would — but without shifting the
  /// user's position once they have scrolled up.
  void _pinToBottom() {
    if (!mounted || !_pinnedToBottom) {
      return;
    }
    final position = _attachedScrollPosition();
    if (position == null) {
      return;
    }
    final target = position.maxScrollExtent;
    if ((position.pixels - target).abs() > 0.5) {
      _scrollController.jumpTo(target);
    }
  }

  /// Re-pins the list to the bottom when the new-messages tap-to-newest
  /// gesture lands. The controller clears the pending count alongside this.
  void _markAtBottom() {
    _pinnedToBottom = true;
    _pinToBottom();
  }

  /// Tracks whether the viewport is at (or near) the bottom. Any pixel change
  /// that leaves the bottom band unpins the list until the user returns.
  /// Reaching the bottom band also clears the pending new-messages count —
  /// unless the tap-to-newest animation is still running, which clears the
  /// count itself on arrival.
  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    final metrics = notification.metrics;
    final pinned =
        metrics.maxScrollExtent - metrics.pixels <= _bottomPinThreshold;
    _pinnedToBottom = pinned;
    _newMessages.onPinnedToBottomChanged(pinned);
    return false;
  }

  /// Dismisses the soft keyboard on a decisive downward fling (pixels
  /// decreasing, toward older messages). A jump toward the bottom — the
  /// list pinning when the keyboard opens — has the opposite sign and is
  /// ignored.
  bool _onFlingNotification(ScrollNotification notification, double velocity) {
    if (!widget.dismissKeyboardOnFling) {
      return false;
    }
    if (notification is! ScrollUpdateNotification) {
      return false;
    }
    final scrollDelta = notification.scrollDelta ?? 0;
    if (velocity < -_flingVelocityThreshold &&
        scrollDelta < -_flingScrollDeltaThreshold) {
      _focusScopeNode.requestFocus();
    }
    return false;
  }

  double _lastMaxScrollExtent = -1;

  /// Re-pins after the list's content or viewport dimensions change.
  bool _handleScrollMetrics(ScrollMetricsNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    if (_pinnedToBottom &&
        notification.metrics.maxScrollExtent != _lastMaxScrollExtent) {
      _lastMaxScrollExtent = notification.metrics.maxScrollExtent;
      _pinToBottom();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) {
      return ChangeNotifierProvider<LdConversationController>.value(
        value: widget.controller,
        child: widget.empty ?? const SizedBox.shrink(),
      );
    }

    final approval = widget.approval;
    final toolCallOverride = widget.toolCallOverride;
    final onToolCallPressed = widget.onToolCallPressed;
    final referenceBuilder = widget.referenceBuilder;
    final onReferenceTap = widget.onReferenceTap;
    final onAddReference = widget.onAddReference;

    Widget resolvedItemBuilder(
      BuildContext context,
      LdConversationItem item,
      bool isSingleton,
    ) {
      return LdConversationEntrance(
        isNew: _newItemIds.contains(item.id),
        child: Builder(
          builder: (context) {
            if (item is LdToolCallItem) {
              final override = toolCallOverride?.call(item);
              if (override != null) {
                return override.builder(context);
              }
            }
            if (widget.itemBuilder != null) {
              return widget.itemBuilder!(context, item, isSingleton);
            }
            return LdConversation.defaultItemBuilder(
              context,
              item,
              isSingleton,
              approval: approval,
              toolCallOverride: toolCallOverride,
              onToolCallPressed: onToolCallPressed,
              referenceBuilder: referenceBuilder,
              onReferenceTap: onReferenceTap,
              onAddReference: onAddReference,
            );
          },
        ),
      );
    }

    // Queued user messages stay pinned below the streamed turn, regardless of
    // where the host inserted them in the transcript.
    final queuedItems = <LdConversationItem>[];
    final pendingItems = <LdConversationItem>[];
    for (final item in _visibleItems) {
      if (item is LdUserMessageItem &&
          item.delivery == LdMessageDelivery.queued) {
        queuedItems.add(item);
      } else {
        pendingItems.add(item);
      }
    }

    bool pinToolCall(LdToolCallItem item) =>
        toolCallOverride?.call(item)?.pinned ?? false;

    final List<LdConversationVisualGroup> visualGroups;
    if (!widget.group) {
      visualGroups = pendingItems
          .map<LdConversationVisualGroup>(LdConversationSingletonGroup.new)
          .toList();
    } else if (widget.grouper != null) {
      visualGroups = widget.grouper!(pendingItems, pinToolCall);
    } else {
      visualGroups = groupConversationItems(
        pendingItems,
        pinToolCall: pinToolCall,
      );
    }

    // Items arrive oldest → newest and render top → bottom; the list auto-pins
    // to the newest content while the user is at (or near) the bottom.
    final displayGroups = <LdConversationVisualGroup>[
      ...visualGroups,
      for (final item in queuedItems) LdConversationSingletonGroup(item),
    ];

    final showReveal = _showRevealControl;
    final hasHostHeader = widget.header != null;
    final hasOldestChrome = showReveal || hasHostHeader;
    final hasFooter = widget.footer != null;
    final oldestChromeOffset = hasOldestChrome ? 1 : 0;
    final itemCount =
        oldestChromeOffset + displayGroups.length + (hasFooter ? 1 : 0);

    Widget buildOldestChrome() {
      final children = <Widget>[
        if (showReveal) _buildRevealControl(context),
        if (hasHostHeader) widget.header!,
      ];
      if (children.length == 1) {
        return children.single;
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ).spaceS();
    }

    Widget buildRow(BuildContext context, int index) {
      if (hasOldestChrome && index == 0) {
        return KeyedSubtree(
          key: const ValueKey('ld-conversation-header'),
          child: buildOldestChrome(),
        );
      }

      final groupIndex = index - oldestChromeOffset;
      if (groupIndex < displayGroups.length) {
        final visualGroup = displayGroups[groupIndex];
        final child = widget.groupBuilder != null
            ? widget.groupBuilder!(context, visualGroup, resolvedItemBuilder)
            : LdConversation.defaultGroupBuilder(
                context,
                visualGroup,
                resolvedItemBuilder,
              );
        return KeyedSubtree(key: ValueKey(visualGroup.key), child: child);
      }

      return KeyedSubtree(
        key: const ValueKey('ld-conversation-footer'),
        child: widget.footer!,
      );
    }

    Widget body = LdScaffoldBody(
      itemCount: itemCount,
      addContainer: true,
      itemBuilder: buildRow,
      findChildIndexCallback: (key) {
        if (key is! ValueKey<String>) {
          return null;
        }
        final id = key.value;
        if (hasOldestChrome && id == 'ld-conversation-header') {
          return 0;
        }
        if (hasFooter && id == 'ld-conversation-footer') {
          return itemCount - 1;
        }
        final groupIndex = displayGroups.indexWhere((g) => g.key == id);
        if (groupIndex < 0) {
          return null;
        }
        return groupIndex + oldestChromeOffset;
      },
      scrollController: _scrollController,
      minimumPadding: widget.padding?.resolve(Directionality.of(context)),
    );

    // The standalone new-messages indicator consumes its state from the
    // controller through Provider and overlays the list without affecting its
    // layout.
    body = Stack(
      children: [
        body,
        ChangeNotifierProvider<LdConversationNewMessagesController>.value(
          value: _newMessages,
          child: const LdConversationNewMessagesIndicator(),
        ),
      ],
    );

    body = NotificationListener<ScrollMetricsNotification>(
      onNotification: _handleScrollMetrics,
      child: NotificationListener<ScrollNotification>(
        onNotification: _handleScrollNotification,
        child: body,
      ),
    );

    return ChangeNotifierProvider<LdConversationController>.value(
      value: widget.controller,
      child: ScrollVelocityNotifier(
        onNotification: _onFlingNotification,
        child: FocusScope(node: _focusScopeNode, child: body),
      ),
    );
  }

  Widget _buildRevealControl(BuildContext context) {
    final count = _hiddenCount;
    final label = count == 1
        ? 'Show 1 earlier message'
        : 'Show $count earlier messages';

    return Center(
      child: LdButton.ghost(
        size: LdSize.s,
        onPressed: () {
          setState(() => _historyRevealed = true);
        },
        child: Text(label),
      ),
    );
  }
}

/// A [ScrollController] whose position starts at the bottom on its first
/// layout, so a non-reversed conversation list opens on its newest messages
/// without a visible jump.
///
/// Standard offset restoration still applies when a previous position exists;
/// only a freshly created position is anchored to the bottom.
class _BottomAnchoredScrollController extends ScrollController {
  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) {
    return _BottomAnchoredScrollPosition(
      physics: physics,
      context: context,
      oldPosition: oldPosition,
    );
  }
}

class _BottomAnchoredScrollPosition extends ScrollPositionWithSingleContext {
  _BottomAnchoredScrollPosition({
    required super.physics,
    required super.context,
    super.oldPosition,
  }) : _restored = oldPosition != null;

  /// Whether an existing position was restored (in which case its offset is
  /// kept instead of anchoring to the bottom).
  bool _restored;

  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    final changed = super.applyContentDimensions(
      minScrollExtent,
      maxScrollExtent,
    );
    if (!_restored && haveDimensions) {
      _restored = true;
      if (maxScrollExtent.isFinite && pixels != maxScrollExtent) {
        correctPixels(maxScrollExtent);
        return false;
      }
    }
    return changed;
  }
}
