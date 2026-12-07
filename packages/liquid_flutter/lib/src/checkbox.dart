import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

import 'package:liquid_flutter/src/haptics.dart';
import 'package:liquid_flutter/src/preview_wrapper.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

part 'checkbox.variants.g.dart';

@LiquidMultiPreview(
  name: 'LdCheckbox checked',
)
Widget ldCheckboxPreview() {
  return const LdCheckbox(
    checked: true,
    label: 'Checkbox',
  );
}

@LiquidMultiPreview(
  name: 'LdCheckbox unchecked',
)
Widget ldCheckboxPreviewUnchecked() {
  return const LdCheckbox(
    checked: false,
    label: 'Checkbox',
  );
}

/// A checkbox control.
@Variants([
  Variant('success', defaults: {'color': 'LdTheme.of(context).success'}),
  Variant('warning', defaults: {'color': 'LdTheme.of(context).warning'}),
  Variant('error', defaults: {'color': 'LdTheme.of(context).error'}),
])
class _LdCheckboxWidget extends StatefulWidget {
  final String? label;
  final bool checked;
  final bool disabled;
  final FocusNode? focusNode;

  final LdSize size;
  final Function(bool)? onChanged;
  final LdColor? color;

  /// Stable Component Identity for interaction logging.
  ///
  /// Falls back to a public `ValueKey<String>` and then to the nearest
  /// `LdEventIdentityScope`. Checkboxes without identity are not logged.
  final String? eventKey;

  /// Whether this checkbox emits interaction events.
  ///
  /// `null` inherits the global `LdLogConfig.logEvents` setting.
  final bool? logEvents;

  /// Whether the new value is captured.
  ///
  /// `null` inherits the global `LdLogConfig.captureValues` setting.
  final bool? captureValue;

  @ContextConfigurable()
  const _LdCheckboxWidget({
    this.label,
    this.checked = false,
    this.onChanged,
    this.color,
    this.focusNode,
    this.size = LdSize.m,
    this.disabled = false,
    this.eventKey,
    this.logEvents,
    this.captureValue,
  });

  @override
  State<_LdCheckboxWidget> createState() => _LdCheckboxState();
}

class _LdCheckboxState extends State<_LdCheckboxWidget> {
  /// The public [LdCheckbox] key, used as a fallback Component Identity.
  ///
  /// The generated public wrapper does not forward its key to the private
  /// widget, so the key is read from the ancestor widget.
  Key? get _loggingKey => context.findAncestorWidgetOfExactType<LdCheckbox>()?.key;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final scope = LdControlGroupScope.of(context);

    final color = widget.color ?? theme.palette.primary;

    final size = (scope?.size ?? widget.size).clamp(LdSize.s, LdSize.l);

    final checkboxSize = theme.labelSize(size) * 1.5;

    return LdTouchableSurface(
      key: const Key('ldCheckbox_touchable'),
      hitTestBehavior: HitTestBehavior.opaque,
      disabled: widget.disabled,
      focusNode: widget.focusNode,
      onPressed: () {
        if (widget.onChanged != null) {
          final next = !widget.checked;
          LdLog.interaction(
            context,
            action: 'changed',
            componentType: 'checkbox',
            eventKey: widget.eventKey,
            widgetKey: _loggingKey,
            value: next.toString(),
            logEvents: widget.logEvents,
            captureValue: widget.captureValue,
          );
          widget.onChanged!(next);
        }
        LdHaptics.vibrate(HapticsType.selection);
      },
      builder: (context, status, _) => Builder(builder: (context) {
        final colors = switch (widget.checked) {
          true => solidColor(color, theme, status),
          false => outlineColor(color, theme, status),
        };
        final frame = Container(
          key: const ValueKey("frame"),
          height: checkboxSize,
          width: checkboxSize,
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border.all(
              color: colors.border,
              width: 2,
            ),
            borderRadius: LdTheme.of(context).radius(size.adjust(-2)),
          ),
          child: Opacity(
            opacity: widget.checked ? 1 : 0,
            child: Icon(
              key: const ValueKey("checkmark"),
              LucideIcons.check,
              color: colors.text,
              size: theme.labelSize(size),
            ),
          ),
        );

        if (scope != null) {
          // Joining an [LdInputGroup]: frame the (label-free) checkbox in a
          // control-height slot that carries the group's seam border and
          // position radius, matching the height of neighbouring inputs. The
          // label surfaces as a tooltip.
          return ldGroupLabelTooltip(
            context: context,
            label: widget.label,
            child: Semantics(
              checked: widget.checked,
              enabled: !widget.disabled,
              child: Container(
                key: const ValueKey("groupedFrame"),
                width: theme.controlHeight(size),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: theme.surface,
                  borderRadius: scope.radiusFor(theme, Directionality.of(context)),
                  border: scope.borderFor(theme, theme.border, Directionality.of(context)),
                ),
                child: Transform.translate(
                  offset: const Offset(0, 1),
                  child: frame,
                ),
              ),
            ),
          );
        }

        return Semantics(
          checked: widget.checked,
          enabled: !widget.disabled,
          label: widget.label,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            textBaseline: TextBaseline.alphabetic,
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform.translate(
                offset: Offset(0, 1),
                child: frame,
              ),
              if (widget.label != null)
                LdText.l(
                  widget.label ?? '',
                  size: widget.size,
                )
            ],
          ).spaceXS(),
        );
      }),
    );
  }
}
