// Shared primitives for the conversation compaction animation.
import 'dart:math' as math;

import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/src/models/conversation_item.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Length of the main compaction choreography. After this the overlay holds
/// briefly, then waits for the stream to report completion.
const double kCompactionAnimSeconds = 11.0;

/// Hold after the choreography before the modal pops itself.
const double kCompactionChoreographyHoldSeconds = 0.18;

/// Grace period after the summary stream reports completion before closing.
const double kCompactionCompleteHoldSeconds = 0.35;

/// Fixed design canvas; scaled to fit by FittedBox. The width hugs the summary
/// card (450) with a small margin so no dead space is wasted on narrow modals.
const double kCompactionStageW = 490;
const double kCompactionStageH = 530;

/// Modal content aspect ratio: stage plus its horizontal/vertical padding, so
/// the dialog shrinks cleanly on narrow screens.
const double kCompactionModalAspectRatio =
    (kCompactionStageW + 32) / (kCompactionStageH + 26);

/// Badge label shown on the summary card and inline compaction row.
String compactionBadgeLabel({required int pieces, String? tokenLabel}) {
  final base = '$pieces pieces › 1';
  return tokenLabel == null || tokenLabel.trim().isEmpty
      ? base
      : '$base · $tokenLabel';
}

double compactionSeg(
  double t,
  double start,
  double end, [
  Curve curve = Curves.easeOutCubic,
]) {
  if (end <= start) return t >= end ? 1.0 : 0.0;
  final x = ((t - start) / (end - start)).clamp(0.0, 1.0);
  return curve.transform(x);
}

double compactionLerp(double a, double b, double t) => a + (b - a) * t;

Offset compactionQuadPoint(Offset a, Offset control, Offset b, double u) {
  final v = 1 - u;
  return Offset(
    v * v * a.dx + 2 * v * u * control.dx + u * u * b.dx,
    v * v * a.dy + 2 * v * u * control.dy + u * u * b.dy,
  );
}

// ---------------------------------------------------------------------------
// Conversation pieces
// ---------------------------------------------------------------------------

class CompactionPieceSpec {
  final String label;
  final String snippet;
  final IconData icon;
  final int colorSlot;
  final bool isUser;

  const CompactionPieceSpec({
    required this.label,
    required this.snippet,
    required this.icon,
    required this.colorSlot,
    this.isUser = false,
  });
}

/// Builds one piece per actual conversation item, using its real content.
List<CompactionPieceSpec> compactionPiecesFromItems(
  List<LdConversationItem> items,
) {
  return [for (final item in items) _specForItem(item)];
}

CompactionPieceSpec _specForItem(LdConversationItem item) {
  return switch (item) {
    LdSystemPromptItem(:final content, :final title) => CompactionPieceSpec(
      label: title ?? 'System prompt',
      snippet: content,
      icon: LucideIcons.scrollText,
      colorSlot: 0,
    ),
    LdUserMessageItem(:final text) => CompactionPieceSpec(
      label: 'You',
      snippet: text,
      icon: LucideIcons.user,
      colorSlot: 1,
      isUser: true,
    ),
    LdReasoningItem(:final content, :final duration) => CompactionPieceSpec(
      label: duration == null
          ? 'Thinking'
          : 'Thought for ${duration.inSeconds}s',
      snippet: content,
      icon: LucideIcons.brain,
      colorSlot: 2,
    ),
    LdToolCallItem(
      :final name,
      :final argsPreview,
      :final resultPreview,
      :final status,
    ) =>
      CompactionPieceSpec(
        label: name,
        snippet: argsPreview?.trim().isNotEmpty == true
            ? argsPreview!
            : (resultPreview?.trim().isNotEmpty == true
                  ? resultPreview!
                  : status.name),
        icon: switch (name) {
          'search_docs' => LucideIcons.search,
          'read_file' => LucideIcons.fileText,
          'run_subagent' => LucideIcons.bot,
          _ => LucideIcons.wrench,
        },
        colorSlot: status == LdToolCallStatus.error ? 4 : 3,
      ),
    LdAgentMarkdownItem(:final markdown) => CompactionPieceSpec(
      label: 'Agent',
      snippet: _plainMarkdownSnippet(markdown),
      icon: LucideIcons.sparkles,
      colorSlot: 0,
    ),
    LdApprovalItem(:final title, :final description, :final toolName) =>
      CompactionPieceSpec(
        label: title,
        snippet:
            description ??
            (toolName != null ? 'Tool: $toolName' : 'Approval requested'),
        icon: LucideIcons.shieldAlert,
        colorSlot: 4,
      ),
    LdTurnErrorItem(:final message) => CompactionPieceSpec(
      label: 'Error',
      snippet: message,
      icon: LucideIcons.triangleAlert,
      colorSlot: 4,
    ),
    LdCompactionSummaryItem(:final content, :final title) =>
      CompactionPieceSpec(
        label: title ?? 'Summary',
        snippet: content,
        icon: LucideIcons.archive,
        colorSlot: 0,
      ),
    _ => CompactionPieceSpec(
      label: item.id,
      snippet: item.runtimeType.toString(),
      icon: LucideIcons.wrench,
      colorSlot: 0,
    ),
  };
}

String _plainMarkdownSnippet(String markdown) {
  return markdown
      .replaceAll(RegExp(r'```[\s\S]*?```'), ' ')
      .replaceAll(RegExp(r'[#>*_`~|]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

Color compactionPieceColor(LdTheme theme, int slot) {
  return switch (slot) {
    0 => theme.primaryColor,
    1 => theme.secondaryColor,
    2 => theme.warningColor,
    3 => theme.successColor,
    4 => theme.errorColor,
    _ => theme.primaryColor,
  };
}

Color _liquidTone(LdTheme theme, Color hue, double mix) =>
    Color.lerp(theme.surface, hue, theme.isDark ? mix * 1.54 : mix)!;

/// Liquid tones stay a soft wash over the card surface so the summary text on
/// top keeps strong contrast in both light and dark themes.
Color compactionLiquidTop(LdTheme theme, {Color? accent}) {
  final hue =
      accent ?? Color.lerp(theme.primaryColor, theme.secondaryColor, 0.35)!;
  return _liquidTone(theme, hue, 0.13);
}

Color compactionLiquidBottom(LdTheme theme, {Color? accent}) {
  final hue =
      accent ?? Color.lerp(theme.primaryColor, theme.secondaryColor, 0.12)!;
  return _liquidTone(theme, hue, 0.26);
}

Color compactionSparkleColor(LdTheme theme) =>
    Color.lerp(theme.primaryColor, Colors.white, 0.65)!;

/// A real conversation item rendered as a square-ish truncated card.
///
/// Always laid out at its full [width] × [height]; the press squishes it with a
/// `Transform.scale` so text and corners scale instead of relaying out.
class CompactionPieceChip extends StatelessWidget {
  const CompactionPieceChip({
    super.key,
    required this.spec,
    required this.color,
    required this.width,
    required this.height,
  });

  final CompactionPieceSpec spec;
  final Color color;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Color.lerp(theme.surface, color, spec.isUser ? 0.20 : 0.11),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(width: 3, color: color),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(spec.icon, size: 11.5, color: color),
                      const SizedBox(width: 4),
                      Expanded(
                        child: LdText.l(
                          spec.label,
                          size: LdSize.xs,
                          color: theme.text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Expanded(
                    child: LdText.p(
                      spec.snippet,
                      size: LdSize.xs,
                      color: theme.textMuted,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      lineHeight: 1.22,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared stage canvas
// ---------------------------------------------------------------------------

class CompactionStageCanvas extends StatelessWidget {
  const CompactionStageCanvas({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: SizedBox(
        width: kCompactionStageW,
        height: kCompactionStageH,
        child: child,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Liquid fill painter — liquid rising inside a card, bubbles + shimmer.
// ---------------------------------------------------------------------------

class CompactionLiquidFillPainter extends CustomPainter {
  const CompactionLiquidFillPainter({
    required this.fill,
    required this.time,
    required this.colorA,
    required this.colorB,
    required this.glow,
    this.waveAmplitude = 5,
    this.bubbleSeed = 1,
  });

  final double fill;
  final double time;
  final Color colorA;
  final Color colorB;
  final double glow;
  final double waveAmplitude;
  final int bubbleSeed;

  @override
  void paint(Canvas canvas, Size size) {
    final clampedFill = fill.clamp(0.0, 1.0);
    if (clampedFill <= 0.0005 || size.isEmpty) return;

    final w = size.width;
    final h = size.height;
    final liquidH = h * clampedFill;
    final surfaceY = h - liquidH;

    // Ease in the liquid as it first appears: opacity and wave amplitude ramp
    // up with the fill level instead of popping in at the bottom.
    final appear = Curves.easeOutCubic.transform(
      (clampedFill / 0.12).clamp(0.0, 1.0),
    );
    final waveAmp = waveAmplitude * appear;

    double waveY(double x, double phase, double amp, double offset) {
      return surfaceY +
          offset +
          math.sin((x / w) * math.pi * 2.4 + phase) * amp +
          math.sin((x / w) * math.pi * 5.1 - phase * 0.6) * amp * 0.35;
    }

    Path wavePath(double phase, double amp, double offset) {
      final path = Path()..moveTo(-4, h + 4);
      for (double x = -4; x <= w + 4; x += 6) {
        path.lineTo(x, waveY(x, phase, amp, offset));
      }
      path
        ..lineTo(w + 4, h + 4)
        ..close();
      return path;
    }

    canvas.saveLayer(
      Offset.zero & size,
      Paint()..color = Colors.white.withValues(alpha: appear),
    );

    final mainWave = wavePath(time * 2.2, waveAmp, -waveAmp * 0.5);
    final rect = Rect.fromLTWH(0, 0, w, h);
    final shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [colorA, colorB],
    ).createShader(rect);
    canvas.drawPath(mainWave, Paint()..shader = shader);

    // Secondary wave for depth.
    final backWave = wavePath(time * 1.5 + 1.7, waveAmp * 0.75, waveAmp * 0.25);
    canvas.drawPath(backWave, Paint()..color = colorA.withValues(alpha: 0.35));

    // Bright crest line on the surface.
    final crest = Path();
    for (double x = 0; x <= w; x += 6) {
      final y = waveY(x, time * 2.2, waveAmp, -waveAmp * 0.5);
      if (x == 0) {
        crest.moveTo(x, y);
      } else {
        crest.lineTo(x, y);
      }
    }
    canvas.drawPath(
      crest,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.26 + 0.16 * glow)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );

    canvas.save();
    canvas.clipPath(mainWave);

    // Rising bubbles.
    final rnd = math.Random(bubbleSeed);
    for (var i = 0; i < 14; i++) {
      final bx = rnd.nextDouble() * w;
      final speed = 0.07 + rnd.nextDouble() * 0.10;
      final phase = rnd.nextDouble();
      final raise = (time * speed + phase) % 1.0;
      final radius = 1.5 + rnd.nextDouble() * 3.2;
      final by = h - raise * liquidH * 0.95 - 4;
      if (by > surfaceY + 3) {
        final x = bx + math.sin(time * 1.6 + i) * 4;
        canvas.drawCircle(
          Offset(x, by),
          radius,
          Paint()..color = Colors.white.withValues(alpha: 0.20),
        );
        canvas.drawCircle(
          Offset(x - radius * 0.3, by - radius * 0.3),
          radius * 0.35,
          Paint()..color = Colors.white.withValues(alpha: 0.42),
        );
      }
    }

    // Diagonal shimmer sweep.
    final sweep = (time * 0.42) % 1.0;
    final sx = -w * 0.3 + sweep * w * 1.6;
    final shimmer = Path()
      ..moveTo(sx, 0)
      ..lineTo(sx + w * 0.16, 0)
      ..lineTo(sx - w * 0.04, h)
      ..lineTo(sx - w * 0.20, h)
      ..close();
    canvas.drawPath(
      shimmer,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0.14 + 0.14 * glow),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromLTWH(sx - w * 0.2, 0, w * 0.36, h)),
    );

    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CompactionLiquidFillPainter old) {
    return old.fill != fill ||
        old.time != time ||
        old.glow != glow ||
        old.colorA != colorA ||
        old.colorB != colorB ||
        old.waveAmplitude != waveAmplitude ||
        old.bubbleSeed != bubbleSeed;
  }
}

// ---------------------------------------------------------------------------
// Sparkle field painter — twinkling 4-point stars around a finished card.
// ---------------------------------------------------------------------------

class CompactionSparkleFieldPainter extends CustomPainter {
  const CompactionSparkleFieldPainter({
    required this.intensity,
    required this.time,
    required this.color,
    required this.seed,
    this.count = 16,
  });

  final double intensity;
  final double time;
  final Color color;
  final int seed;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    final strength = intensity.clamp(0.0, 1.0);
    if (strength <= 0.002 || size.isEmpty) return;
    // Each star has its own slow lifecycle (~2.6–4.2s): it fades in at one
    // position, twinkles gently, fades out, then reappears at a fresh random
    // position on the next cycle.
    for (var i = 0; i < count; i++) {
      final r = math.Random(seed * 73856093 + i * 19349663);
      final period = 2.6 + r.nextDouble() * 1.6;
      final offset = r.nextDouble() * period;
      final baseR = 2.6 + r.nextDouble() * 4.8;
      final twinkleRate = 0.35 + r.nextDouble() * 0.35;
      final twinklePhase = r.nextDouble() * math.pi * 2;
      final t = time + offset;
      final cycle = (t / period).floor();
      final phase = (t / period) - cycle;
      // Fresh random spot for this cycle only.
      final pos = math.Random(seed * 2654435761 + i * 97531 + cycle * 7919);
      final x = pos.nextDouble() * size.width;
      final y = pos.nextDouble() * size.height;
      // Smooth in/out envelope with a small hold in the middle.
      final envelope = phase < 0.22
          ? phase / 0.22
          : (phase > 0.78 ? (1 - phase) / 0.22 : 1.0);
      final easedEnvelope = Curves.easeInOutSine.transform(
        envelope.clamp(0.0, 1.0),
      );
      final twinkle =
          0.55 + 0.45 * math.sin(t * twinkleRate * math.pi * 2 + twinklePhase);
      final scale = strength * easedEnvelope * twinkle;
      if (scale <= 0.02) continue;
      final radius = baseR * scale;
      final alpha =
          (0.55 + 0.45 * twinkle).clamp(0.0, 1.0) * strength * easedEnvelope;
      final path = Path()
        ..moveTo(x, y - radius * 1.7)
        ..quadraticBezierTo(
          x + radius * 0.18,
          y - radius * 0.18,
          x + radius * 1.7,
          y,
        )
        ..quadraticBezierTo(
          x + radius * 0.18,
          y + radius * 0.18,
          x,
          y + radius * 1.7,
        )
        ..quadraticBezierTo(
          x - radius * 0.18,
          y + radius * 0.18,
          x - radius * 1.7,
          y,
        )
        ..quadraticBezierTo(
          x - radius * 0.18,
          y - radius * 0.18,
          x,
          y - radius * 1.7,
        )
        ..close();
      canvas.drawPath(path, Paint()..color = color.withValues(alpha: alpha));
      canvas.drawCircle(
        Offset(x, y),
        radius * 0.32,
        Paint()
          ..color = Colors.white.withValues(
            alpha: 0.85 * scale * easedEnvelope,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CompactionSparkleFieldPainter old) {
    return old.intensity != intensity ||
        old.time != time ||
        old.color != color ||
        old.seed != seed ||
        old.count != count;
  }
}
