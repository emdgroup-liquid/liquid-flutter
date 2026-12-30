part of 'command_palette.dart';

/// Controls how a scope contributes to the commands accumulated by its
/// ancestors.
enum LdScopeMode {
  /// Append this scope's groups to the inherited commands.
  inherit,

  /// Discard everything inherited so far and start from this scope.
  replace,
}

/// A labelled group of commands within a [LdCommandScope].
class LdCommandGroup {
  const LdCommandGroup({
    required this.id,
    required this.title,
    this.icon,
    this.items = const [],
  });

  final String id;
  final String title;
  final IconData? icon;
  final List<LdCommandItem> items;

  LdCommandGroup _withItems(List<LdCommandItem> items) {
    return LdCommandGroup(id: id, title: title, icon: icon, items: items);
  }
}

/// A context contribution mounted by a subtree.
///
/// Scopes are composed from the root to the leaf. The [mode] decides whether
/// [groups] are appended to the inherited commands or replace them.
class LdCommandScope {
  const LdCommandScope({
    required this.id,
    required this.title,
    this.leading,
    this.searchHint,
    this.groups = const [],
    this.mode = LdScopeMode.inherit,
  });

  final String id;

  /// Short label used by the palette, for example on a scope card.
  final String title;

  /// Optional widget shown alongside [title].
  final Widget? leading;

  /// Placeholder hint for the search field while this scope is active.
  final String? searchHint;

  final List<LdCommandGroup> groups;
  final LdScopeMode mode;
}
