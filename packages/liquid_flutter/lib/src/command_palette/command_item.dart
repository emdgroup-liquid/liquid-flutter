part of 'command_palette.dart';

/// What should happen to the palette after a command finishes.
enum LdCommandDisposition {
  /// Close the palette and return the command selection.
  dismiss,

  /// Keep the palette open, for example to push a tier or show a result.
  stayOpen,
}

/// Base type for everything the [LdCommandPalette] can display.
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
  String get titleText => searchText ?? ldCommandTextOf(title);

  /// Searchable representation of [subtitle].
  String get subtitleText => ldCommandTextOf(subtitle);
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

/// A command that runs asynchronous work through an [LdSubmitController].
///
/// Exactly one of [config] or [controller] must be supplied. With [config] the
/// palette creates and owns a controller lazily for this command's [id]. With
/// [controller] the palette only observes and triggers the supplied controller;
/// its owner remains responsible for the argument and disposal.
final class LdSubmitCommand<Result> extends LdCommandItem {
  LdSubmitCommand({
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
    this.config,
    this.controller,
    this.resultDisposition = LdCommandDisposition.dismiss,
    this.resultBuilder,
  })  : assert(
          config != null || controller != null,
          'LdSubmitCommand requires either config or controller.',
        ),
        assert(
          config == null || controller == null,
          'LdSubmitCommand accepts only one of config or controller.',
        ),
        assert(
          config == null || !config.autoTrigger,
          'LdSubmitCommand configs must not set autoTrigger; '
          'the palette is the trigger.',
        ),
        assert(
          resultBuilder == null || resultDisposition == LdCommandDisposition.stayOpen,
          'resultBuilder requires resultDisposition to be stayOpen.',
        );

  /// Configuration for a controller owned by the palette.
  final LdSubmitConfig<Result, LdCommandInvocation>? config;

  /// Externally owned controller that the palette observes and triggers.
  ///
  /// The palette never sets its argument and never disposes it.
  final LdSubmitController<dynamic, dynamic>? controller;

  /// What happens when the submit reaches a result.
  ///
  /// Errors always keep the palette open. Defaults to
  /// [LdCommandDisposition.dismiss].
  final LdCommandDisposition resultDisposition;

  /// Builds an inline result while the palette stays open.
  ///
  /// Requires [resultDisposition] to be [LdCommandDisposition.stayOpen].
  final LdSubmitResultBuilder<Result, LdCommandInvocation>? resultBuilder;

  /// Creates the palette-owned controller with [Result] still bound.
  LdSubmitController<dynamic, dynamic> _createOwnedController() {
    return LdSubmitController<Result, LdCommandInvocation>(
      config: config!,
      arg: ValueNotifier<LdCommandInvocation?>(null),
    );
  }

  bool get _hasResultRenderer => resultBuilder != null;

  /// Renders a result while keeping [Result] bound through type erasure.
  Widget _buildResult(
    BuildContext context,
    dynamic result,
    LdSubmitController<dynamic, dynamic> controller,
  ) {
    return resultBuilder!(
      context,
      result as Result,
      controller as LdSubmitController<Result, LdCommandInvocation>,
    );
  }
}

/// Extracts searchable plain text from a [Text] or [RichText] widget.
///
/// Shared by command items and the monkey bridge so composed labels are
/// interpreted consistently. Returns an empty string for other widget types
/// and null.
String ldCommandTextOf(Widget? widget) {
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
