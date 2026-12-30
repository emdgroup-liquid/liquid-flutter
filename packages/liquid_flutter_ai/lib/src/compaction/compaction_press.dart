// Hydraulic press: actual conversation pieces drop into the open top of a
// cylinder, pile up chaotically, and get pressed slowly by a full-width
// plunger into a thin puck. Liquid drains through a single pipe into the
// summary card below, which fills up while the summary streams in with an
// auto-scrolling ticker.
import 'dart:math' as math;

import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/src/compaction/compaction_shared.dart';
import 'package:liquid_flutter_ai/src/models/conversation_item.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class CompactionPress extends StatelessWidget {
  const CompactionPress({
    super.key,
    required this.t,
    required this.time,
    required this.items,
    required this.summary,
  });

  final double t;
  final double time;
  final List<LdConversationItem> items;

  /// Latest summary piece emitted by the host stream.
  final LdCompactionSummaryItem? summary;

  static const double _centerX = kCompactionStageW / 2;
  static const double _chamberW = 360;
  static const double _chamberLeft = _centerX - _chamberW / 2;
  // Square cylinder interior: 360 wide x 360 tall.
  static const double _floorY = 360;
  static const double _pieceW = 168;
  static const double _pieceH = 74;
  static const double _pistonW = _chamberW;
  static const double _pistonH = 34;
  static const double _puckH = 12;
  static const double _cardTop = _floorY + 38;
  static const double _cardW = 450;
  static const double _cardH = 92;
  static const double _tickerMaxHeight = 52;

  static double _at(double seconds) => seconds / kCompactionAnimSeconds;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context);
    final pieces = compactionPiecesFromItems(items);
    final n = pieces.length;
    final rnd = math.Random(90210);
    final chaos = [
      for (var i = 0; i < n; i++)
        _PieceChaos(
          xJitter: rnd.nextDouble() * 2 - 1,
          yJitter: rnd.nextDouble(),
          angle: (rnd.nextDouble() * 2 - 1) * 0.20,
          spin: (rnd.nextDouble() * 2 - 1) * 1.35,
          dropDelay: rnd.nextDouble() * 0.16,
          dropDuration: 0.56 + rnd.nextDouble() * 0.18,
          xDrift: (rnd.nextDouble() * 2 - 1) * 42,
        ),
    ];

    // Resting pile: each piece sits a little higher than the one before it,
    // with random horizontal scatter, tilt, and overlap.
    final spacing = n <= 1
        ? 0.0
        : math.max(6.0, (_floorY - _pieceH - 15.0) / (n - 1));

    // Plunger: starts hidden above the stage, descends, presses the pile into
    // a thin puck, then retracts a little. The descent eases in and then slows
    // strongly towards the end.
    final plungeRaw = compactionSeg(
      t,
      _at(2.8),
      _at(7.15),
      Curves.easeInOutSine,
    );
    final plunge = 1.0 - math.pow(1.0 - plungeRaw, 1.55).toDouble();
    final pistonBottom = compactionLerp(
      -2.0,
      _floorY - _puckH,
      plunge,
    ).clamp(-2.0, _floorY - _puckH);
    final retract = compactionSeg(
      t,
      _at(7.45),
      _at(8.85),
      Curves.easeInOutCubic,
    );
    final pistonTop = pistonBottom - _pistonH - retract * 88.0;

    // Liquid drains through the single pipe into the card below.
    final pouring =
        compactionSeg(t, _at(4.8), _at(5.2), Curves.easeOut) *
        (1 - compactionSeg(t, _at(8.8), _at(9.3), Curves.easeIn));
    // Keep the tank from filling to the very top so the waving surface stays
    // visible above the text.
    final fill =
        compactionSeg(t, _at(5.3), _at(9.1), Curves.easeInOutCubic) * 0.80;
    final sparkle = compactionSeg(t, _at(9.8), _at(10.6), Curves.easeOutCubic);

    final frameColor = Color.lerp(theme.surface, theme.text, 0.30)!;
    final pipeColor = Color.lerp(theme.surface, theme.text, 0.22)!;
    final liquidColor = Color.lerp(
      theme.primaryColor,
      theme.secondaryColor,
      0.2,
    )!;

    return CompactionStageCanvas(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Press cylinder backdrop (open at the top).
          Positioned(
            left: _chamberLeft,
            top: -14,
            width: _chamberW,
            height: _floorY + 14,
            child: Container(
              decoration: BoxDecoration(
                color: theme.background.withValues(
                  alpha: theme.isDark ? 0.45 : 0.6,
                ),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(10),
                ),
              ),
            ),
          ),

          // Single drain pipe from the chamber floor to the summary card.
          Positioned.fill(
            child: CustomPaint(
              painter: _PressPipePainter(
                pouring: pouring,
                time: time,
                pipeColor: pipeColor,
                surfaceColor: theme.surface,
                liquidColor: liquidColor,
              ),
            ),
          ),

          // Pieces: drop in from above the cylinder mouth, settle into a
          // chaotic pile, then get squished into the puck as the plunger falls.
          // Clipped to the cylinder interior so tilted/squished pieces never
          // spill past the chamber walls or floor.
          Positioned(
            left: _chamberLeft,
            top: 0,
            width: _chamberW,
            height: _floorY,
            child: ClipRect(
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  for (var i = 0; i < n; i++)
                    _buildPiece(
                      theme,
                      i,
                      pieces[i],
                      chaos[i],
                      n,
                      spacing: spacing,
                      pistonBottom: pistonBottom,
                    ),
                ],
              ),
            ),
          ),

          // Piston rod: runs from the stage top down into the head, fading in
          // over its first stretch so it does not end in a hard cut at the top.
          if (pistonTop + 8 > 0)
            Positioned(
              left: _centerX - 20,
              top: 0,
              width: 40,
              height: pistonTop + 8,
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (bounds) {
                  final h = bounds.height;
                  if (h <= 0) {
                    return const LinearGradient(
                      colors: [Colors.white, Colors.white],
                    ).createShader(bounds);
                  }
                  final stop = (86.0 / h).clamp(0.0, 0.85);
                  return LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: const [Colors.transparent, Colors.white],
                    stops: [0, stop],
                  ).createShader(bounds);
                },
                child: ColoredBox(
                  color: Color.lerp(theme.surface, theme.text, 0.14)!,
                ),
              ),
            ),

          // Flat piston head: as wide as the cylinder interior, square corners.
          Positioned(
            left: _centerX - _pistonW / 2,
            top: pistonTop,
            width: _pistonW,
            height: _pistonH,
            child: Container(
              decoration: BoxDecoration(
                color: Color.lerp(theme.surface, theme.text, 0.10),
                border: Border.all(
                  color: theme.text.withValues(alpha: 0.22),
                  width: theme.borderWidth,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    _pistonBolt(theme),
                    Expanded(
                      child: Center(
                        child: LdText.ls(
                          'Compacting…',
                          color: theme.textMuted,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    _pistonBolt(theme),
                  ],
                ),
              ),
            ),
          ),

          // Cylinder frame: one U-shaped piece with rounded inner corners that
          // match the backdrop's bottom radius exactly.
          Positioned(
            left: _chamberLeft - 7,
            top: -20,
            width: _chamberW + 14,
            height: _floorY + 28,
            child: CustomPaint(
              painter: _ChamberFramePainter(color: frameColor),
            ),
          ),

          // Sparkles around the finished card, kept fully inside the stage and
          // behind the card so they never wash over the summary text.
          Positioned(
            left: _centerX - _cardW / 2 - 12,
            top: _cardTop - 28,
            width: _cardW + 24,
            height: kCompactionStageH - (_cardTop - 28) - 16,
            child: IgnorePointer(
              child: CustomPaint(
                painter: CompactionSparkleFieldPainter(
                  intensity: sparkle,
                  time: time,
                  color: compactionSparkleColor(theme),
                  seed: 13,
                  count: 22,
                ),
              ),
            ),
          ),

          // Summary card filling up with squeezed liquid + streaming summary.
          _buildSummaryCard(
            context,
            theme,
            pieces: pieces,
            fill: fill,
            pouring: pouring,
            sparkle: sparkle,
          ),
        ],
      ),
    );
  }

  Widget _pistonBolt(LdTheme theme) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: Color.lerp(theme.surface, theme.text, 0.22),
        shape: BoxShape.circle,
      ),
    );
  }

  Widget _buildPiece(
    LdTheme theme,
    int i,
    CompactionPieceSpec spec,
    _PieceChaos c,
    int count, {
    required double spacing,
    required double pistonBottom,
  }) {
    final seconds = t * kCompactionAnimSeconds;
    final dropStart = 0.08 + i * 0.21 + c.dropDelay;
    final dropEnd = dropStart + c.dropDuration;
    final fall = compactionSeg(
      t,
      _at(dropStart),
      _at(dropEnd),
      Curves.easeInQuad,
    );
    final rotFall = compactionSeg(
      t,
      _at(dropStart),
      _at(dropEnd),
      Curves.easeOutCubic,
    );

    final minX = _chamberLeft + 12.0;
    final maxX = _chamberLeft + _chamberW - 12.0 - _pieceW;
    final restX = minX + (maxX - minX) * (0.5 + 0.5 * c.xJitter);
    final restY = _floorY - _pieceH - i * spacing - c.yJitter * 5.0;
    final restAngle = c.angle;

    // Crushed puck slot (thin stripes stacked at the chamber floor).
    final slotH = _puckH / math.max(1, count);
    final puckTop = _floorY - _puckH + i * slotH;
    final restCenter = Offset(restX + _pieceW / 2, restY + _pieceH / 2);
    final puckCenter = Offset(_centerX, puckTop + slotH / 2);

    // Squish top-first: each piece only starts compressing once the plunger
    // actually reaches its resting top edge, so the topmost pieces flatten
    // first and the lower ones wait their turn. All pieces finish together as
    // the plunger reaches the floor puck position.
    final pieceCrushSpan = math.max(1.0, (_floorY - _puckH) - restY);
    final crush = pistonBottom <= restY
        ? 0.0
        : ((pistonBottom - restY) / pieceCrushSpan).clamp(0.0, 1.0);

    Offset center;
    double scaleX = 1;
    double scaleY = 1;
    double angle;
    if (fall < 1.0) {
      final startX = (restX + c.xDrift).clamp(
        _chamberLeft + 8.0,
        _chamberLeft + _chamberW - 8.0 - _pieceW,
      );
      const startTop = -_pieceH - 34.0;
      final startCenter = Offset(startX + _pieceW / 2, startTop + _pieceH / 2);
      center = Offset(
        compactionLerp(startCenter.dx, restCenter.dx, rotFall),
        compactionLerp(startCenter.dy, restCenter.dy, fall),
      );
      angle = compactionLerp(c.spin, restAngle, rotFall);
    } else if (crush <= 0.0) {
      final sinceLand = seconds - dropEnd;
      final wobble = sinceLand <= 0
          ? 0.0
          : math.sin(sinceLand * 19) * math.exp(-sinceLand * 7.5) * 0.11;
      center = restCenter;
      angle = restAngle + wobble;
    } else {
      center = Offset(
        compactionLerp(restCenter.dx, puckCenter.dx, crush),
        compactionLerp(restCenter.dy, puckCenter.dy, crush),
      );
      scaleX = compactionLerp(1, _chamberW / _pieceW, crush);
      scaleY = compactionLerp(1, slotH / _pieceH, crush);
      angle = compactionLerp(restAngle, 0.0, crush);
    }

    // Positioned inside the cylinder-clipped stack, so subtract its left edge.
    return Positioned(
      key: ValueKey('compaction-piece-$i'),
      left: center.dx - _pieceW / 2 - _chamberLeft,
      top: center.dy - _pieceH / 2,
      child: Transform.rotate(
        angle: angle,
        child: Transform.scale(
          scaleX: scaleX,
          scaleY: scaleY,
          child: CompactionPieceChip(
            spec: spec,
            color: compactionPieceColor(theme, spec.colorSlot),
            width: _pieceW,
            height: _pieceH,
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard(
    BuildContext context,
    LdTheme theme, {
    required List<CompactionPieceSpec> pieces,
    required double fill,
    required double pouring,
    required double sparkle,
  }) {
    final glow = compactionSeg(t, _at(9.8), _at(10.5), Curves.easeOutCubic);
    final visible = summary?.content ?? '';
    final summaryComplete = summary?.complete ?? false;
    final streaming = !summaryComplete;
    final cursorOn =
        streaming && visible.isNotEmpty && ((time * 2.2) % 1.0) < 0.55;
    final pieceCount = summary?.pieceCount ?? pieces.length;

    // When compaction finishes, the liquid shifts to the warning hue (the text
    // itself stays on the normal text color for contrast).
    final liquidShift = compactionSeg(
      t,
      _at(9.8),
      _at(10.4),
      Curves.easeInOutCubic,
    );
    final liquidA = Color.lerp(
      compactionLiquidTop(theme),
      compactionLiquidTop(theme, accent: theme.warningColor),
      liquidShift,
    )!;
    final liquidB = Color.lerp(
      compactionLiquidBottom(theme),
      compactionLiquidBottom(theme, accent: theme.warningColor),
      liquidShift,
    )!;
    final liquidColor = Color.lerp(
      liquidB,
      theme.warningColor,
      0.25 * liquidShift,
    )!;

    final textStyle = ldBuildTextStyle(
      theme,
      LdTextType.label,
      LdSize.s,
      color: theme.text,
      lineHeight: 1.28,
    );
    final effectiveStyle = DefaultTextStyle.of(context).style.merge(textStyle);
    final overflows =
        visible.isNotEmpty &&
        _tickerOverflows(
          visible,
          effectiveStyle,
          MediaQuery.textScalerOf(context),
          _cardW - 16 - 14,
          _tickerMaxHeight,
        );

    return Positioned(
      left: _centerX - _cardW / 2,
      top: _cardTop,
      width: _cardW,
      height: _cardH,
      child: Container(
        decoration: BoxDecoration(
          color: theme.surface,
          borderRadius: theme.radius(LdSize.m),
          border: Border.all(
            color: Color.lerp(theme.border, theme.primaryColor, sparkle * 0.7)!,
            width: theme.borderWidth,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.10),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
            BoxShadow(
              color: theme.primaryColor.withValues(alpha: 0.42 * glow),
              blurRadius: 12,
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: CompactionLiquidFillPainter(
                fill: fill,
                time: time,
                colorA: liquidA,
                colorB: liquidB,
                glow: sparkle,
                waveAmplitude: 4.5,
                bubbleSeed: 7,
              ),
            ),
            // Incoming stream from the pipe mouth down to the liquid surface,
            // so the liquid visibly flows to the bottom of the tank.
            if (pouring > 0.01)
              CustomPaint(
                painter: _TankStreamPainter(
                  pouring: pouring,
                  fill: fill,
                  time: time,
                  color: liquidColor,
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 14, 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        LucideIcons.sparkles,
                        size: 13,
                        color: Color.lerp(theme.primaryColor, theme.text, 0.45),
                      ),
                      const SizedBox(width: 5),
                      LdText.l('SUMMARY', size: LdSize.xs, color: theme.text),
                      const Spacer(),
                      LdTag(
                        size: LdSize.xs,
                        child: Text(
                          compactionBadgeLabel(
                                pieces: pieceCount,
                                tokenLabel: summary?.tokenLabel,
                              ) ??
                              '',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Expanded(
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxHeight: _tickerMaxHeight,
                        ),
                        child: ShaderMask(
                          // Fade text alpha only, so the fade reveals whatever
                          // is behind it (card surface or liquid fill).
                          blendMode: BlendMode.dstIn,
                          shaderCallback: (bounds) {
                            // Only fade the oldest edge once the ticker scrolls.
                            if (!overflows) {
                              return const LinearGradient(
                                colors: [Colors.white, Colors.white],
                              ).createShader(bounds);
                            }
                            final stop = (18.0 / bounds.height).clamp(
                              0.0,
                              0.65,
                            );
                            return LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: const [Colors.transparent, Colors.white],
                              stops: [0, stop],
                            ).createShader(bounds);
                          },
                          child: SingleChildScrollView(
                            reverse: true,
                            padding: EdgeInsets.zero,
                            physics: const NeverScrollableScrollPhysics(),
                            child: SizedBox(
                              width: double.infinity,
                              child: visible.isEmpty
                                  ? LdText.l(
                                      summaryComplete
                                          ? 'Conversation compacted'
                                          : 'Compacting…',
                                      size: LdSize.s,
                                      color: theme.text.withValues(alpha: 0.82),
                                    )
                                  : Text.rich(
                                      TextSpan(
                                        style: textStyle,
                                        children: [
                                          TextSpan(text: visible),
                                          if (cursorOn)
                                            WidgetSpan(
                                              alignment:
                                                  PlaceholderAlignment.middle,
                                              child: Container(
                                                width: 2,
                                                height: 12,
                                                margin: const EdgeInsets.only(
                                                  left: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: theme.primaryColor,
                                                  borderRadius:
                                                      BorderRadius.circular(1),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static bool _tickerOverflows(
    String text,
    TextStyle style,
    TextScaler scaler,
    double maxWidth,
    double maxHeight,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout(maxWidth: maxWidth);
    try {
      return painter.height > maxHeight + 0.5;
    } finally {
      painter.dispose();
    }
  }
}

class _PieceChaos {
  final double xJitter;
  final double yJitter;
  final double angle;
  final double spin;
  final double dropDelay;
  final double dropDuration;
  final double xDrift;

  const _PieceChaos({
    required this.xJitter,
    required this.yJitter,
    required this.angle,
    required this.spin,
    required this.dropDelay,
    required this.dropDuration,
    required this.xDrift,
  });
}

/// U-shaped cylinder frame whose rounded inner bottom corners match the
/// backdrop's radius.
class _ChamberFramePainter extends CustomPainter {
  const _ChamberFramePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = RRect.fromRectAndCorners(
      Rect.fromLTWH(0, 0, size.width, size.height),
      bottomLeft: const Radius.circular(18),
      bottomRight: const Radius.circular(18),
    );
    final inner = RRect.fromRectAndCorners(
      Rect.fromLTRB(7, 0, size.width - 7, size.height - 8),
      bottomLeft: const Radius.circular(10),
      bottomRight: const Radius.circular(10),
    );
    final frame = Path.combine(
      PathOperation.difference,
      Path()..addRRect(outer),
      Path()..addRRect(inner),
    );
    canvas.drawPath(frame, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _ChamberFramePainter old) => old.color != color;
}

/// Stream falling from the pipe mouth inside the card down to the liquid
/// surface, with droplets travelling down it.
class _TankStreamPainter extends CustomPainter {
  const _TankStreamPainter({
    required this.pouring,
    required this.fill,
    required this.time,
    required this.color,
  });

  final double pouring;
  final double fill;
  final double time;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final surfaceY = h - h * fill.clamp(0.0, 1.0);
    final cx = w / 2;

    // Ribbon of liquid from the pipe mouth to the surface (or tank floor).
    const ribbonW = 7.0;
    final top = 0.0;
    final bottom = surfaceY + 2.0;
    if (bottom > top) {
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTRB(cx - ribbonW / 2, top, cx + ribbonW / 2, bottom),
        bottomLeft: const Radius.circular(4),
        bottomRight: const Radius.circular(4),
      );
      final shader =
          LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.withValues(alpha: 0.80 * pouring),
              color.withValues(alpha: 0.55 * pouring),
            ],
          ).createShader(
            Rect.fromLTRB(cx - ribbonW / 2, top, cx + ribbonW / 2, bottom),
          );
      canvas.drawRRect(rect, Paint()..shader = shader);
      // Soft highlight down the middle of the ribbon.
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(cx - 1.0, top, 2.0, bottom - top),
          const Radius.circular(1),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.35 * pouring),
      );
    }

    // Droplets falling along the ribbon.
    const span = 1.0;
    for (var d = 0; d < 4; d++) {
      final phase = (time * 1.15 + d / 4) % span;
      final y = top + phase * (bottom - top);
      final fade = math.sin(math.pi * phase).clamp(0.0, 1.0) * pouring;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, y), width: 5.0, height: 8.0),
        Paint()..color = color.withValues(alpha: 0.95 * fade),
      );
      canvas.drawCircle(
        Offset(cx - 0.8, y - 1.2),
        1.2,
        Paint()..color = Colors.white.withValues(alpha: 0.75 * fade),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TankStreamPainter old) {
    return old.pouring != pouring ||
        old.fill != fill ||
        old.time != time ||
        old.color != color;
  }
}

class _PressPipePainter extends CustomPainter {
  const _PressPipePainter({
    required this.pouring,
    required this.time,
    required this.pipeColor,
    required this.surfaceColor,
    required this.liquidColor,
  });

  final double pouring;
  final double time;
  final Color pipeColor;
  final Color surfaceColor;
  final Color liquidColor;

  @override
  void paint(Canvas canvas, Size size) {
    const x = CompactionPress._centerX;
    const top = CompactionPress._floorY;
    const bottom = CompactionPress._cardTop;

    // Outer pipe body.
    final body = RRect.fromRectAndRadius(
      Rect.fromLTRB(x - 12, top - 2, x + 12, bottom + 4),
      const Radius.circular(8),
    );
    canvas.drawRRect(body, Paint()..color = pipeColor);

    // Flanges where the pipe leaves the cylinder and enters the card.
    final flangeColor = Color.lerp(pipeColor, Colors.black, 0.12)!;
    for (final y in const [top - 1.0, bottom - 7.0]) {
      final flange = RRect.fromRectAndRadius(
        Rect.fromLTWH(x - 18, y, 36, 8),
        const Radius.circular(3),
      );
      canvas.drawRRect(flange, Paint()..color = flangeColor);
    }

    // Inner channel.
    final channel = RRect.fromRectAndRadius(
      Rect.fromLTRB(x - 6, top + 3, x + 6, bottom - 2),
      const Radius.circular(6),
    );
    canvas.drawRRect(channel, Paint()..color = surfaceColor);

    if (pouring <= 0.01) return;

    final stream = RRect.fromRectAndRadius(
      Rect.fromLTRB(x - 4, top + 4, x + 4, bottom - 3),
      const Radius.circular(4),
    );
    canvas.drawRRect(
      stream,
      Paint()..color = liquidColor.withValues(alpha: 0.78 * pouring),
    );

    // Animated droplets sliding down the channel.
    const span = bottom - top - 14;
    for (var d = 0; d < 3; d++) {
      final phase = (time * 1.45 + d / 3) % 1.0;
      final y = top + 7 + phase * span;
      final fade = math.sin(math.pi * phase).clamp(0.0, 1.0) * pouring;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: 6.5, height: 9.5),
        Paint()..color = liquidColor.withValues(alpha: 0.95 * fade),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x - 0.8, y - 1.0),
          width: 2.0,
          height: 2.8,
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.7 * fade),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PressPipePainter old) {
    return old.pouring != pouring ||
        old.time != time ||
        old.pipeColor != pipeColor ||
        old.surfaceColor != surfaceColor ||
        old.liquidColor != liquidColor;
  }
}
