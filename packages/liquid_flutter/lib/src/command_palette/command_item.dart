part of 'command_palette.dart';

/// What should happen to the palette after a command finishes.
enum LdCommandDisposition {
  /// Close the palette and return the command selection.
  dismiss,

  /// Keep the palette open, for example to push a tier or show a result.
  stayOpen,
}

/// Base type for everything the command palette can display.
///
/// The hierarchy is sealed so renderers can switch exhaustively over the
/// supported command kinds. Concrete commands share the display and search
/// fields defined here.
sealed class LdCommandItem {
  const LdCommandItem({
    required this.id,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.color,
    this.searchText,
    this.keywords = const [],
    this.shortcuts = const <ShortcutActivator>{},
    this.disabled = false,
    this.children = const [],
  });

  /// Stable identity used for deduplication and selection results.
  final String id;

  /// Primary row content.
  final Widget title;

  /// Optional secondary row content.
  final Widget? subtitle;

  /// Optional widget shown before the title.
  final Widget? leading;

  /// Optional widget shown after the title, before shortcut hints.
  final Widget? trailing;

  /// Optional accent color, for example the theme error color for destructive
  /// commands.
  final LdColor? color;

  /// Overrides the searchable title text.
  ///
  /// This is useful when [title] is composed from widgets that are not plain
  /// [Text] or [RichText].
  final String? searchText;

  /// Additional terms that should match a query without being displayed.
  final List<String> keywords;

  /// Real shortcuts associated with the command.
  final Set<ShortcutActivator> shortcuts;

  /// Whether the command cannot be activated and is skipped by keyboard
  /// navigation.
  final bool disabled;

  /// Commands shown when this item is opened as a tier.
  final List<LdCommandItem> children;

  /// Searchable representation of [title].
  String get titleText => searchText ?? _ldCommandText(title);

  /// Searchable representation of [subtitle].
  String get subtitleText => _ldCommandText(subtitle);
}

/// A command that runs immediately when activated.
final class LdCommand extends LdCommandItem {
  const LdCommand({
    required super.id,
    required super.title,
    super.subtitle,
    super.leading,
    super.trailing,
    super.color,
    super.searchText,
    super.keywords,
    super.shortcuts,
    super.disabled,
    super.children,
    this.invoke,
  });

  /// Called when the command is activated.
  ///
  /// A null callback makes the command pure data: activating it dismisses the
  /// palette and returns [id] as the selection value. Return
  /// [LdCommandDisposition.stayOpen] to keep the palette open.
  final FutureOr<LdCommandDisposition> Function(LdCommandInvocation invocation)? invoke;
}

String _ldCommandText(Widget? widget) {
  if (widget == null) return '';
  if (widget is Text) {
    final data = widget.data;
    if (data != null) return data;
    return widget.textSpan?.toPlainText() ?? '';
  }
  if (widget is RichText) {
    return widget.text.toPlainText();
  }
  return '';
}
