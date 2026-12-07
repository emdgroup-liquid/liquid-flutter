import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

import 'package:liquid_flutter/src/haptics.dart';

class LdSwitch<T> extends StatelessWidget {
  final Function(T)? onChanged;
  final LdSize size;
  final Map<T, Widget> children;
  final String? label;
  final LdColor? color;
  final bool disabled;
  final T value;
  final bool expand;

  /// Stable Component Identity for interaction logging.
  ///
  /// Falls back to a public `ValueKey<String>` and then to the nearest
  /// `LdEventIdentityScope`. Switches without identity are not logged.
  final String? eventKey;

  /// Whether this switch emits interaction events.
  ///
  /// `null` inherits the global `LdLogConfig.logEvents` setting.
  final bool? logEvents;

  /// Whether the selected option is captured.
  ///
  /// `null` inherits the global `LdLogConfig.captureValues` setting.
  final bool? captureValue;

  const LdSwitch({
    super.key,
    required this.children,
    required this.value,
    this.disabled = false,
    this.label,
    this.size = LdSize.m,
    this.color,
    this.onChanged,
    this.expand = false,
    this.eventKey,
    this.logEvents,
    this.captureValue,
  });

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final scope = LdControlGroupScope.of(context);
    final textDirection = Directionality.of(context);
    final effectiveSize = scope?.size ?? size;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null && scope == null)
          LdText.l(
            label!,
            size: effectiveSize,
          ),
        ldGroupLabelTooltip(
          context: context,
          label: label,
          child: Container(
            clipBehavior: Clip.hardEdge,
            decoration: BoxDecoration(
              borderRadius: scope?.radiusFor(theme, textDirection) ?? theme.radius(LdSize.s),
              border: scope != null
                  ? scope.borderFor(theme, theme.border, textDirection)
                  : Border.all(
                      color: theme.border,
                      width: theme.borderWidth,
                      strokeAlign: BorderSide.strokeAlignOutside,
                    ),
            ),
            child: IntrinsicHeight(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var entry in children.entries)
                    ..._buildItem(context, theme, entry.key, entry.value, effectiveSize)
                ],
              ),
            ),
          ),
        ),
      ],
    ).spaceS();
  }

  int get activeIndex => children.keys.toList().indexOf(value);

  List<Widget> _buildItem(BuildContext context, LdTheme theme, T key, Widget child, LdSize size) {
    var isSelected = key == value;

    var index = children.keys.toList().indexOf(key);

    return [
      Flexible(
        fit: expand ? FlexFit.tight : FlexFit.loose,
        child: LdTouchableSurface(
          active: isSelected,
          onPressed: () {
            LdHaptics.vibrate(HapticsType.selection);
            _onTap(context, key);
          },
          child: child,
          builder: (context, state, child) {
            final bundle = outlineColor(theme.palette.primary, theme, state);

            return IntrinsicWidth(
              child: Container(
                padding: theme.controlContentPadding(size) - EdgeInsets.all(theme.borderWidth),
                decoration: BoxDecoration(
                  color: bundle.surface,
                ),
                child: Align(
                  alignment: Alignment.center,
                  child: DefaultTextStyle(
                      style: ldBuildTextStyle(theme, LdTextType.label, size).copyWith(color: bundle.text),
                      child: child!),
                ),
              ),
            );
          },
        ),
      ),
      if (index < children.length - 1) VerticalDivider(color: theme.border, width: theme.borderWidth),
    ];
  }

  void _onTap(BuildContext context, T key) {
    if (!disabled) {
      LdLog.interaction(
        context,
        action: 'changed',
        componentType: 'switch',
        eventKey: eventKey,
        widgetKey: this.key,
        value: key.toString(),
        logEvents: logEvents,
        captureValue: captureValue,
      );
    }
    if (onChanged != null) {
      onChanged!(key);
    }
  }
}
