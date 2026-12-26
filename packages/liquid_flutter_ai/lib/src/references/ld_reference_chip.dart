import 'dart:math' as math;

import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_md/liquid_flutter_md.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Maximum width of a reference chip before the available-width fraction caps
/// it.
const double _kMaxChipWidth = 240;

/// Fraction of the available width a reference chip may occupy.
const double _kChipWidthFraction = 0.7;

/// Minimum hit target size for the dismiss affordance.
const double _kDismissTargetSize = 32;

/// Key of the dismiss affordance hit target.
const ValueKey<String> _kDismissKey = ValueKey('ld-reference-chip-dismiss');

/// Inline chip representing a parsed [LdReference] in a prompt or transcript.
///
/// File references show the basename plus line or line range, with the full
/// path in a [Tooltip]. Quoted-text references show a quote icon and the
/// excerpt. Both are single-line, ellipsized and constrained to
/// `min(240, availableWidth * 0.7)`.
class LdReferenceChip extends StatelessWidget {
  const LdReferenceChip({
    super.key,
    required this.reference,
    this.onTap,
    this.onDismiss,
    this.size = LdSize.m,
  });

  /// The parsed reference to render.
  final LdReference reference;

  /// Called when the chip is tapped.
  final VoidCallback? onTap;

  /// Called when the dismiss affordance is tapped. When null, no dismiss
  /// affordance is shown.
  final VoidCallback? onDismiss;

  /// Visual size passed through to [LdTag].
  final LdSize size;

  @override
  Widget build(BuildContext context) {
    final label = _buildLabel();
    final tag = LdTag(
      size: size,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: ExcludeSemantics(child: label)),
          if (onDismiss != null) ...[
            ldHSpacerXS,
            const ExcludeSemantics(child: Icon(LucideIcons.x)),
          ],
        ],
      ),
    );

    // Keep the dismiss hit target at [_kDismissTargetSize] square without
    // letting its height stretch the visual tag (or the inline line box) far
    // above the label. The icon is painted by the tag above; the transparent
    // target overlays it.
    final chip = onDismiss == null
        ? tag
        : ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _kDismissTargetSize),
            child: Stack(
              alignment: Alignment.center,
              children: [
                tag,
                Positioned(
                  top: 0,
                  bottom: 0,
                  right: 0,
                  child: Center(child: _buildDismiss(onDismiss!)),
                ),
              ],
            ),
          );

    final tappable = LdWrapConditional(
      condition: onTap != null,
      builder: (context, child) => MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: child,
        ),
      ),
      child: chip,
    );

    final tooltipMessage = switch (reference) {
      LdFileReference(:final path) => path,
      LdTextReference() => null,
    };

    final content = LdWrapConditional(
      condition: tooltipMessage != null,
      builder: (context, child) =>
          Tooltip(message: tooltipMessage!, child: child),
      child: tappable,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.hasBoundedWidth
            ? math.min(
                _kMaxChipWidth,
                constraints.maxWidth * _kChipWidthFraction,
              )
            : _kMaxChipWidth;
        return Semantics(
          container: true,
          button: onTap != null,
          label: reference.toToken(),
          onTapHint: onTap == null ? null : 'Open reference',
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: content,
          ),
        );
      },
    );
  }

  Widget _buildLabel() {
    return switch (reference) {
      LdFileReference(:final path, :final line, :final endLine) =>
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            _fileLabel(path: path, line: line, endLine: endLine),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      LdTextReference(:final excerpt) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(LucideIcons.quote),
          ldHSpacerXS,
          Flexible(
            child: Text(excerpt, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    };
  }

  Widget _buildDismiss(VoidCallback onDismiss) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: Semantics(
        container: true,
        button: true,
        label: 'Dismiss reference',
        onTap: onDismiss,
        child: GestureDetector(
          key: _kDismissKey,
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: onDismiss,
          child: const SizedBox(
            width: _kDismissTargetSize,
            height: _kDismissTargetSize,
          ),
        ),
      ),
    );
  }
}

String _fileLabel({required String path, int? line, int? endLine}) {
  final normalized = path.replaceAll('\\', '/');
  final segments = normalized.split('/');
  final basename = segments.isEmpty ? path : segments.last;
  if (line == null) return basename;
  if (endLine != null && endLine != line) {
    return '$basename ($line\u2013$endLine)';
  }
  return '$basename ($line)';
}
