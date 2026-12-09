import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter/src/preview_wrapper.dart';
import 'package:liquid_flutter/src/touchable/vague_color.dart';
import 'package:liquid_log/liquid_log.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

part 'button.variants.g.dart';

/// The visual style of an [LdButton].
enum LdButtonMode {
  /// Solid filled background. The default and highest-emphasis style.
  filled,

  /// Transparent with a visible border.
  outline,

  /// Fully transparent — no background or border at rest.
  ghost,

  /// Subtle tinted background, lower emphasis than [filled].
  vague,
}

@LiquidMultiPreview(name: 'LdButton – filled')
Widget ldButtonFilledPreview() => LdButton(
      onPressed: () async {},
      child: const Text('Button'),
    );

@LiquidMultiPreview(name: 'LdButton – outline')
Widget ldButtonOutlinePreview() => LdButton.outline(
      onPressed: () async {},
      child: const Text('Button'),
    );

@LiquidMultiPreview(name: 'LdButton – ghost')
Widget ldButtonGhostPreview() => LdButton.ghost(
      onPressed: () async {},
      child: const Text('Button'),
    );

@LiquidMultiPreview(name: 'LdButton – disabled')
Widget ldButtonDisabledPreview() => LdButton(
      onPressed: () async {},
      disabled: true,
      child: const Text('Disabled'),
    );

@LiquidMultiPreview(name: 'LdButton – with leading icon')
Widget ldButtonLeadingPreview() => LdButton(
      onPressed: () async {},
      leading: const Icon(LucideIcons.save),
      child: const Text('Save'),
    );

@LiquidMultiPreview(name: 'LdButton – circular')
Widget ldButtonCircularPreview() => LdButton(
      onPressed: () async {},
      child: const Icon(LucideIcons.x),
    );

/// A pressable button with automatic loading state and error handling.
///
/// [LdButton] manages its own loading and error states when [autoLoading] is
/// `true` (the default). If [onPressed] throws, the button briefly shows an
/// error indication before resetting.
///
/// ## Basic usage
///
/// ```dart
/// LdButton(
///   onPressed: () async {
///     await saveData();
///   },
///   child: const Text('Save'),
/// )
/// ```
///
/// ## Modes
///
/// Control the visual style with [mode] ([LdButtonMode]). Convenience
/// constructors `LdButton.ghost`, `LdButton.outline`, and `LdButton.vague`
/// are available as shorthand.
///
/// ## Interactive playground
///
/// <!-- demo:LdButtonPlayground -->
///
/// ## Leading and trailing icons
///
/// Pass an icon to [leading] or [trailing]. Do not set an explicit `size` on
/// the icon — the button derives the correct size from its own [size] param.
///
/// <!-- demo:LdButtonLeadingTrailing -->
///
/// ## Disabled
///
/// <!-- demo:LdButtonDisabled -->
///
/// ## Circular / icon-only
///
/// Passing an [Icon] as [child] automatically renders a circular button.
/// Set [circular] explicitly to override this behaviour.
///
/// <!-- demo:LdButtonCircular -->
///
/// ## Full width
///
/// <!-- demo:LdButtonFullWidth -->
///
/// ## Error state
///
/// When [onPressed] throws, the button automatically shows an error state.
/// Throw an [LdLocalizedException] to surface a human-readable message.
///
/// <!-- demo:LdButtonError -->
///
/// ## Context configuration
///
/// Use [LdButtonConfigProvider] to apply default [LdButtonConfig] values to
/// all buttons within a subtree — useful for toolbars and button groups.
///
/// <!-- demo:LdButtonConfig -->
@Variants([
  Variant('ghost', defaults: {'mode': 'LdButtonMode.ghost'}),
  Variant('vague', defaults: {'mode': 'LdButtonMode.vague'}),
  Variant('outline', defaults: {'mode': 'LdButtonMode.outline'}),
  Variant('filled', defaults: {'mode': 'LdButtonMode.filled'}),
  Variant('warning', defaults: {'color': 'LdTheme.of(context).warning'}),
  Variant('error', defaults: {'color': 'LdTheme.of(context).error'}),
  Variant('success', defaults: {'color': 'LdTheme.of(context).success'}),
])
class _LdButtonWidget extends StatefulWidget {
  /// The primary label or content of the button.
  final Widget child;

  /// Called when the button is tapped. May be async; errors are caught
  /// automatically when [autoLoading] is `true`.
  final FutureOr<void> Function() onPressed;

  /// Called whenever the hover state changes.
  final FutureOr<void> Function(bool isHovering)? onHover;

  /// Prevents interaction when `true`.
  final bool disabled;

  /// An optional focus node to control focus programmatically.
  final FocusNode? focusNode;

  /// Widget placed after [child] inside the button.
  final Widget? trailing;

  /// Widget placed before [child] inside the button.
  final Widget? leading;

  /// Drives the loading state externally. Prefer [autoLoading] for most cases.
  final bool loading;

  /// The color scheme for the button. Defaults to the theme's primary color.
  final LdColor? color;

  /// Fixed width of the button. Use `double.infinity` for full-width.
  final double? width;

  /// When `true` (default), the button manages its own loading and error
  /// states by wrapping [onPressed] automatically.
  final bool autoLoading;

  /// Circular progress value (0–1). `null` shows an indeterminate spinner.
  final double? progress;

  /// Whether to request focus automatically when the widget is first built.
  final bool autoFocus;

  /// Disables the press-squeeze scale animation.
  final bool disableSqueeze;

  /// When `true`, tapping does not request focus for the button — the
  /// currently focused node keeps focus (e.g. a compose input's soft
  /// keyboard stays open).
  final bool noFocusOnTap;

  /// The visual style of the button. Defaults to [LdButtonMode.filled].
  final LdButtonMode mode;

  /// Overrides the default center alignment of button content.
  final MainAxisAlignment? alignment;

  /// Stable Component Identity for interaction logging.
  ///
  /// Falls back to a public `ValueKey<String>` and then to the nearest
  /// `LdEventIdentityScope`. Buttons without identity are not logged.
  final String? eventKey;

  /// Whether pressing this button emits an interaction event.
  ///
  /// `null` inherits the global `LdLogConfig.logEvents` setting.
  final bool? logEvents;

  /// Size of the button. Defaults to [LdSize.m].
  final LdSize size;

  /// When `true`, renders the button in an active/pressed appearance.
  final bool? active;

  /// Forces circular shape. Inferred automatically when [child] is an [Icon].
  final bool? circular;

  /// Overrides the default corner radius derived from the theme.
  final BorderRadius? borderRadius;

  /// Custom text shown while loading. Defaults to the localized "Loading" string.
  final String? loadingText;

  /// Custom text shown on error. Defaults to the exception message or
  /// the localized "Failed" string.
  final String? errorText;

  const _LdButtonWidget({
    required this.child,
    required this.onPressed,
    @ContextConfigurable() this.autoLoading = true,
    @ContextConfigurable() this.borderRadius,
    @ContextConfigurable() this.color,
    @ContextConfigurable() this.active,
    @ContextConfigurable() this.width,
    @ContextConfigurable() this.onHover,
    @ContextConfigurable() this.disabled = false,
    @ContextConfigurable() this.focusNode,
    this.autoFocus = false,
    @ContextConfigurable() this.alignment,
    this.leading,
    @ContextConfigurable() this.circular,
    this.loading = false,
    this.loadingText,
    this.errorText,
    @ContextConfigurable() this.mode = LdButtonMode.filled,
    this.progress,
    @ContextConfigurable() this.size = LdSize.m,
    this.trailing,
    @ContextConfigurable() this.disableSqueeze = false,
    this.noFocusOnTap = false,
    this.eventKey,
    this.logEvents,
  });

  @override
  State<_LdButtonWidget> createState() => _LdButtonState();
}

class _LdButtonState extends State<_LdButtonWidget> {
  bool _loading = false;

  bool _failed = false;

  LdException? _error;

  @override
  void initState() {
    super.initState();
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(FlagProperty('_loading', value: _loading, ifTrue: 'loading'))
      ..add(FlagProperty('_failed', value: _failed, ifTrue: 'failed'))
      ..add(DiagnosticsProperty<LdException?>('_error', _error))
      ..add(DiagnosticsProperty('widget.onPressed', widget.onPressed))
      ..add(DiagnosticsProperty('widget.child', widget.child))
      ..add(StringProperty('widget.loadingText', widget.loadingText))
      ..add(StringProperty('widget.errorText', widget.errorText))
      ..add(DiagnosticsProperty('widget.leading', widget.leading))
      ..add(DiagnosticsProperty('widget.trailing', widget.trailing))
      ..add(DiagnosticsProperty('widget.autoLoading', widget.autoLoading))
      ..add(DiagnosticsProperty('widget.active', widget.active))
      ..add(DiagnosticsProperty('_circular', _circular))
      ..add(DiagnosticsProperty('widget.disabled', widget.disabled))
      ..add(DiagnosticsProperty('widget.disableSqueeze', widget.disableSqueeze))
      ..add(DiagnosticsProperty('widget.alignment', widget.alignment))
      ..add(EnumProperty('widget.mode', widget.mode))
      ..add(EnumProperty('widget.size', widget.size))
      ..add(DiagnosticsProperty('widget.color', widget.color))
      ..add(DoubleProperty('widget.width', widget.width));
  }

  // Button themes are determined using the theme provider
  LdTheme get _theme => Provider.of<LdTheme>(context, listen: true);

  LdControlGroupScope? get _scope => LdControlGroupScope.of(context);

  /// The public [LdButton] key, used as a fallback Component Identity.
  ///
  /// The generated public wrapper does not forward its key to the private
  /// stateful widget, so the key is read from the ancestor widget.
  Key? get _loggingKey => LdLog.ancestorWidgetKey<LdButton>(context);

  /// The button reads its size from an enclosing [LdInputGroup] when present so
  /// every member of the group renders uniformly.
  LdSize get _size => _scope?.size ?? widget.size;

  Widget get _child {
    return Flexible(
      fit: FlexFit.loose,
      child: widget.child,
    );
  }

  Widget? get _trailing {
    return widget.trailing;
  }

  MainAxisAlignment get _alignment {
    return MainAxisAlignment.center;
  }

  bool get centerText {
    return _alignment == MainAxisAlignment.center || _alignment == MainAxisAlignment.spaceBetween;
  }

  Widget get _buttonContent {
    final theme = LdTheme.of(context);
    return Row(
      mainAxisSize: widget.width == double.infinity ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisAlignment: _alignment,
      spacing: theme.labelSize(_size) / 2,
      children: [
        if (widget.leading != null) _leading!,
        _child,
        if (widget.trailing != null) _trailing!,
      ],
    );
  }

  Widget? get _leading {
    return widget.leading!;
  }

  Widget _loadingContent(LdColorBundle bundle) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
            height: _theme.paragraphSize(_size) / 1.5,
            width: _theme.paragraphSize(_size) / 1.5,
            child: CircularProgressIndicator(
              value: widget.progress ?? (ldDisableAnimations ? 0.5 : null),
              strokeWidth: 2,
              color: bundle.text,
            )),
        if (!_circular) ...[
          ldSpacerS,
          widget.loadingText != null
              ? Text(widget.loadingText!)
              : Text(
                  LiquidLocalizations.of(context).loading,
                )
        ]
      ],
    );
  }

  void _onTap() async {
    if (widget.disabled) {
      return;
    }

    LdLog.interaction(
      context,
      action: 'pressed',
      componentType: 'button',
      eventKey: widget.eventKey,
      widgetKey: _loggingKey,
      logEvents: widget.logEvents,
    );

    if (widget.autoLoading) {
      setState(() {
        _loading = true;
        _failed = false;
        _error = null;
      });
    }
    try {
      await widget.onPressed();
    } catch (e, stackTrace) {
      if (mounted) {
        LdLog.interaction(
          context,
          action: 'failed',
          componentType: 'button',
          eventKey: widget.eventKey,
          widgetKey: _loggingKey,
          logEvents: widget.logEvents,
          level: LiquidLogLevel.error,
          error: e,
          stackTrace: stackTrace,
        );
      }
      if (widget.autoLoading && mounted) {
        setState(() {
          _loading = false;
          _failed = true;
          if (e is LdException) {
            _error = e;
          }
        });

        HapticFeedback.heavyImpact().then((value) async {
          await Future.delayed(const Duration(milliseconds: 200));
          HapticFeedback.heavyImpact();
        });
        await Future.delayed(const Duration(milliseconds: 1500));

        if (mounted) {
          setState(() {
            _failed = false;
          });
        }
      }
      rethrow;
    }
    if (widget.autoLoading && mounted) {
      setState(() {
        _loading = false;
      });
    }
  }

  @override
  void didUpdateWidget(covariant _LdButtonWidget oldWidget) {
    if (oldWidget.loading != widget.loading) {
      setState(() {
        _loading = widget.loading;
        _failed = false;
      });
    }

    super.didUpdateWidget(oldWidget);
  }

  bool get _circular {
    return widget.circular ?? (widget.child is Icon);
  }

  @override
  Widget build(BuildContext context) {
    var isLoading = widget.loading || (_loading && widget.autoLoading);

    LdColor color;

    if (widget.color != null) {
      color = widget.color!;
    } else {
      color = _theme.palette.primary;
    }

    if (_failed) {
      color = _theme.error;
    }

    return LdTouchableSurface(
      focusNode: widget.focusNode,
      noFocusOnTap: widget.noFocusOnTap,
      hitTestBehavior: HitTestBehavior.opaque,
      autoFocus: widget.autoFocus,
      onHover: widget.onHover,
      active: widget.active ?? false,
      disabled: widget.disabled || isLoading,
      trackPan: true,
      onPressed: _onTap,
      builder: (context, status, _) => Builder(builder: (context) {
        final colors = switch (widget.mode) {
          (LdButtonMode.filled) => solidColor(color, _theme, status),
          (LdButtonMode.ghost) => ghostColor(color, _theme, status),
          (LdButtonMode.outline) => outlineColor(color, _theme, status),
          (LdButtonMode.vague) => vagueColor(color, _theme, status),
        };
        return Semantics(
          button: true,
          enabled: !widget.disabled,
          focused: status.focus,
          child: _ButtonShape(
              panOffset: status.panOffset,
              colors: colors,
              status: status,
              center: centerText,
              circular: _circular,
              width: widget.width,
              disableSqueeze: widget.disableSqueeze,
              mode: widget.mode,
              borderRadius: _scope != null
                  ? _scope!.radiusFor(_theme, Directionality.of(context), explicit: widget.borderRadius)
                  : widget.borderRadius ?? _theme.radius(LdSize.s),
              size: _size,
              child: AnimatedSize(
                  duration: 200.ms,
                  child: Stack(alignment: Alignment.center, children: [
                    AnimatedOpacity(
                      duration: const Duration(
                        milliseconds: 200,
                      ),
                      opacity: !isLoading && !_failed ? 1 : 0,
                      child: _buttonContent,
                    ),
                    LdSpring(
                      dampingCoefficient: 5,
                      position: isLoading ? 0 : 1,
                      child: isLoading ? _loadingContent(colors) : const SizedBox(),
                      builder: (context, state, child) {
                        return Transform.translate(
                          offset: Offset(0, 20 * state.position),
                          child: child,
                        );
                      },
                    ),
                    LdSpring(
                      position: _failed ? 0 : 1,
                      builder: (context, state, _) {
                        if (!_failed) {
                          return const SizedBox();
                        }

                        if (_circular) {
                          return const Icon(
                            LucideIcons.x,
                          );
                        }

                        final errorText = widget.errorText ??
                            _error?.localize(context).message ??
                            LiquidLocalizations.of(context).failed;

                        return Transform.translate(
                          offset: Offset(0, 20 * state.position),
                          child: Text(errorText),
                        );
                      },
                    ),
                  ]))),
        );
      }),
    );
  }
}

/// Build the button shape
class _ButtonShape extends StatelessWidget {
  final LdButtonMode mode;
  final LdColorBundle colors;
  final BorderRadius? borderRadius;
  final bool center;
  final LdSize size;
  final double? width;
  final bool disableSqueeze;
  final bool circular;

  final Widget child;

  final LdTouchableStatus status;

  final Offset? panOffset;

  const _ButtonShape({
    required this.mode,
    required this.size,
    required this.colors,
    required this.child,
    this.width,
    required this.status,
    required this.circular,
    required this.center,
    this.borderRadius,
    this.panOffset,
    required this.disableSqueeze,
  });

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(EnumProperty<LdButtonMode>('mode', mode))
      ..add(DiagnosticsProperty<LdColorBundle>('colors', colors))
      ..add(DiagnosticsProperty<BorderRadius?>('borderRadius', borderRadius))
      ..add(FlagProperty('center', value: center, ifTrue: 'center'))
      ..add(EnumProperty<LdSize>('size', size))
      ..add(DoubleProperty('width', width))
      ..add(FlagProperty('disableSqueeze', value: disableSqueeze, ifTrue: 'disableSqueeze'))
      ..add(FlagProperty('circular', value: circular, ifTrue: 'circular'))
      ..add(DiagnosticsProperty<Widget>('child', child))
      ..add(DiagnosticsProperty<Offset?>('panOffset', panOffset));
  }

  Border? _border(BuildContext context) {
    switch (mode) {
      case LdButtonMode.outline:
        final theme = LdTheme.of(context, listen: true);
        final scope = LdControlGroupScope.of(context);
        if (scope != null) {
          return scope.borderFor(theme, colors.border, Directionality.of(context));
        }
        return Border.all(
          color: colors.border,
          width: theme.borderWidth,
        );
      default:
        return null;
    }
  }

  /// Extra icon size for circular buttons. Padding is reduced by half the bump
  /// on each side so the outer size stays aligned with other compact controls.
  double _circularSizeBump(BuildContext context) {
    if (!circular) {
      return 0;
    }
    final theme = LdTheme.of(context);
    return switch (size) {
      LdSize.xs => switch (theme.themeSize) {
          LdThemeSize.s => 1,
          LdThemeSize.m => 2,
          LdThemeSize.l => 3,
        },
      LdSize.s => switch (theme.themeSize) {
          LdThemeSize.s => 2,
          LdThemeSize.m => 4,
          LdThemeSize.l => 4,
        },
      LdSize.m => switch (theme.themeSize) {
          LdThemeSize.s => 3,
          LdThemeSize.m => 6,
          LdThemeSize.l => 6,
        },
      LdSize.l => switch (theme.themeSize) {
          LdThemeSize.s => 2,
          LdThemeSize.m => 8,
          LdThemeSize.l => 6,
        },
    };
  }

  EdgeInsets _padding(BuildContext context) {
    final theme = LdTheme.of(context);

    final border = _border(context);
    // Per-side compensation: seam edges carry half the border width.
    final borderInsets = EdgeInsets.fromLTRB(
      border?.left.width ?? 0,
      border?.top.width ?? 0,
      border?.right.width ?? 0,
      border?.bottom.width ?? 0,
    );
    final inset = theme.controlContentPadding(size);
    // Icon grows by [_circularSizeBump]; split that across both sides so the
    // outer diameter still matches text buttons / inputs.
    final bumpInsets = EdgeInsets.all(_circularSizeBump(context) / 2);

    if (circular) {
      return EdgeInsets.all(inset.top) - bumpInsets - borderInsets;
    }

    return inset - borderInsets;
  }

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final panDistance = sqrt(pow(status.panOffset?.dx ?? 0, 2) + pow(status.panOffset?.dy ?? 0, 2));

    // Icon-only buttons are circular by contract; a zero theme radius is the
    // one case where the shape follows the theme and becomes square.
    final isCircle = circular && theme.radiusSize(LdSize.l) > 0;

    double squeezeFactor = 0;

    if (!disableSqueeze && status.pressed) {
      squeezeFactor = panDistance * 0.01 + 0.01;
    }

    return LdSpring(
      position: squeezeFactor,
      initialPosition: squeezeFactor,
      builder: (context, state, child) {
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..scaleByDouble(
              min(0.05, state.position * 0.01) + 1,
              min(0.05, state.position * 0.01) + 1,
              1.0,
              1.0,
            ),
          child: Container(
            clipBehavior: Clip.hardEdge,
            key: const Key('ldButton_shape'),
            width: width,
            decoration: BoxDecoration(
              color: colors.surface,
              border: _border(context),
              borderRadius: isCircle
                  ? null
                  : circular
                      ? BorderRadius.zero
                      : borderRadius,
              boxShadow: [
                /*  if (mode == LdButtonMode.filled || mode == LdButtonMode.outline)
                  BoxShadow(
                    color: colors.surface.withAlpha(100),
                    blurRadius: max(0, state.position * 10),
                    offset: const Offset(0, 0),
                  ), */
                if (mode == LdButtonMode.filled || mode == LdButtonMode.outline)
                  BoxShadow(
                    color: theme.neutralShade(5).withAlpha(50),
                    blurRadius: 2,
                    offset: const Offset(0, 0),
                  ),
              ],
              shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
            ),
            child: child,
          ),
        );
      },
      child: Stack(
        children: [
          Padding(
            padding: _padding(context),
            child: DefaultTextStyle(
              textAlign: center ? TextAlign.center : null,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ldBuildTextStyle(
                theme,
                LdTextType.label,
                size,
                color: colors.text,
              ).copyWith(
                leadingDistribution: TextLeadingDistribution.even,
              ),
              child: IconTheme(
                data: IconThemeData(
                  color: colors.text,
                  opticalSize: theme.labelSize(size) + _circularSizeBump(context),
                  size: theme.labelSize(size) + _circularSizeBump(context),
                ),
                child: child,
              ),
            ),
          ),
          if (panOffset != null && status.pressed)
            Positioned(
              left: panOffset!.dx - 64,
              top: panOffset!.dy - 64,
              child: Container(
                key: const Key('ldButton_ripple'),
                width: 128,
                height: 128,
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 0.5,
                    colors: [
                      Colors.white.withAlpha(150),
                      Colors.white.withAlpha(0),
                    ],
                    stops: const [0, 1],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
