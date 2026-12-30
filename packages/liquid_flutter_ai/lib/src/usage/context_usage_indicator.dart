import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/src/compose/compose_option.dart';
import 'package:liquid_flutter_ai/src/usage/usage_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Compact context-window gauge for compose chrome.
///
/// Renders as an icon-only [LdComposeOption] pill with a progress ring (or
/// gauge icon when no limit is known). Place it in `LdComposeBar.options`.
///
/// Accepts precomputed [contextUsage]; the host owns model fetch / estimation.
class LdContextUsageIndicator extends StatelessWidget {
  final LdContextUsage contextUsage;
  final VoidCallback? onTap;
  final LdSize size;

  const LdContextUsageIndicator({
    super.key,
    required this.contextUsage,
    this.size = LdSize.m,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final usage = contextUsage;
    if (!usage.hasLimit && usage.estimatedTokens == 0) {
      return const SizedBox.shrink();
    }

    final theme = LdTheme.of(context, listen: true);
    final progressColor = switch (usage.usageRatio) {
      >= 0.9 => theme.errorColor,
      >= 0.75 => theme.warningColor,
      _ => theme.primaryColor,
    };
    final Widget icon = Builder(
      builder: (context) {
        final iconSize =
            IconTheme.of(context).size ?? theme.labelSize(size) * 1.15;
        return usage.hasLimit
            ? SizedBox(
                width: iconSize,
                height: iconSize,
                child: CircularProgressIndicator(
                  value: usage.usageRatio,
                  color: progressColor,
                  strokeWidth: iconSize * 0.16,
                  backgroundColor: theme.neutralShade(3),
                ),
              )
            : Icon(LucideIcons.gauge, size: iconSize, color: progressColor);
      },
    );

    return LdComposeOption(leading: icon, size: size, onPressed: onTap);
  }
}
