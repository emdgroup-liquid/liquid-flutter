import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:provider/provider.dart';

/// Controls whether an [LdAppBarAction] may move into the overflow menu when
/// the app bar row is tight.
enum LdAppBarActionOverflowMode {
  /// May move into the overflow menu when there is not enough space.
  overflowable,

  /// Stays visible in the app bar; other overflowable siblings move first.
  pinned,

  /// Always moves into the overflow menu, regardless of available space.
  ///
  /// Useful for secondary actions that would otherwise clutter the app bar.
  always,
}

/// Controls how an [LdAppBarAction] compacts when space in the app bar is tight.
enum LdAppBarActionCompactMode {
  /// Prefer text with a leading icon; fall back to icon-only via [LdOverflowAdaptiveChild].
  auto,

  /// Always render icon-only when [LdAppBarAction.leading] is set.
  always,

  /// Always render text with a leading icon.
  never,
}

/// An action button designed for use in app bars that adapts its appearance based on context.
///
/// This widget automatically detects whether it's being rendered in the main app bar or in
/// an overflow menu (context menu) and adjusts its appearance accordingly:
///
/// - **In the app bar**: Renders as a [LdButton] with the provided [child], [leading],
///   and [trailing] widgets. When [compactMode] is [LdAppBarActionCompactMode.auto] and a
///   [leading] widget is provided, the overflow layout prefers text with the leading icon
///   and falls back to icon-only when the app bar row is tight.
///
/// - **In the overflow menu**: Renders as a [LdListItem] with a more compact list item
///   appearance. The leading widget (if provided) is wrapped in an [LdAvatar], and the
///   [child] becomes the list item title. If [loading] is true, a loading indicator
///   is shown in the avatar, and [loadingText] (if provided) appears as the subtitle.
///
/// Actions that overflow from the app bar are automatically moved to the overflow menu
/// by the app bar's overflow handling system unless [overflowMode] is
/// [LdAppBarActionOverflowMode.pinned] (always visible) or
/// [LdAppBarActionOverflowMode.always] (always in the overflow menu).
///
/// [overflowMode] controls menu overflow; [compactMode] controls icon-only compaction.
/// Both can apply independently.
///
/// See also:
/// - [LdAppBar] for the app bar that hosts these actions
class LdAppBarAction extends StatelessWidget {
  final Widget? leading;
  final Widget? trailing;
  final String? tooltip;
  final Widget child;
  final bool active;
  final FutureOr<void> Function() onPressed;
  final LdAppBarActionCompactMode compactMode;
  final LdAppBarActionOverflowMode overflowMode;
  final LdButtonMode? buttonMode;
  final bool disabled;
  final String? loadingText;
  final LdColor? color;

  final bool loading;

  /// Stable Component Identity for interaction logging.
  ///
  /// The same identity is used in the app bar and in the overflow menu. Falls
  /// back to a public `ValueKey<String>` and then to the nearest
  /// `LdEventIdentityScope`.
  final String? eventKey;

  /// Whether pressing this action emits an interaction event.
  ///
  /// `null` inherits the global `LdLogConfig.logEvents` setting.
  final bool? logEvents;

  const LdAppBarAction({
    super.key,
    this.leading,
    this.trailing,
    this.tooltip,
    this.active = false,
    this.compactMode = LdAppBarActionCompactMode.always,
    this.overflowMode = LdAppBarActionOverflowMode.overflowable,
    this.disabled = false,
    this.color,
    this.loadingText,
    this.loading = false,
    required this.child,
    this.buttonMode,
    required this.onPressed,
    this.eventKey,
    this.logEvents,
  });

  @override
  Widget build(BuildContext context) {
    final identity = LdLog.resolveIdentity(context, eventKey: eventKey, widgetKey: key);
    final isInContextMenu = context.read<LdAppBarActionDisplayMode?>() == LdAppBarActionDisplayMode.contextMenu;
    if (isInContextMenu) {
      return LdListItem(
        color: color,
        padding: LdTheme.of(context).pad(size: LdSize.s),
        active: active,
        disabled: disabled,
        leading: loading
            ? const LdAvatar(
                size: LdSize.s,
                child: LdLoader(),
              )
            : (leading != null
                ? LdAvatar(
                    size: LdSize.s,
                    child: leading!,
                  )
                : null),
        title: child,
        onPressed: () => _handlePressed(context, identity),
        subtitle: loadingText != null && loading ? Text(loadingText!) : null,
        // This action owns its event in both layouts; the list item must not
        // emit a second one for the same press.
        logEvents: false,
      );
    }

    final useAdaptiveChild = compactMode == LdAppBarActionCompactMode.auto && leading != null;

    final Widget action;
    if (useAdaptiveChild) {
      action = LdOverflowAdaptiveChild(
        expanded: _wrapTooltip(_buildButton(context, identity, compact: false)),
        compact: _wrapTooltip(_buildButton(context, identity, compact: true)),
      );
    } else {
      action = _wrapTooltip(
        _buildButton(
          context,
          identity,
          compact: compactMode == LdAppBarActionCompactMode.always && leading != null,
        ),
      );
    }

    return switch (overflowMode) {
      LdAppBarActionOverflowMode.overflowable => action,
      LdAppBarActionOverflowMode.pinned => LdOverflowPinnedChild(child: action),
      LdAppBarActionOverflowMode.always => LdOverflowAlwaysChild(child: action),
    };
  }

  /// Emits the app-bar action event, then runs the action.
  ///
  /// The overflow layout wraps this in a void callback because `LdListItem`
  /// does not await its handler. The inner list item opts out of logging
  /// (`logEvents: false`) so this remains the single emission point; the bar
  /// layout does the same for its [LdButton].
  void _handlePressed(BuildContext context, String? identity) {
    if (disabled) {
      return;
    }
    LdLog.interaction(
      context,
      action: 'pressed',
      componentType: 'appBarAction',
      eventKey: identity,
      logEvents: logEvents,
    );
    onPressed();
  }

  /// Emits the app-bar action event and returns the action's result so the
  /// inner button retains its loading and error handling.
  FutureOr<void> _handlePressedAsync(BuildContext context, String? identity) {
    if (disabled) {
      return Future<void>.value();
    }
    LdLog.interaction(
      context,
      action: 'pressed',
      componentType: 'appBarAction',
      eventKey: identity,
      logEvents: logEvents,
    );
    return onPressed();
  }

  Widget _wrapTooltip(Widget child) {
    return LdWrapConditional(
      condition: tooltip != null,
      builder: (context, wrappedChild) => Tooltip(
        message: tooltip!,
        child: wrappedChild,
      ),
      child: child,
    );
  }

  Widget _buildButton(BuildContext context, String? identity, {required bool compact}) {
    return LdButton(
      active: active,
      onPressed: () => _handlePressedAsync(context, identity),
      mode: buttonMode,
      disabled: disabled,
      loading: loading,
      loadingText: loadingText,
      color: color,
      leading: compact ? null : leading,
      trailing: trailing,
      // This action owns its event, with one identity shared by both layouts.
      logEvents: false,
      child: compact && leading != null ? leading! : child,
    );
  }
}

enum LdAppBarActionDisplayMode {
  appBar,
  contextMenu,
}
