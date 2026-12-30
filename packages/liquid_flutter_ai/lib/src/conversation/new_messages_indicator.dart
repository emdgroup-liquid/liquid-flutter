import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/src/models/conversation_item.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

/// Builds the floating new-messages indicator shown when agent items are
/// appended while the reader is scrolled away from the bottom.
///
/// [count] is the number of new agent items pending. [onTap] scrolls to the
/// newest content, re-pins the transcript to the bottom, and clears the
/// count — the same behavior as tapping the built-in pill. Returning an empty
/// widget (e.g. `SizedBox.shrink()`) suppresses the indicator without
/// affecting scrolling.
typedef LdConversationNewMessagesBuilder =
    Widget Function(BuildContext context, int count, VoidCallback onTap);

/// Owns the new-messages indicator state for an `LdConversation` and provides
/// it to [LdConversationNewMessagesIndicator] through `Provider`.
///
/// Tracks agent items appended after the last-seen tail while the reader is
/// scrolled away from the bottom, exposes the pending count, and scrolls to the
/// newest content when the indicator is tapped. The conversation supplies the
/// scroll callbacks and drives this controller as items and scroll position
/// change.
class LdConversationNewMessagesController extends ChangeNotifier {
  LdConversationNewMessagesController({
    required ScrollPosition? Function() attachedScrollPosition,
    required VoidCallback onAtBottom,
  }) : _attachedScrollPosition = attachedScrollPosition,
       _onAtBottom = onAtBottom;

  /// Duration of the tap-to-newest scroll animation. Reduced motion jumps
  /// instantly instead.
  static const _scrollToNewestDuration = Duration(milliseconds: 250);

  /// How close (in logical pixels) the viewport must end up to the
  /// tap-to-newest animation's target for the animation to count as arrived
  /// rather than interrupted by the user.
  static const _arrivalTolerance = 1.0;

  final ScrollPosition? Function() _attachedScrollPosition;
  final VoidCallback _onAtBottom;

  var _enabled = true;
  LdConversationNewMessagesBuilder? _builder;

  /// Whether the transcript has shown content at least once. Everything in the
  /// first non-empty list is treated as existing history.
  var _seeded = false;

  /// Id of the newest transcript item the reader has "seen". Items appended
  /// after it are candidates for the new-messages count. `null` until the
  /// first non-empty list is seeded.
  String? _seenTailId;

  /// Number of new agent items appended since the reader was last at the
  /// bottom. Drives the new-messages indicator; cleared when the bottom band
  /// is reached, the transcript resets, or the indicator is disabled, and
  /// never incremented while the indicator is disabled.
  var _count = 0;

  /// Whether the tap-to-newest animation is running. Suppresses bottom-band
  /// count clearing so the indicator stays visible until the animation
  /// arrives (or is interrupted by a user drag).
  var _scrollingToNewest = false;

  var _disposed = false;

  /// Whether the floating new-messages indicator is shown.
  bool get enabled => _enabled;

  /// Replaces the built-in new-messages pill with a custom widget.
  LdConversationNewMessagesBuilder? get builder => _builder;

  /// Number of new agent items pending since the reader last reached the
  /// bottom.
  int get count => _count;

  /// Updates the host configuration. Turning the indicator off clears any
  /// pending count so re-enabling cannot resurrect a stale one.
  void updateConfig({
    required bool enabled,
    LdConversationNewMessagesBuilder? builder,
  }) {
    final wasEnabled = _enabled;
    final changed = wasEnabled != enabled || !identical(_builder, builder);
    _enabled = enabled;
    _builder = builder;
    var cleared = false;
    if (wasEnabled && !enabled && _count > 0) {
      _count = 0;
      cleared = true;
    }
    if (changed || cleared) {
      notifyListeners();
    }
  }

  /// Maintains the pending new-messages count against the last-seen tail item.
  ///
  /// A [LdConversationItem] appended after the tracked tail counts as a new
  /// agent item (anything that is neither a user message, a system prompt, nor
  /// a compaction summary) when the reader is not pinned to the bottom.
  /// Updates to existing items,
  /// history reveals above the tail, and transcript resets never count.
  ///
  /// While the indicator is disabled the tail still advances, but nothing is
  /// ever counted — so re-enabling the indicator later cannot retroactively
  /// count items appended during the disabled period.
  void updateItems(
    List<LdConversationItem> items, {
    required bool pinnedToBottom,
  }) {
    if (items.isEmpty) {
      final hadCount = _count > 0;
      _count = 0;
      _seenTailId = null;
      if (hadCount) {
        notifyListeners();
      }
      return;
    }

    if (!_seeded) {
      _seeded = true;
      _seenTailId = items.last.id;
      return;
    }

    final tailId = _seenTailId;
    final tailIndex = tailId == null
        ? -1
        : items.lastIndexWhere((item) => item.id == tailId);
    if (tailIndex < 0) {
      // Transcript reset: the tracked tail item disappeared. Snapshot the new
      // tail without counting anything appended around it.
      final hadCount = _count > 0;
      _count = 0;
      _seenTailId = items.last.id;
      if (hadCount) {
        notifyListeners();
      }
      return;
    }

    _seenTailId = items.last.id;
    if (pinnedToBottom || !_enabled) {
      return;
    }

    var added = 0;
    for (var i = tailIndex + 1; i < items.length; i++) {
      final item = items[i];
      if (item is! LdUserMessageItem &&
          item is! LdSystemPromptItem &&
          item is! LdCompactionSummaryItem) {
        added++;
      }
    }
    if (added > 0) {
      _count += added;
      notifyListeners();
    }
  }

  /// Tracks whether the viewport is at (or near) the bottom. Reaching the
  /// bottom band clears the pending count — unless the tap-to-newest animation
  /// is still running, which clears the count itself on arrival.
  void onPinnedToBottomChanged(bool pinned) {
    if (pinned && _count > 0 && !_scrollingToNewest) {
      _count = 0;
      notifyListeners();
    }
  }

  /// Scrolls to the newest content when the new-messages indicator is tapped.
  ///
  /// Animates over [_scrollToNewestDuration] with an ease-out curve (or jumps
  /// instantly with reduced motion). On arrival the pending count clears and
  /// the list re-pins so later appends auto-follow; a user drag interrupts
  /// the animation and leaves the count and indicator untouched.
  void scrollToNewest() {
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
          if (_disposed) {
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

  /// Clears the pending count and re-pins the list to the bottom.
  ///
  /// Both tap-to-newest paths use it: the reduced-motion path jumps straight
  /// to the newest content, and the animated path uses it on arrival —
  /// content may have grown during the animation, so the jump lands on the
  /// newest content rather than the stale animation target.
  void _markAtBottom() {
    _count = 0;
    _onAtBottom();
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Floating new-messages indicator rendered by `LdConversation`.
///
/// Consumes its state from an [LdConversationNewMessagesController] provided
/// via `Provider` by the enclosing conversation. Renders nothing while the
/// indicator is disabled or no agent items are pending; otherwise the host's
/// [LdConversationNewMessagesBuilder] wins over the built-in pill.
class LdConversationNewMessagesIndicator extends StatelessWidget {
  /// Offset the new-messages indicator slides in from (and out to) during its
  /// transition.
  static const _slideOffset = Offset(0, 0.4);

  /// Duration of the new-messages indicator's show/hide transition.
  static const _transitionDuration = Duration(milliseconds: 200);

  const LdConversationNewMessagesIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LdConversationNewMessagesController>();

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

    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: EdgeInsets.only(
          bottom:
              bottomBarInset + keyboardInset + theme.pad(size: LdSize.s).bottom,
        ),
        child: AnimatedSwitcher(
          duration: ldDisableAnimations ? Duration.zero : _transitionDuration,
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: _slideOffset,
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
          child: _buildOverlay(context, controller),
        ),
      ),
    );
  }

  /// The overlay child for the new-messages indicator.
  ///
  /// Empty while the indicator is disabled or nothing is pending. Otherwise
  /// the host's builder wins over the built-in pill, so the disable flag takes
  /// precedence and the builder is invoked only while the pending count is
  /// above zero. The builder receives [LdConversationNewMessagesController.scrollToNewest]
  /// as its tap handler, giving custom indicators the same tap-to-newest
  /// behavior as the built-in pill.
  Widget _buildOverlay(
    BuildContext context,
    LdConversationNewMessagesController controller,
  ) {
    if (!controller.enabled || controller.count <= 0) {
      return const SizedBox.shrink();
    }
    final builder = controller.builder;
    if (builder != null) {
      return builder(context, controller.count, controller.scrollToNewest);
    }
    return _buildPill(context, controller.count, controller.scrollToNewest);
  }

  /// The built-in floating "N new messages" pill. Kept separate from the
  /// transcript so hosts can replace it wholesale via
  /// [LdConversationNewMessagesBuilder] without touching item rendering.
  ///
  /// The count renders in an [LdCounter], so digits roll when the pending
  /// count changes while the pill is visible.
  Widget _buildPill(BuildContext context, int count, VoidCallback onTap) {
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
