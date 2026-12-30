import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter/src/preview_wrapper.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

@LiquidMultiPreview(name: 'LdTimeline – entries')
Widget ldTimelinePreview() {
  return const LdTimeline(
    items: [
      LdTimelineItem(
        title: Text('Incident reported'),
        time: Text('08:40'),
        subtitle: Text('A recent design system update caused inconsistent UI components across several pages.'),
        icon: LucideIcons.flame,
        color: shadRed,
        connectorLabel: Text('2 hours later…'),
      ),
      LdTimelineItem(
        title: Text('Incident paused'),
        time: Text('11:25'),
        subtitle: Text('Waiting for additional information from the engineering team.'),
        icon: LucideIcons.pause,
        color: shadAmber,
      ),
      LdTimelineItem(
        title: Text('Update requested'),
        time: Text('11:55'),
        subtitle: Text('Next update expected at 11:55, Aug 17'),
        icon: LucideIcons.check,
        color: shadGreen,
      ),
      LdTimelineItem(
        title: Text('Resolved'),
        time: Text('12:30'),
        subtitle: Text('Uses the default neutral dot when no icon is provided.'),
      ),
    ],
  );
}

/// Vertical timeline of [LdTimelineItem]s with a rail and optional gap labels.
///
/// Every item sits on a slim hairline rail. Items without an icon show a small
/// dot; items with an [LdTimelineItem.icon] show a tinted icon tile instead.
/// The item title and time share the first line, with the time trailing on the
/// right. Optional connector labels sit in a break of the rail, aligned with
/// the left edge of the nodes instead of the content column, so they read as
/// separators between entries rather than supporting copy.
class LdTimeline extends StatelessWidget {
  const LdTimeline({
    super.key,
    required this.items,
  });

  final List<LdTimelineItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final railWidth = _LdTimelineMetrics.nodeSize(theme) + _LdTimelineMetrics.gap(theme);

    return Table(
      columnWidths: <int, TableColumnWidth>{
        0: FixedColumnWidth(railWidth),
        1: const FlexColumnWidth(),
      },
      children: [
        for (var index = 0; index < items.length; index++) ...[
          items[index]._buildRow(context, _effectiveLineType(index)),
          if (items[index].connectorLabel != null) items[index]._buildConnectorRow(context),
        ],
      ],
    );
  }

  /// Caps the default [LdTimelineLineType.solid] line at the first and last
  /// item so a plain `LdTimeline(items: [...])` never shows dangling line ends.
  LdTimelineLineType _effectiveLineType(int index) {
    final lineType = items[index].lineType;
    if (lineType != LdTimelineLineType.solid) {
      return lineType;
    }
    if (items.length == 1) {
      return LdTimelineLineType.none;
    }
    if (index == 0) {
      return LdTimelineLineType.start;
    }
    if (index == items.length - 1) {
      return LdTimelineLineType.end;
    }
    return lineType;
  }
}

enum LdTimelineLineType {
  /// Fades in from the top and continues solid below the node.
  fadeStart,

  /// Solid line above and below the node (capped automatically at the timeline
  /// ends when used in [LdTimeline]).
  solid,

  /// Solid above the node and fades out towards the bottom.
  fadeEnd,

  /// No line above or below the node.
  none,

  /// Starts at the node and continues solid below it.
  start,

  /// Ends at the node after a solid line above it.
  end,
}

/// A single rail row used by [LdTimeline] (and list builders that need one row).
class LdTimelineItem {
  const LdTimelineItem({
    this.title,
    required this.time,
    this.subtitle,
    this.subContent,
    this.connectorLabel,
    this.icon,
    this.color,
    this.lineType = LdTimelineLineType.solid,
  });

  /// Accent color for the node, tinted icon tile and optional dot.
  final LdColor? color;

  /// When set, the node renders as a tinted icon tile instead of a small dot.
  final IconData? icon;

  /// Primary label shown on the first content line.
  final Widget? title;

  /// Controls the rail segments around this item.
  final LdTimelineLineType lineType;

  /// Secondary metadata aligned to the right of [title] (or shown alone when
  /// [title] is omitted).
  final Widget time;

  /// Muted supporting copy below the first line.
  final Widget? subtitle;

  /// Arbitrary widget rendered below the text content.
  final Widget? subContent;

  /// Optional gap label shown between this item and the next one, in a break
  /// of the rail aligned with the start of the node column.
  final Widget? connectorLabel;

  Widget _buildNode(LdTheme theme, Color accent, LdColor effectiveColor, bool onSurface) {
    if (icon == null) {
      final dotSize = _LdTimelineMetrics.dotSize(theme);
      return Container(
        width: dotSize,
        height: dotSize,
        decoration: BoxDecoration(
          color: accent,
          shape: BoxShape.circle,
        ),
      );
    }

    // Match LdTag's tinted background and high-contrast foreground so light
    // tones like warning stay legible on the small icon tile.
    final center = effectiveColor.center(theme.isDark);
    final background = (!onSurface ? center : effectiveColor.moveRelative(center, theme.isDark ? -2 : 2))
        .withAlpha(theme.isDark ? 50 : 100);
    final foreground = effectiveColor.moveRelative(
      center,
      onSurface ? (theme.isDark ? -4 : 4) : (theme.isDark ? -3 : 4),
    );

    final tileSize = _LdTimelineMetrics.tileSize(theme);
    return Container(
      width: tileSize,
      height: tileSize,
      decoration: BoxDecoration(
        color: background,
        border: Border.all(
          color: background,
          width: theme.borderWidth,
        ),
        borderRadius: theme.radius(LdSize.xs),
      ),
      child: Center(
        child: IconTheme(
          data: IconThemeData(
            size: theme.paragraphSize(LdSize.s),
            color: foreground,
          ),
          child: Icon(icon),
        ),
      ),
    );
  }

  TableRow build(BuildContext context) => _buildRow(context, lineType, includeConnectorLabel: true);

  TableRow _buildConnectorRow(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final railWidth = _LdTimelineMetrics.nodeSize(theme) + _LdTimelineMetrics.gap(theme);
    final connectorStyle = ldBuildTextStyle(
      theme,
      LdTextType.paragraph,
      LdSize.xs,
      color: theme.textMuted,
      lineHeight: 1.4,
    );

    return TableRow(
      children: [
        const SizedBox.shrink(),
        Padding(
          padding: EdgeInsets.symmetric(vertical: theme.paddingSize(size: LdSize.s)),
          child: Transform.translate(
            offset: Offset(-railWidth, 0),
            child: DefaultTextStyle(
              style: connectorStyle,
              child: connectorLabel!,
            ),
          ),
        ),
      ],
    );
  }

  TableRow _buildRow(
    BuildContext context,
    LdTimelineLineType effectiveLineType, {
    bool includeConnectorLabel = false,
  }) {
    final theme = LdTheme.of(context, listen: true);
    final nodeSize = _LdTimelineMetrics.nodeSize(theme);
    final effectiveColor = color ?? theme.palette.neutral;
    final accent = color?.center(theme.isDark) ?? (theme.isDark ? theme.neutralShade(5) : theme.neutralShade(7));
    final onSurface = LdSurfaceInfo.of(context, listen: true).isSurface;
    final topInset = effectiveLineType == LdTimelineLineType.fadeStart ? theme.paddingSize(size: LdSize.s) : 0.0;

    final titleStyle = ldBuildTextStyle(
      theme,
      LdTextType.label,
      LdSize.m,
      color: theme.text,
      lineHeight: 1.35,
    );
    final timeStyle = ldBuildTextStyle(
      theme,
      LdTextType.label,
      LdSize.s,
      color: theme.textMuted,
      fontWeight: FontWeight.w400,
      lineHeight: 1.4,
    );
    final subtitleStyle = ldBuildTextStyle(
      theme,
      LdTextType.paragraph,
      LdSize.s,
      color: theme.textMuted,
      lineHeight: 1.5,
    );
    final connectorStyle = ldBuildTextStyle(
      theme,
      LdTextType.paragraph,
      LdSize.xs,
      color: theme.textMuted,
      lineHeight: 1.4,
    );

    final titleLineHeight = (titleStyle.fontSize ?? 0) * (titleStyle.height ?? 1);
    final timeLineHeight = (timeStyle.fontSize ?? 0) * (timeStyle.height ?? 1);
    final firstLineHeight = title != null ? titleLineHeight : timeLineHeight;
    final contentTop = topInset + math.max(0.0, (nodeSize - firstLineHeight) / 2);
    final timeTop = math.max(0.0, (titleLineHeight - timeLineHeight) / 2);

    final timeWidget = DefaultTextStyle(
      style: timeStyle,
      child: time,
    );

    final contentChildren = <Widget>[
      if (title != null)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: DefaultTextStyle(
                style: titleStyle,
                textHeightBehavior: const TextHeightBehavior(
                  applyHeightToFirstAscent: false,
                  applyHeightToLastDescent: false,
                ),
                child: title!,
              ),
            ),
            Padding(
              padding: EdgeInsets.only(
                left: theme.paddingSize(size: LdSize.s),
                top: timeTop,
              ),
              child: timeWidget,
            ),
          ],
        )
      else
        timeWidget,
      if (subtitle != null)
        Padding(
          padding: EdgeInsets.only(top: theme.paddingSize(size: LdSize.xs)),
          child: DefaultTextStyle(
            style: subtitleStyle,
            child: subtitle!,
          ),
        ),
      if (subContent != null)
        Padding(
          padding: EdgeInsets.only(top: theme.paddingSize(size: LdSize.s)),
          child: subContent!,
        ),
      if (includeConnectorLabel && connectorLabel != null)
        Padding(
          padding: EdgeInsets.only(top: theme.paddingSize(size: LdSize.s)),
          child: DefaultTextStyle(
            style: connectorStyle,
            child: connectorLabel!,
          ),
        ),
    ];

    return TableRow(
      children: [
        TableCell(
          verticalAlignment: TableCellVerticalAlignment.fill,
          child: SizedBox(
            width: _LdTimelineMetrics.nodeSize(theme) + _LdTimelineMetrics.gap(theme),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _LdTimelineRailPainter(
                      color: theme.border,
                      thickness: theme.borderWidth,
                      centerX: nodeSize / 2,
                      nodeCenterY: topInset + nodeSize / 2,
                      exclusionRadius: icon == null ? _LdTimelineMetrics.dotSize(theme) / 2 : nodeSize / 2,
                      lineType: effectiveLineType,
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  top: topInset,
                  width: nodeSize,
                  height: nodeSize,
                  child: Center(
                    child: _buildNode(theme, accent, effectiveColor, onSurface),
                  ),
                ),
              ],
            ),
          ),
        ),
        TableCell(
          verticalAlignment: TableCellVerticalAlignment.top,
          child: Padding(
            padding: EdgeInsets.only(
              top: contentTop,
              bottom: connectorLabel != null && !includeConnectorLabel ? 0 : theme.paddingSize(size: LdSize.s),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: contentChildren,
            ),
          ),
        ),
      ],
    );
  }
}

class _LdTimelineMetrics {
  static double nodeSize(LdTheme theme) => math.max(20.0, theme.paragraphSize(LdSize.m) * 1.5);

  static double tileSize(LdTheme theme) => nodeSize(theme) - 4;

  static double dotSize(LdTheme theme) => nodeSize(theme) * 0.34;

  static double gap(LdTheme theme) => theme.paddingSize(size: LdSize.s);
}

class _LdTimelineRailPainter extends CustomPainter {
  const _LdTimelineRailPainter({
    required this.color,
    required this.thickness,
    required this.centerX,
    required this.nodeCenterY,
    required this.exclusionRadius,
    required this.lineType,
  });

  final Color color;
  final double thickness;
  final double centerX;
  final double nodeCenterY;
  final double exclusionRadius;
  final LdTimelineLineType lineType;

  bool get _hasTopLine => switch (lineType) {
        LdTimelineLineType.fadeStart || LdTimelineLineType.solid || LdTimelineLineType.fadeEnd => true,
        _ => false,
      };

  bool get _hasBottomLine => switch (lineType) {
        LdTimelineLineType.fadeStart ||
        LdTimelineLineType.solid ||
        LdTimelineLineType.fadeEnd ||
        LdTimelineLineType.start =>
          true,
        _ => false,
      };

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final left = centerX - thickness / 2;

    final topEnd = (nodeCenterY - exclusionRadius).clamp(0.0, size.height);
    if (_hasTopLine && topEnd > 0) {
      final segment = Rect.fromLTWH(left, 0, thickness, topEnd);
      if (lineType == LdTimelineLineType.fadeStart) {
        paint.shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withAlpha(0), color],
          stops: const [0.0, 0.35],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
      }
      canvas.drawRect(segment, paint);
      paint.shader = null;
    }

    final bottomStart = (nodeCenterY + exclusionRadius).clamp(0.0, size.height);
    if (_hasBottomLine && bottomStart < size.height) {
      final segment = Rect.fromLTWH(left, bottomStart, thickness, size.height - bottomStart);
      if (lineType == LdTimelineLineType.fadeEnd) {
        paint.shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color, color.withAlpha(0)],
          stops: const [0.2, 1.0],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
      }
      canvas.drawRect(segment, paint);
      paint.shader = null;
    }
  }

  @override
  bool shouldRepaint(covariant _LdTimelineRailPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.thickness != thickness ||
        oldDelegate.centerX != centerX ||
        oldDelegate.nodeCenterY != nodeCenterY ||
        oldDelegate.exclusionRadius != exclusionRadius ||
        oldDelegate.lineType != lineType;
  }
}
