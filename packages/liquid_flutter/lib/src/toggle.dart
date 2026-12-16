import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

import 'package:liquid_flutter/src/haptics.dart';
import 'package:provider/provider.dart';

// a switch that can be turned on and off
class LdToggle extends StatefulWidget {
  final String? label;
  final bool checked;
  final LdSize size;

  final bool disabled;
  final Function(bool)? onChanged;
  final LdColor? color;

  /// Stable Component Identity for interaction logging.
  ///
  /// Falls back to a public `ValueKey<String>` and then to the nearest
  /// `LdEventIdentityScope`. Toggles without identity are not logged.
  final String? eventKey;

  /// Whether this toggle emits interaction events.
  ///
  /// `null` inherits the global `LdLogConfig.logEvents` setting.
  final bool? logEvents;

  /// Whether the new value is captured.
  ///
  /// `null` inherits the global `LdLogConfig.captureValues` setting.
  final bool? captureValue;

  const LdToggle(
      {this.label,
      required this.checked,
      this.size = LdSize.m,
      this.onChanged,
      this.color,
      this.disabled = false,
      this.eventKey,
      this.logEvents,
      this.captureValue,
      super.key});

  @override
  State<LdToggle> createState() => _LdToggleState();
}

class _LdToggleState extends State<LdToggle> with SingleTickerProviderStateMixin {
  @override
  void initState() {
    super.initState();
  }

  LdTheme get _theme => Provider.of<LdTheme>(context, listen: false);

  void _onTap() {
    if (widget.onChanged != null) {
      final next = !widget.checked;
      if (!widget.disabled) {
        LdLog.interaction(
          context,
          action: 'changed',
          componentType: 'toggle',
          eventKey: widget.eventKey,
          widgetKey: widget.key,
          value: next.toString(),
          logEvents: widget.logEvents,
          captureValue: widget.captureValue,
        );
      }
      LdHaptics.vibrate(HapticsType.selection);
      widget.onChanged!(next);
    }
  }

  double get _thumbSize {
    double size;
    switch (LdTheme.of(context, listen: true).themeSize) {
      case LdThemeSize.l:
        size = 20;
        break;
      case LdThemeSize.m:
        size = 16;
        break;
      case LdThemeSize.s:
        size = 12;
        break;
    }
    switch (widget.size) {
      case LdSize.l:
        return size * 1.5;
      case LdSize.m:
        return size;
      case LdSize.s:
        return size * 0.75;
      case LdSize.xs:
        return size * 0.5;
    }
  }

  double get _gap {
    switch (widget.size) {
      case LdSize.l:
        return 4;
      case LdSize.m:
        return 2.5;
      case LdSize.s:
      case LdSize.xs:
        return 2;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.color ?? _theme.palette.primary;
    final maxR = LdTheme.of(context, listen: true).radiusSize(LdSize.m);

    return LdTouchableSurface(
      onPressed: _onTap,
      disabled: widget.disabled,
      active: widget.checked,
      builder: (contxt, status, _) {
        final thumbColor = switch ((widget.checked, status.hovering)) {
          (true, true) => colors.contrastingText(colors.idle(_theme.isDark)),
          (true, false) => colors.contrastingText(colors.idle(_theme.isDark)),
          (false, true) => _theme.neutralShade(2),
          (false, false) => _theme.neutralShade(1),
        };

        final background = switch ((widget.checked, status.hovering)) {
          (true, true) => colors.idle(_theme.isDark),
          (true, false) => colors.hover(_theme.isDark),
          (false, true) => _theme.neutralShade(5),
          (false, false) => _theme.neutralShade(4),
        };

        return Semantics(
          toggled: widget.checked,
          focusable: !widget.disabled,
          label: widget.label,
          enabled: !widget.disabled,
          onTap: _onTap,
          child: LdSpring(
            springConstant: 20,
            dampingCoefficient: 5,
            position: status.pressed ? 1 : 0,
            builder: (context, tapState, child) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Transform.scale(
                    scale: 1 - tapState.position * 0.1,
                    child: Container(
                      padding: EdgeInsets.all(_gap),
                      height: _thumbSize + 2 * _gap,
                      clipBehavior: Clip.hardEdge,
                      width: _thumbSize * 2 + 2 * _gap,
                      decoration: BoxDecoration(
                        color: background,
                        borderRadius: BorderRadius.circular(
                          min((_thumbSize + 2 * _gap) / 2, maxR),
                        ),
                      ),
                      child: Row(children: [
                        LdSpring(
                          springConstant: 20,
                          dampingCoefficient: 20,
                          position: (widget.checked ? _thumbSize : 0) + (tapState.position * 0.1),
                          initialPosition: widget.checked ? _thumbSize : 0,
                          builder: (context, state, child) => Transform.translate(
                              offset: Offset(state.position, 0),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 100),
                                decoration: BoxDecoration(
                                  color: thumbColor,
                                  // A circular thumb unless the theme radius is
                                  // smaller than its half-size (e.g. sharp mode).
                                  shape: maxR >= _thumbSize / 2 ? BoxShape.circle : BoxShape.rectangle,
                                  borderRadius: maxR >= _thumbSize / 2
                                      ? null
                                      : BorderRadius.circular(min(_thumbSize / 2, maxR)),
                                ),
                                height: _thumbSize,
                                width: _thumbSize + (2 * state.velocity).clamp(0, _gap),
                              )),
                        ),
                      ]),
                    ),
                  ),
                  if (widget.label != null) Flexible(child: LdText.l(widget.label!, size: widget.size)),
                ],
              ).spaceS();
            },
          ),
        );
      },
    );
  }
}
