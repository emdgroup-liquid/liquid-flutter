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
/// Items are connected by a slim hairline rail; a single item using the
/// default [LdTimelineLineType.solid] line type shows no rail. Items without an
/// icon show a small dot; items with an [LdTimelineItem.icon] show a tinted
/// icon tile instead. The item title and time share the first line, with the
/// time trailing on the right. Optional connector labels sit in a break of
/// the rail, aligned with the left edge of the nodes instead of the content
/// column, so they read as separators between entries rather than supporting
/// copy.
class LdTimeline extends StatelessWidget {
  const LdTimeline({
    super.key,
    required this.items,
  });

  final List<LdTimelineItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final railWidth = _LdTimelineMetrics.railWidth(theme);

    return Table(
      columnWidths: <int, TableColumnWidth>{
        0: FixedColumnWidth(railWidth),
        1: const FlexColumnWidth(),
      },
      children: [
        for (var index = 0; index < items.length; index++) ...[
          items[index]._buildRow(context, theme, _effectiveLineType(index)),
          if (items[index].connectorLabel != null)
            items[index]._buildConnectorRow(theme, railWidth, Directionality.of(context)),
        ],
      ],
    );
  }

  /// Caps the default [LdTimelineLineType.solid] line at the first and last
  /// item so a plain `LdTimeline(items: [...])` never shows dangling line ends.
  /// A single item is rendered with [LdTimelineLineType.none].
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

  /// Base color used to derive the node color, tinted icon tile and optional
  /// dot.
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

  /// Optional label shown after this item. Inside [LdTimeline] it renders in
  /// a break of the rail aligned with the start of the node column, so it is
  /// typically used on items that are followed by another entry.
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
    // tones like warning stay legible on the small icon tile. Surface tints
    // use a slightly stronger background and foreground contrast step.
    final center = effectiveColor.center(theme.isDark);
    final backgroundColor = (onSurface ? effectiveColor.moveRelative(center, theme.isDark ? -2 : 2) : center).withAlpha(
      theme.isDark ? _LdTimelineMetrics.tileTintAlphaDark : _LdTimelineMetrics.tileTintAlphaLight,
    );
    final foregroundShadeStep = onSurface ? (theme.isDark ? -4 : 4) : (theme.isDark ? -3 : 4);
    final foreground = effectiveColor.moveRelative(center, foregroundShadeStep);

    final tileSize = _LdTimelineMetrics.tileSize(theme);
    return Container(
      width: tileSize,
      height: tileSize,
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border.all(
          color: backgroundColor,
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

  /// Builds this item as a standalone [TableRow] for use inside a custom
  /// [Table]. Unlike [LdTimeline], connector labels render inline in the
  /// content column and [lineType] is not capped at the timeline ends.
  TableRow build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return _buildRow(context, theme, lineType, includeConnectorLabel: true);
  }

  TableRow _buildConnectorRow(LdTheme theme, double railWidth, TextDirection textDirection) {
    final connectorStyle = _connectorTextStyle(theme);
    final horizontalOffset = textDirection == TextDirection.rtl ? railWidth : -railWidth;

    return TableRow(
      children: [
        const SizedBox.shrink(),
        Padding(
          padding: EdgeInsets.symmetric(vertical: theme.paddingSize(size: LdSize.s)),
          child: Transform.translate(
            offset: Offset(horizontalOffset, 0),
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
    LdTheme theme,
    LdTimelineLineType effectiveLineType, {
    bool includeConnectorLabel = false,
  }) {
    final nodeSize = _LdTimelineMetrics.nodeSize(theme);
    final railWidth = _LdTimelineMetrics.railWidth(theme);
    final textDirection = Directionality.of(context);
    final isRtl = textDirection == TextDirection.rtl;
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
    final connectorStyle = _connectorTextStyle(theme);

    final textScaler = MediaQuery.textScalerOf(context);
    final titleLineHeight = _lineHeight(textScaler, titleStyle);
    final timeLineHeight = _lineHeight(textScaler, timeStyle);
    final firstLineHeight = title != null ? titleLineHeight : timeLineHeight;
    final contentTop = topInset + math.max(0.0, (nodeSize - firstLineHeight) / 2);
    final timeTop = math.max(0.0, (titleLineHeight - timeLineHeight) / 2);
    final separateConnectorRow = _hasSeparateConnectorRow(includeConnectorLabel);
    final hasInlineContent =
        subtitle != null || subContent != null || (includeConnectorLabel && connectorLabel != null);
    final minNodeBottomPadding =
        hasInlineContent ? 0.0 : math.max(0.0, topInset + nodeSize - contentTop - firstLineHeight);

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
                child: title!,
              ),
            ),
            Padding(
              padding: EdgeInsets.only(
                left: isRtl ? 0 : theme.paddingSize(size: LdSize.s),
                right: isRtl ? theme.paddingSize(size: LdSize.s) : 0,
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
            width: railWidth,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _LdTimelineRailPainter(
                      color: theme.border,
                      thickness: theme.borderWidth,
                      centerX: isRtl ? railWidth - nodeSize / 2 : nodeSize / 2,
                      nodeCenterY: topInset + nodeSize / 2,
                      exclusionRadius: icon == null ? _LdTimelineMetrics.dotSize(theme) / 2 : nodeSize / 2,
                      lineType: effectiveLineType,
                    ),
                  ),
                ),
                Positioned.directional(
                  textDirection: textDirection,
                  start: 0,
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
              bottom: separateConnectorRow
                  ? minNodeBottomPadding
                  : math.max(theme.paddingSize(size: LdSize.s), minNodeBottomPadding),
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

  bool _hasSeparateConnectorRow(bool includeConnectorLabel) => connectorLabel != null && !includeConnectorLabel;

  static double _lineHeight(TextScaler textScaler, TextStyle style) =>
      textScaler.scale(style.fontSize ?? 0) * (style.height ?? 1);

  static TextStyle _connectorTextStyle(LdTheme theme) => ldBuildTextStyle(
        theme,
        LdTextType.paragraph,
        LdSize.xs,
        color: theme.textMuted,
        lineHeight: 1.4,
      );
}

class _LdTimelineMetrics {
  /// Minimum node box size so the icon tile and rail gaps stay legible.
  static const double minNodeSize = 20.0;

  /// Node height relative to the medium paragraph font size.
  static const double nodeHeightMultiplier = 1.5;

  /// Inset between the node box and the icon tile.
  static const double tileInset = 4.0;

  /// Dot diameter relative to the node box size.
  static const double dotSizeFactor = 0.34;

  /// Alpha values matching LdTag's tinted background in dark and light mode.
  static const int tileTintAlphaDark = 50;
  static const int tileTintAlphaLight = 100;

  static double nodeSize(LdTheme theme) => math.max(minNodeSize, theme.paragraphSize(LdSize.m) * nodeHeightMultiplier);

  static double tileSize(LdTheme theme) => nodeSize(theme) - tileInset;

  static double dotSize(LdTheme theme) => nodeSize(theme) * dotSizeFactor;

  static double gap(LdTheme theme) => theme.paddingSize(size: LdSize.s);

  static double railWidth(LdTheme theme) => nodeSize(theme) + gap(theme);
}

class _LdTimelineRailPainter extends CustomPainter {
  const _LdTimelineRailPainter({
    required this.color,
    required this.thickness,
    required this.centerX,
    required this.nodeCenterY,
    required this.exclusionRadius,
    required this.lineType,
  })  : assert(thickness > 0),
        assert(centerX >= 0),
        assert(nodeCenterY >= 0),
        assert(exclusionRadius >= 0);

  static const double _fadeInStop = 0.2;
  static const double _fadeOutStop = 0.2;

  final Color color;
  final double thickness;
  final double centerX;
  final double nodeCenterY;
  final double exclusionRadius;
  final LdTimelineLineType lineType;

  bool get _hasTopLine => switch (lineType) {
        LdTimelineLineType.fadeStart || LdTimelineLineType.solid || LdTimelineLineType.fadeEnd => true,
        LdTimelineLineType.start || LdTimelineLineType.end || LdTimelineLineType.none => false,
      };

  bool get _hasBottomLine => switch (lineType) {
        LdTimelineLineType.fadeStart ||
        LdTimelineLineType.solid ||
        LdTimelineLineType.fadeEnd ||
        LdTimelineLineType.start =>
          true,
        LdTimelineLineType.end || LdTimelineLineType.none => false,
      };

  @override
  void paint(Canvas canvas, Size size) {
    final left = centerX - thickness / 2;

    final topEnd = (nodeCenterY - exclusionRadius).clamp(0.0, size.height);
    if (_hasTopLine && topEnd > 0) {
      _paintSegment(
        canvas,
        Rect.fromLTWH(left, 0, thickness, topEnd),
        fadeIn: lineType == LdTimelineLineType.fadeStart,
      );
    }

    final bottomStart = (nodeCenterY + exclusionRadius).clamp(0.0, size.height);
    if (_hasBottomLine && bottomStart < size.height) {
      _paintSegment(
        canvas,
        Rect.fromLTWH(left, bottomStart, thickness, size.height - bottomStart),
        fadeOut: lineType == LdTimelineLineType.fadeEnd,
      );
    }
  }

  void _paintSegment(
    Canvas canvas,
    Rect segment, {
    bool fadeIn = false,
    bool fadeOut = false,
  }) {
    final paint = Paint()..color = color;
    if (fadeIn || fadeOut) {
      paint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: fadeIn ? [color.withAlpha(0), color] : [color, color.withAlpha(0)],
        stops: fadeIn ? const [0.0, _fadeInStop] : const [_fadeOutStop, 1.0],
      ).createShader(segment);
    }
    canvas.drawRect(segment, paint);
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
