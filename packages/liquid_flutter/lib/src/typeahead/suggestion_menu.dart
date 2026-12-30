import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

/// Low-level presentational shell for a Suggestion Menu.
///
/// Renders the themed surface (background, border, radius, shadow) and
/// constrains the menu height. Content such as suggestions or suggestion
/// groups is supplied by the caller. An optional [header] can be used for a
/// group title or contextual hint above the content.
class LdSuggestionMenu extends StatelessWidget {
  /// Default maximum menu height shared by suggestion surfaces.
  static const double defaultMaxHeight = 300;

  const LdSuggestionMenu({
    super.key,
    required this.child,
    this.header,
    this.maxHeight = defaultMaxHeight,
    this.padding = EdgeInsets.zero,
  });

  /// The menu content, typically a scrollable list of suggestions.
  final Widget child;

  /// Optional header rendered above [child], such as a hint header.
  final Widget? header;

  /// Maximum height of the menu shell. When null the menu fills the
  /// constraints provided by its parent.
  final double? maxHeight;

  /// Padding applied around [child].
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context);

    final content = LdWrapConditional(
      condition: padding != EdgeInsets.zero,
      child: child,
      builder: (context, padded) => Padding(padding: padding, child: padded),
    );

    final shell = Container(
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        color: theme.surface.withAlpha(255),
        borderRadius: theme.radius(LdSize.m),
        border: Border.all(color: theme.border, width: theme.borderWidth),
        boxShadow: [ldShadowSticky],
      ),
      child: LdWrapConditional(
        condition: header != null,
        child: content,
        builder: (context, body) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            header!,
            Flexible(child: body),
          ],
        ),
      ),
    );

    final maxHeight = this.maxHeight;
    if (maxHeight == null) {
      return shell;
    }

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: shell,
    );
  }
}
