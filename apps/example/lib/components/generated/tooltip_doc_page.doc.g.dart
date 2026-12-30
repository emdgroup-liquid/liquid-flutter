// GENERATED FILE — do not edit manually.
// Regenerate with: melos run generate_docs
//
// Source: LdTooltip dartdoc comments.

import 'package:material_ui/material_ui.dart';
import 'package:liquid/components/component_page.dart';
import 'package:liquid/components/demo_registry.dart';
import 'package:liquid_flutter_md/liquid_flutter_md.dart';

class LdTooltipDocPage extends StatelessWidget {
  const LdTooltipDocPage({super.key});

  static const List<String> _apiComponents = ['LdTooltip', 'LdTooltipWarmthRegistry'];

  @override
  Widget build(BuildContext context) {
    return ComponentPage(
      path: 'lib/src/tooltip.dart',
      title: 'LdTooltip',
      category: 'Interaction',
      apiComponents: _apiComponents,
      demo: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LdMarkdown(
            data: r'''
A `Tooltip` with app-wide warm-up hover delays.

The first tooltip of an interaction waits `LdTheme.tooltipInitialDelay` before it appears. Once a tooltip has actually been shown and dismissed, neighbouring tooltips appear after `LdTheme.tooltipWarmDelay` (zero by default) until `LdTheme.tooltipWarmWindow` elapses after the previous tooltip was dismissed — then the polite delay returns.

Warmth is shared by every `LdTooltip` through `LdTooltipWarmthRegistry`, which `LdThemeProvider` mounts. Without a provider each `LdTooltip` falls back to its own private registry, so it only warms itself.
''',
          ),
          demoRegistry['LdTooltipPlayground']!(),
          LdMarkdown(
            data: r'''
Timings are read when they are needed rather than cached at mount time: changing `LdTheme.tooltipInitialDelay`, `LdTheme.tooltipWarmDelay` or `LdTheme.tooltipWarmWindow` applies to the next hover.

## Forwarded parameters

`LdTooltip` mirrors the `Tooltip` parameters used in this repository, so it is a drop-in replacement. Everything below is forwarded to `Tooltip` verbatim, except where noted:

| Parameter | Notes |
| --- | --- |
| `message`, `richMessage` | One must be non-null, as on `Tooltip`. |
| `child` | Wrapped innermost in a `MouseRegion` used for hover tracking. |
| `preferBelow`, `verticalOffset`, `constraints` | Placement. |
| `excludeFromSemantics` | Semantics are unchanged. |
| `decoration`, `textStyle`, `textAlign`, `padding`, `margin` | Styling. |
| `showDuration`, `exitDuration` | Timings of the tooltip itself. |
| `triggerMode`, `enableTapToDismiss`, `onTriggered` | Behaviour. |
| `waitDuration` | Overridden while the app is warm — see below. |

Deliberately not exposed (no usages in this repository): the deprecated `Tooltip.height`, plus `Tooltip.enableFeedback`, `Tooltip.mouseCursor`, `Tooltip.ignorePointer` and `Tooltip.positionDelegate`. They keep their `Tooltip` / `TooltipThemeData` defaults.

## Behaviour notes

- Warm state wins over an explicit `waitDuration`: while the app is warm a
  tooltip appears after `LdTheme.tooltipWarmDelay`, not after the delay the   caller asked for.
- The cold delay is resolved from `LdTheme.tooltipInitialDelay`, then from
  `TooltipThemeData.waitDuration`, then 500 ms. The theme is read first   because `getMaterialTheme` derives `TooltipThemeData.waitDuration` from   the same value: that keeps runtime theme changes live even when the   `ThemeData` above this widget was built from an earlier snapshot. The   resolved delay is passed to `Tooltip` explicitly, so tooltips are polite   even under a bare `MaterialApp` whose theme was not built by   `getMaterialTheme`.
- `LdTheme` is subscribed with `listen: true`, so theme notifications and a
  replaced `LdTheme` instance both rebuild the tooltip with fresh timings.
- Hover tracking covers the child only. Moving onto a hoverable tooltip body
  (`ignorePointer: false`, i.e. `richMessage`) counts as leaving the child.
- `onTriggered` is forwarded unchanged, so callers keep their trigger
  callback.
- Changing `LdTheme.tooltipInitialDelay`, `LdTheme.tooltipWarmDelay` or
  `LdTheme.tooltipWarmWindow` at runtime applies to the next hover after the   change is built.
- `TooltipState.ensureTooltipVisible()` is not reachable through
  `LdTooltip`; show tooltips by hovering instead.
- Keyboard focus never shows tooltips; this is unchanged Material behaviour.
''',
          ),
          demoRegistry['LdTooltipWaitDuration']!(),
        ],
      ),
    );
  }
}
