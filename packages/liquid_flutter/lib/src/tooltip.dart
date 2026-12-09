import 'package:flutter/gestures.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

/// Default cold hover delay when neither [LdTheme] nor the tooltip theme
/// provides one.
const Duration _defaultInitialDelay = Duration(milliseconds: 500);

/// Default hover delay while the app is warm.
const Duration _defaultWarmDelay = Duration.zero;

/// Default duration tooltips stay warm after being dismissed.
const Duration _defaultWarmWindow = Duration(milliseconds: 500);

/// Material's default dismiss delay for [Tooltip]: the tooltip starts fading
/// out this long after the pointer leaves, then fades for the same duration.
const Duration _defaultExitDuration = Duration(milliseconds: 100);

/// A [Tooltip] with app-wide warm-up hover delays.
///
/// The first tooltip of an interaction waits [LdTheme.tooltipInitialDelay]
/// before it appears. Once a tooltip has actually been shown and dismissed,
/// neighbouring tooltips appear after [LdTheme.tooltipWarmDelay] (zero by
/// default) until [LdTheme.tooltipWarmWindow] elapses after the previous
/// tooltip was dismissed — then the polite delay returns.
///
/// Warmth is shared by every [LdTooltip] through [LdTooltipWarmthRegistry],
/// which [LdThemeProvider] mounts. Without a provider each [LdTooltip] falls
/// back to its own private registry, so it only warms itself.
///
/// <!-- demo:LdTooltipPlayground -->
///
/// Timings are read when they are needed rather than cached at mount time:
/// changing [LdTheme.tooltipInitialDelay], [LdTheme.tooltipWarmDelay] or
/// [LdTheme.tooltipWarmWindow] applies to the next hover.
///
/// ## Forwarded parameters
///
/// [LdTooltip] mirrors the [Tooltip] parameters used in this repository, so it
/// is a drop-in replacement. Everything below is forwarded to [Tooltip]
/// verbatim, except where noted:
///
/// | Parameter | Notes |
/// | --- | --- |
/// | [message], [richMessage] | One must be non-null, as on [Tooltip]. |
/// | [child] | Wrapped innermost in a [MouseRegion] used for hover tracking. |
/// | [preferBelow], [verticalOffset], [constraints] | Placement. |
/// | [excludeFromSemantics] | Semantics are unchanged. |
/// | [decoration], [textStyle], [textAlign], [padding], [margin] | Styling. |
/// | [showDuration], [exitDuration] | Timings of the tooltip itself. |
/// | [triggerMode], [enableTapToDismiss], [onTriggered] | Behaviour. |
/// | [waitDuration] | Overridden while the app is warm — see below. |
///
/// Deliberately not exposed (no usages in this repository): the deprecated
/// [Tooltip.height], plus [Tooltip.enableFeedback], [Tooltip.mouseCursor],
/// [Tooltip.ignorePointer] and [Tooltip.positionDelegate]. They keep their
/// [Tooltip] / [TooltipThemeData] defaults.
///
/// ## Behaviour notes
///
/// - Warm state wins over an explicit [waitDuration]: while the app is warm a
///   tooltip appears after [LdTheme.tooltipWarmDelay], not after the delay the
///   caller asked for.
/// - The cold delay is resolved from [LdTheme.tooltipInitialDelay], then from
///   [TooltipThemeData.waitDuration], then 500 ms. The theme is read first
///   because [getMaterialTheme] derives [TooltipThemeData.waitDuration] from
///   the same value: that keeps runtime theme changes live even when the
///   [ThemeData] above this widget was built from an earlier snapshot. The
///   resolved delay is passed to [Tooltip] explicitly, so tooltips are polite
///   even under a bare `MaterialApp` whose theme was not built by
///   [getMaterialTheme].
/// - [LdTheme] is subscribed with `listen: true`, so theme notifications and a
///   replaced [LdTheme] instance both rebuild the tooltip with fresh timings.
/// - Hover tracking covers the child only. Moving onto a hoverable tooltip body
///   (`ignorePointer: false`, i.e. `richMessage`) counts as leaving the child.
/// - [onTriggered] is forwarded unchanged, so callers keep their trigger
///   callback.
/// - Changing [LdTheme.tooltipInitialDelay], [LdTheme.tooltipWarmDelay] or
///   [LdTheme.tooltipWarmWindow] at runtime applies to the next hover after the
///   change is built.
/// - `TooltipState.ensureTooltipVisible()` is not reachable through
///   [LdTooltip]; show tooltips by hovering instead.
/// - Keyboard focus never shows tooltips; this is unchanged Material behaviour.
///
/// <!-- demo:LdTooltipWaitDuration -->
class LdTooltip extends StatefulWidget {
  /// Creates a tooltip with warm-up hover delays.
  const LdTooltip({
    super.key,
    this.message,
    this.richMessage,
    this.child,
    this.preferBelow,
    this.verticalOffset,
    this.excludeFromSemantics,
    this.decoration,
    this.textStyle,
    this.textAlign,
    this.padding,
    this.margin,
    this.showDuration,
    this.exitDuration,
    this.waitDuration,
    this.triggerMode,
    this.enableTapToDismiss = true,
    this.constraints,
    this.onTriggered,
  }) : assert(
          (message == null) != (richMessage == null),
          'Either `message` or `richMessage` must be specified',
        );

  /// The text to display in the tooltip.
  final String? message;

  /// The rich text to display in the tooltip.
  final InlineSpan? richMessage;

  /// The widget below this widget in the tree.
  final Widget? child;

  /// Whether the tooltip defaults to being displayed below the widget.
  final bool? preferBelow;

  /// The vertical gap between the widget and the displayed tooltip.
  final double? verticalOffset;

  /// Whether the tooltip message should be excluded from the semantics tree.
  final bool? excludeFromSemantics;

  /// Specifies the tooltip's shape and background color.
  final Decoration? decoration;

  /// The style to use for the message of the tooltip.
  final TextStyle? textStyle;

  /// How the message of the tooltip is aligned horizontally.
  final TextAlign? textAlign;

  /// The amount of space by which to inset the tooltip message.
  final EdgeInsetsGeometry? padding;

  /// The empty space that surrounds the tooltip.
  final EdgeInsetsGeometry? margin;

  /// The length of time the tooltip stays visible after it was triggered by
  /// touch.
  final Duration? showDuration;

  /// The fade-out duration, also used as the start of the warm window.
  final Duration? exitDuration;

  /// The hover delay while the app is cold.
  ///
  /// Defaults to the tooltip theme's wait duration, then
  /// [LdTheme.tooltipInitialDelay], then 500 ms. While the app is warm the
  /// delay is [LdTheme.tooltipWarmDelay] instead.
  final Duration? waitDuration;

  /// What triggers the tooltip to show.
  final TooltipTriggerMode? triggerMode;

  /// Whether tapping anywhere dismisses the tooltip.
  final bool enableTapToDismiss;

  /// Constrains the size of the tooltip message.
  final BoxConstraints? constraints;

  /// Called when the tooltip is triggered (hover or long press).
  final TooltipTriggeredCallback? onTriggered;

  @override
  State<LdTooltip> createState() => _LdTooltipState();
}

class _LdTooltipState extends State<LdTooltip> {
  /// Theme above this widget, or `null` under a bare `MaterialApp`.
  ///
  /// Subscribed with `listen: true` in [didChangeDependencies], so both a
  /// theme notification and a replaced [LdTheme] instance rebuild this tooltip
  /// with fresh timings.
  LdTheme? _theme;

  /// Registry provided by [LdThemeProvider], if any.
  LdTooltipWarmthRegistry? _providedRegistry;

  /// Registry used when no provider is present, owned and disposed by this
  /// widget.
  LdTooltipWarmthRegistry? _ownRegistry;

  LdTooltipWarmthRegistry? get _registry => _providedRegistry ?? _ownRegistry;

  DateTime? _enteredAt;
  Duration _delayAtEnter = Duration.zero;
  Duration _dismissDelayAtEnter = _defaultExitDuration;
  Duration _warmWindowAtEnter = _defaultWarmWindow;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _theme = LdTheme.maybeOf(context, listen: true);

    final provided = LdTooltipWarmthRegistry.maybeOf(context);
    if (provided != null) {
      // [LdThemeProvider] owns the registry, so a widget that moves under one
      // must drop its private fallback.
      _ownRegistry?.dispose();
      _ownRegistry = null;
    } else {
      _ownRegistry ??= LdTooltipWarmthRegistry();
    }
    _providedRegistry = provided;
  }

  @override
  void dispose() {
    _ownRegistry?.dispose();
    super.dispose();
  }

  DateTime _now() => _registry?.now() ?? DateTime.now();

  /// The hover delay used while the app is cold.
  ///
  /// [LdTheme.tooltipInitialDelay] wins over [TooltipThemeData.waitDuration]
  /// because [getMaterialTheme] derives that value from the same theme. Reading
  /// the live theme first keeps runtime changes working even when the
  /// [ThemeData] above this widget was built from an earlier snapshot.
  Duration _coldDelay(BuildContext context) {
    return widget.waitDuration ??
        _theme?.tooltipInitialDelay ??
        TooltipTheme.of(context).waitDuration ??
        _defaultInitialDelay;
  }

  void _handleMouseEnter(
    PointerEnterEvent event, {
    required Duration delay,
    required Duration dismissDelay,
    required Duration warmWindow,
  }) {
    if (event.kind != PointerDeviceKind.mouse) {
      return;
    }
    final now = _now();
    _enteredAt = now;
    // [delay] comes from the same build that gave [Tooltip] its wait duration,
    // so it is exactly the delay the tooltip state is timing.
    _delayAtEnter = delay;
    _dismissDelayAtEnter = dismissDelay;
    _warmWindowAtEnter = warmWindow;
  }

  void _handleMouseExit(PointerExitEvent event) {
    if (event.kind != PointerDeviceKind.mouse) {
      return;
    }
    final enteredAt = _enteredAt;
    if (enteredAt == null) {
      return;
    }
    _enteredAt = null;

    final now = _now();
    final elapsed = now.difference(enteredAt);
    // A hover that ended before the delay in force at enter elapsed never
    // showed the tooltip, so it must not warm the next hover. This applies
    // while warm too: a brush through does not refresh the window.
    if (elapsed < _delayAtEnter) {
      return;
    }
    _registry?.markDismissed(
      at: now,
      dismissDelay: _dismissDelayAtEnter,
      window: _warmWindowAtEnter,
    );
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    final message = widget.message ?? widget.richMessage?.toPlainText() ?? '';
    if (message.isEmpty) {
      // Same short-circuit as [Tooltip]: an empty message renders no overlay.
      return child ?? const SizedBox.shrink();
    }

    final registry = _registry!;

    // [AnimatedBuilder] is used as a plain listener instead of
    // [ListenableBuilder] because the widget-tree golden serializer strips it,
    // so wrapping [Tooltip] in it does not add a node to goldens.
    //
    // The registry drives warm/cold transitions. Theme changes do not need to
    // be merged in: [didChangeDependencies] subscribes to [LdTheme], so a theme
    // notification or a replaced theme instance rebuilds this widget, and
    // [Tooltip] then gets the new wait duration before the next hover.
    return AnimatedBuilder(
      animation: registry,
      builder: (context, _) {
        // Timings are resolved inside the builder, against the current theme
        // and tooltip theme, so a rebuild caused by either always uses the
        // latest values.
        final theme = _theme;
        final coldDelay = _coldDelay(context);
        final warmDelay = theme?.tooltipWarmDelay ?? _defaultWarmDelay;
        final warmWindow = theme?.tooltipWarmWindow ?? _defaultWarmWindow;
        final exitDuration = widget.exitDuration ?? TooltipTheme.of(context).exitDuration ?? _defaultExitDuration;

        // Warmth is captured together with the delay handed to [Tooltip], so
        // the pointer tracking always measures against the delay that is
        // actually in effect.
        final isWarm = registry.isWarm();
        final delay = isWarm ? warmDelay : coldDelay;
        return Tooltip(
          message: widget.message,
          richMessage: widget.richMessage,
          preferBelow: widget.preferBelow,
          verticalOffset: widget.verticalOffset,
          excludeFromSemantics: widget.excludeFromSemantics,
          decoration: widget.decoration,
          textStyle: widget.textStyle,
          textAlign: widget.textAlign,
          padding: widget.padding,
          margin: widget.margin,
          showDuration: widget.showDuration,
          exitDuration: widget.exitDuration,
          waitDuration: delay,
          triggerMode: widget.triggerMode,
          enableTapToDismiss: widget.enableTapToDismiss,
          constraints: widget.constraints,
          onTriggered: widget.onTriggered,
          child: child == null
              ? null
              : MouseRegion(
                  onEnter: (event) => _handleMouseEnter(
                    event,
                    delay: delay,
                    dismissDelay: exitDuration,
                    warmWindow: warmWindow,
                  ),
                  onExit: _handleMouseExit,
                  child: child,
                ),
        );
      },
    );
  }
}
