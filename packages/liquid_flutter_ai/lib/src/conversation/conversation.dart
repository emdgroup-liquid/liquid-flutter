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
import 'package:liquid_flutter_ai/src/conversation/approval_actions.dart';
import 'package:liquid_flutter_ai/src/conversation/appear.dart';
import 'package:liquid_flutter_ai/src/conversation/group_items.dart';
import 'package:liquid_flutter_ai/src/models/conversation_item.dart';
import 'package:liquid_flutter_ai/src/models/outgoing.dart';
import 'package:liquid_flutter_ai/src/send/outgoing_scope.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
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

/// Builds the floating new-messages indicator shown when agent items are
/// appended while the reader is scrolled away from the bottom.
///
/// [count] is the number of new agent items pending. [onTap] scrolls to the
/// newest content, re-pins the transcript to the bottom, and clears the
/// count — the same behavior as tapping the built-in pill. Returning an empty
/// widget (e.g. `SizedBox.shrink()`) suppresses the indicator without
/// affecting scrolling.
typedef LdConversationNewMessagesBuilder =
    Widget Function(
      BuildContext context,
      int count,
      VoidCallback onTap,
    );

/// Builds a custom tool-call row that replaces [LdToolCallCard].
typedef LdToolCallOverride = Widget Function(BuildContext context);

/// Return non-null to replace [LdToolCallCard] and keep the item as a singleton
/// (never folded into an activity group). Invoked for every [LdToolCallItem]
/// regardless of [LdToolCallStatus] — including pending/running (e.g. inline
/// subagents).
typedef LdToolCallOverrideResolver =
    LdToolCallOverride? Function(LdToolCallItem item);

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
  final List<LdConversationItem> items;
  final bool group;
  final List<LdConversationVisualGroup> Function(List<LdConversationItem>)?
  grouper;
  final LdConversationItemBuilder? itemBuilder;
  final LdConversationGroupBuilder? groupBuilder;

  /// When non-null for a tool call, replaces [LdToolCallCard] and pins that
  /// item outside activity-group collapse. Used by the default grouper via
  /// [groupConversationItems]'s `pinToolCall`.
  final LdToolCallOverrideResolver? toolCallOverride;

  /// Host handlers for pending approvals. Wired into [LdApprovalCard] by
  /// [defaultItemBuilder] when [itemBuilder] is null (or when a custom
  /// [itemBuilder] forwards [approval] to [defaultItemBuilder]).
  final LdConversationApprovalActions? approval;

  /// Custom tool-call tap handler. When null, [LdToolCallCard] opens the
  /// built-in detail modal.
  final LdToolCallPressedCallback? onToolCallPressed;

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
    required this.items,
    this.group = true,
    this.grouper,
    this.itemBuilder,
    this.groupBuilder,
    this.toolCallOverride,
    this.approval,
    this.onToolCallPressed,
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
  }) {
    // True only for pieces appended after the transcript was first shown.
    final isNew = LdConversationEntrance.isNewOf(context);

    return switch (item) {
      LdSystemPromptItem() => LdSystemPromptCard(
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
      ),
      LdAgentMarkdownItem(
        markdown: final markdown,
        isStreaming: final isStreaming,
      ) =>
        LdAgentMarkdownReply(
          markdown: markdown,
          isStreaming: isStreaming,
          animateAppear: isNew,
        ),
      LdToolCallItem() =>
        toolCallOverride?.call(item)?.call(context) ??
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

  /// Duration of the tap-to-newest scroll animation. Reduced motion jumps
  /// instantly instead.
  static const _scrollToNewestDuration = Duration(milliseconds: 250);

  /// Duration of the new-messages indicator's show/hide transition.
  static const _indicatorTransitionDuration = Duration(milliseconds: 200);

  /// Offset the new-messages indicator slides in from (and out to) during its
  /// transition.
  static const _indicatorSlideOffset = Offset(0, 0.4);

  /// How close (in logical pixels) the viewport must end up to the
  /// tap-to-newest animation's target for the animation to count as arrived
  /// rather than interrupted by the user.
  static const _arrivalTolerance = 1.0;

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

  /// Whether the transcript has shown content at least once. Everything in the
  /// first non-empty `items` list is treated as existing history.
  var _itemsSeeded = false;

  /// Id of the newest transcript item the reader has "seen". Items appended
  /// after it are candidates for the new-messages count. `null` until the
  /// first non-empty list is seeded.
  String? _seenTailId;

  /// Number of new agent items appended since the reader was last at the
  /// bottom. Drives the new-messages indicator; cleared when the bottom band
  /// is reached, the transcript resets, or the indicator is disabled, and
  /// never incremented while the indicator is disabled.
  var _newMessagesCount = 0;

  /// Whether the tap-to-newest animation is running. Suppresses bottom-band
  /// count clearing so the indicator stays visible until the animation
  /// arrives (or is interrupted by a user drag).
  var _scrollingToNewest = false;

  ScrollController get _scrollController =>
      widget.scrollController ??
      (_ownedController ??= _BottomAnchoredScrollController());

  @override
  void initState() {
    super.initState();
    _itemsSeeded = widget.items.isNotEmpty;
    if (_itemsSeeded) {
      _seenTailId = widget.items.last.id;
    }
  }

  @override
  void dispose() {
    _focusScopeNode.dispose();
    _ownedController?.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant LdConversation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hideBeforeIndex != widget.hideBeforeIndex) {
      _historyRevealed = false;
    }
    if (oldWidget.showNewMessagesIndicator &&
        !widget.showNewMessagesIndicator) {
      // Disabling discards any pending count so re-enabling cannot resurrect
      // a stale one. No setState needed: didUpdateWidget is always followed
      // by a build.
      _newMessagesCount = 0;
    }
    _trackNewMessages();
    _trackNewItems(oldWidget);
  }

  /// Maintains the pending new-messages count against the last-seen tail item.
  ///
  /// A [LdConversationItem] appended after the tracked tail counts as a new
  /// agent item (anything that is neither a user message nor a system prompt)
  /// when the reader is not pinned to the bottom. Updates to existing items,
  /// history reveals above the tail, and transcript resets never count.
  ///
  /// While the indicator is disabled the tail still advances, but nothing is
  /// ever counted — so re-enabling the indicator later cannot retroactively
  /// count items appended during the disabled period.
  void _trackNewMessages() {
    final newItems = widget.items;
    if (newItems.isEmpty) {
      _newMessagesCount = 0;
      _seenTailId = null;
      return;
    }

    if (!_itemsSeeded) {
      _itemsSeeded = true;
      _seenTailId = newItems.last.id;
      return;
    }

    final tailId = _seenTailId;
    final tailIndex = tailId == null
        ? -1
        : newItems.lastIndexWhere((item) => item.id == tailId);
    if (tailIndex < 0) {
      // Transcript reset: the tracked tail item disappeared. Snapshot the new
      // tail without counting anything appended around it.
      _newMessagesCount = 0;
      _seenTailId = newItems.last.id;
      return;
    }

    _seenTailId = newItems.last.id;
    if (_pinnedToBottom || !widget.showNewMessagesIndicator) {
      return;
    }

    var added = 0;
    for (var i = tailIndex + 1; i < newItems.length; i++) {
      final item = newItems[i];
      if (item is! LdUserMessageItem && item is! LdSystemPromptItem) {
        added++;
      }
    }
    if (added > 0) {
      _newMessagesCount += added;
    }
  }

  /// Marks pieces appended at the end of the transcript as new for one frame.
  ///
  /// Only append-only growth animates. A first non-empty list (async load),
  /// history prepended above the transcript, reorders, and whole-transcript
  /// swaps all render immediately.
  void _trackNewItems(LdConversation oldWidget) {
    if (!_itemsSeeded) {
      if (widget.items.isNotEmpty) {
        _itemsSeeded = true;
      }
      return;
    }
    final oldItems = oldWidget.items;
    final newItems = widget.items;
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
    return hide.clamp(0, widget.items.length);
  }

  List<LdConversationItem> get _visibleItems {
    final hide = _effectiveHideBefore;
    if (hide <= 0) {
      return widget.items;
    }
    return widget.items.sublist(hide);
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

  /// Clears the pending new-messages count and re-pins the list to the
  /// bottom.
  ///
  /// Both tap-to-newest paths use it: the reduced-motion path jumps straight
  /// to the newest content, and the animated path uses it on arrival —
  /// content may have grown during the animation, so the jump lands on the
  /// newest content rather than the stale animation target.
  void _markAtBottom() {
    setState(() {
      _newMessagesCount = 0;
      _pinnedToBottom = true;
    });
    _pinToBottom();
  }

  /// Scrolls to the newest content when the new-messages indicator is tapped.
  ///
  /// Animates over [_scrollToNewestDuration] with an ease-out curve (or jumps
  /// instantly with reduced motion). On arrival the pending count clears and
  /// the list re-pins so later appends auto-follow; a user drag interrupts
  /// the animation and leaves the count and indicator untouched.
  void _scrollToNewest() {
    final position = _attachedScrollPosition();
    if (position == null) {
      return;
    }

    if (ldDisableAnimations) {
      _markAtBottom();
      return;
    }

    if (_scrollingToNewest) {
      return;
    }
    _scrollingToNewest = true;

    final target = position.maxScrollExtent;
    position
        .animateTo(
          target,
          duration: _scrollToNewestDuration,
          curve: Curves.easeOut,
        )
        .then((_) {
          if (!mounted) {
            return;
          }
          // The future also completes when a drag interrupts the animation;
          // tell the two apart by where the viewport actually ended up.
          final finalPosition = _attachedScrollPosition();
          if (finalPosition == null) {
            _scrollingToNewest = false;
            return;
          }
          final arrived =
              finalPosition.pixels >=
                  finalPosition.maxScrollExtent - _arrivalTolerance ||
              (finalPosition.pixels - target).abs() <= _arrivalTolerance;
          _scrollingToNewest = false;
          if (!arrived) {
            // Interrupted by the user: keep the count and indicator.
            return;
          }
          _markAtBottom();
        });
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
    if (pinned && _newMessagesCount > 0 && !_scrollingToNewest) {
      setState(() => _newMessagesCount = 0);
    }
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
    if (widget.items.isEmpty) {
      return widget.empty ?? const SizedBox.shrink();
    }

    final approval = widget.approval;
    final toolCallOverride = widget.toolCallOverride;
    final onToolCallPressed = widget.onToolCallPressed;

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
                return override(context);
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

    final pinToolCall = toolCallOverride == null
        ? null
        : (LdToolCallItem item) => toolCallOverride(item) != null;

    final List<LdConversationVisualGroup> visualGroups;
    if (!widget.group) {
      visualGroups = pendingItems
          .map<LdConversationVisualGroup>(LdConversationSingletonGroup.new)
          .toList();
    } else if (widget.grouper != null) {
      visualGroups = widget.grouper!(pendingItems);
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

    // Floating new-messages indicator: overlays the list without changing its
    // layout, so headers, footers, and group builders are unaffected. Hosts
    // commonly wrap a conversation in bottom app bars (compose bar, task
    // panel) that overlay it and report their accumulated height through the
    // body's MediaQuery padding — the same inset LdScaffoldBody pads list
    // content with — so the indicator offsets by it to stay visible instead
    // of hiding behind the bars. Also stays above the keyboard when one is
    // open.
    final theme = LdTheme.of(context);
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final bottomBarInset = MediaQuery.paddingOf(context).bottom;

    body = Stack(
      children: [
        body,
        Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: EdgeInsets.only(
              bottom: bottomBarInset + keyboardInset + theme.pad(size: LdSize.s).bottom,
            ),
            child: AnimatedSwitcher(
              duration: ldDisableAnimations
                  ? Duration.zero
                  : _indicatorTransitionDuration,
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: _indicatorSlideOffset,
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: _buildNewMessagesOverlay(context),
            ),
          ),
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

    return ScrollVelocityNotifier(
      onNotification: _onFlingNotification,
      child: FocusScope(node: _focusScopeNode, child: body),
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

  /// The overlay child for the new-messages indicator.
  ///
  /// Empty while the indicator is disabled ([showNewMessagesIndicator] is
  /// false) or nothing is pending. Otherwise the host's
  /// [newMessagesBuilder] wins over the built-in pill, so the disable flag
  /// takes precedence and the builder is invoked only while the pending count
  /// is above zero. The builder receives [_scrollToNewest] as its tap
  /// handler, giving custom indicators the same tap-to-newest behavior as the
  /// built-in pill.
  Widget _buildNewMessagesOverlay(BuildContext context) {
    if (!widget.showNewMessagesIndicator || _newMessagesCount <= 0) {
      return const SizedBox.shrink();
    }
    final builder = widget.newMessagesBuilder;
    if (builder != null) {
      return builder(context, _newMessagesCount, _scrollToNewest);
    }
    return _buildNewMessagesIndicator(
      context,
      _newMessagesCount,
      _scrollToNewest,
    );
  }

  /// The built-in floating "N new messages" pill. Kept separate from the
  /// transcript so hosts can replace it wholesale via
  /// [LdConversation.newMessagesBuilder] without touching item rendering.
  ///
  /// The count renders in an [LdCounter], so digits roll when the pending
  /// count changes while the pill is visible.
  Widget _buildNewMessagesIndicator(
    BuildContext context,
    int count,
    VoidCallback onTap,
  ) {
    final countLabel = count == 1 ? '1 new message' : '$count new messages';
    final suffix = count == 1 ? ' new message' : ' new messages';

    return Semantics(
      button: true,
      enabled: true,
      label: '$countLabel, scroll to bottom',
      onTap: onTap,
      child: ExcludeSemantics(
        child: LdButton.filled(
          size: LdSize.s,
          autoLoading: false,
          onPressed: onTap,
          leading: const Icon(LucideIcons.arrowDown),
          // Counter and suffix share the button's own label style and the
          // alphabetic baseline, mirroring LdCounterText's layout.
          child: Builder(
            builder: (context) {
              final style = DefaultTextStyle.of(context).style;
              return Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  LdCounter(
                    value: count.toDouble(),
                    inline: true,
                    style: style,
                  ),
                  Text(
                    suffix,
                    style: style,
                    textHeightBehavior: const TextHeightBehavior(
                      applyHeightToFirstAscent: false,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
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
