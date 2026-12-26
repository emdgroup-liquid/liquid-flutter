import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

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
/// On macOS, Linux and Windows, when Flutter's desktop windowing API is
/// enabled and the app is hosted in an [LdWindowRoot], the tooltip is rendered
/// in a native tooltip window so it can extend past the parent window bounds
/// and cannot take keyboard focus. Everywhere else — mobile, web, stable
/// Flutter without the feature flag, or when [windowMode] is
/// [LdWindowMode.disabled] — the existing Material [Tooltip] is used.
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
/// - The native tooltip window covers hover; the Material fallback still owns
///   long-press and mobile trigger behaviour.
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
    this.windowMode = LdWindowMode.auto,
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

  /// Whether the tooltip may use a native desktop tooltip window.
  ///
  /// [LdWindowMode.disabled] forces the Material [Tooltip] fallback even when
  /// native windowing is available.
  final LdWindowMode windowMode;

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

  /// Adapter resolved during the latest build, used by native window callbacks.
  LdWindowingAdapter? _nativeAdapter;

  /// Native tooltip window bookkeeping.
  final GlobalKey _anchorKey = GlobalKey(debugLabel: 'LdTooltip anchor');
  LdWindowHandle? _handle;
  LdWindowAnchorTracker? _tracker;
  Timer? _showTimer;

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
  void didUpdateWidget(covariant LdTooltip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message != widget.message ||
        oldWidget.richMessage != widget.richMessage ||
        oldWidget.windowMode != widget.windowMode) {
      _closeNativeHandle();
    }
  }

  @override
  void dispose() {
    _showTimer?.cancel();
    _tracker?.dispose();
    _handle?.close();
    _handle = null;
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

  void _scheduleNativeShow(Duration delay) {
    _showTimer?.cancel();
    _showTimer = Timer(delay, () {
      if (!mounted || _enteredAt == null) {
        return;
      }
      _showNative();
    });
  }

  void _showNative() {
    final adapter = _nativeAdapter;
    if (adapter == null || _handle != null) {
      return;
    }
    final anchor = _anchorRect();
    if (anchor == null) {
      return;
    }

    final notifications = LdNotificationsController.maybeOf(context);
    final surfaceInfo = LdSurfaceInfo.maybeOf(context);
    final theme = _theme ?? LdTheme.of(context);
    final preferBelow = widget.preferBelow ?? true;
    final offset = widget.verticalOffset ?? 4;

    final handle = adapter.showTooltip(
      context: context,
      anchorRect: anchor,
      position: LdWindowPosition(
        above: !preferBelow,
        align: LdWindowAlign.center,
        offset: Offset(0, preferBelow ? offset : -offset),
      ),
      constraints: widget.constraints ?? const BoxConstraints(maxWidth: 360, maxHeight: 300),
      providers: <SingleChildWidget>[
        ListenableProvider<LdTheme>.value(value: theme),
        if (notifications != null)
          ListenableProvider<LdNotificationsController>.value(
            value: notifications,
          ),
        if (surfaceInfo != null) Provider<LdSurfaceInfo>.value(value: surfaceInfo),
      ],
      builder: _buildNativeWindowContent,
    );
    if (handle == null) {
      return;
    }

    _handle = handle;
    widget.onTriggered?.call();
    _tracker = LdWindowAnchorTracker(
      target: _anchorKey,
      onChanged: handle.updateAnchor,
    );
    unawaited(
      handle.closed.then((_) {
        if (mounted && identical(_handle, handle)) {
          _closeNativeHandle(closeHandle: false);
        }
      }),
    );
  }

  void _closeNativeHandle({bool closeHandle = true}) {
    _showTimer?.cancel();
    _showTimer = null;
    _tracker?.dispose();
    _tracker = null;
    final handle = _handle;
    _handle = null;
    if (handle != null && closeHandle) {
      handle.close();
    }
  }

  Rect? _anchorRect() {
    final renderObject = _anchorKey.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) {
      return null;
    }
    return MatrixUtils.transformRect(
      renderObject.getTransformTo(null),
      Offset.zero & renderObject.size,
    );
  }

  Widget _buildNativeWindowContent(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    // Match the Material tooltip style produced by `getMaterialTheme` so native
    // and overlay tooltips have the same font size and line height. In
    // particular, do not apply `ldBuildTextStyle`'s paragraph line height
    // (1.7), which makes native tooltips look far too spacious.
    final style = widget.textStyle ??
        TextStyle(
          color: theme.text,
          package: theme.fontFamilyPackage,
          fontFamily: theme.fontFamily,
          fontFamilyFallback: theme.fontFamilyFallback,
          fontSize: theme.paragraphSize(LdSize.s),
        );
    final Widget content;
    if (widget.richMessage != null) {
      content = Text.rich(
        widget.richMessage!,
        style: style,
        textAlign: widget.textAlign,
        maxLines: 8,
        overflow: TextOverflow.ellipsis,
      );
    } else {
      content = Text(
        widget.message ?? '',
        style: style,
        textAlign: widget.textAlign,
        maxLines: 8,
        overflow: TextOverflow.ellipsis,
      );
    }
    return Container(
      padding: widget.padding ?? const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: widget.decoration ??
          BoxDecoration(
            color: theme.surface,
            borderRadius: theme.radius(LdSize.s),
            border: Border.all(
              color: theme.floatingBorder,
              width: theme.borderWidth,
              strokeAlign: BorderSide.strokeAlignOutside,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(32),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
      child: content,
    );
  }

  Widget _buildNativeAnchor(
    BuildContext context, {
    required Duration delay,
    required Duration dismissDelay,
    required Duration warmWindow,
    required String message,
  }) {
    final child = widget.child ?? const SizedBox.shrink();
    return MouseRegion(
      onEnter: (event) {
        _handleMouseEnter(
          event,
          delay: delay,
          dismissDelay: dismissDelay,
          warmWindow: warmWindow,
        );
        if (event.kind == PointerDeviceKind.mouse) {
          _scheduleNativeShow(delay);
        }
      },
      onExit: (event) {
        _showTimer?.cancel();
        _showTimer = null;
        _closeNativeHandle();
        _handleMouseExit(event);
      },
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _closeNativeHandle(),
        child: Semantics(
          tooltip: widget.excludeFromSemantics == true ? null : message,
          child: KeyedSubtree(key: _anchorKey, child: child),
        ),
      ),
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

        final adapter = widget.windowMode == LdWindowMode.disabled ? null : LdWindowingScope.maybeAdapter(context);
        _nativeAdapter = adapter;
        if (adapter != null) {
          return _buildNativeAnchor(
            context,
            delay: delay,
            dismissDelay: exitDuration,
            warmWindow: warmWindow,
            message: message,
          );
        }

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
