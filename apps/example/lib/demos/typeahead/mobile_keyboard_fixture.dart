import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

/// A friend available to the mobile keyboard Typeahead example.
class MobileKeyboardFriend {
  const MobileKeyboardFriend({
    required this.id,
    required this.name,
    required this.handle,
    required this.role,
    required this.initials,
    this.isFavorite = false,
  });

  final String id;
  final String name;
  final String handle;
  final String role;
  final String initials;
  final bool isFavorite;
}

/// Friends offered by [MobileKeyboardFixture]'s `@` mention Trigger.
const defaultMobileKeyboardFriends = <MobileKeyboardFriend>[
  MobileKeyboardFriend(
    id: 'sam',
    name: 'Sam Lee',
    handle: 'sam',
    role: 'Product lead',
    initials: 'SL',
    isFavorite: true,
  ),
  MobileKeyboardFriend(
    id: 'ada',
    name: 'Ada Chen',
    handle: 'ada',
    role: 'Design systems',
    initials: 'AC',
  ),
  MobileKeyboardFriend(
    id: 'marco',
    name: 'Marco Rossi',
    handle: 'marco',
    role: 'Staff engineer',
    initials: 'MR',
  ),
  MobileKeyboardFriend(
    id: 'priya',
    name: 'Priya Nair',
    handle: 'priya',
    role: 'Research',
    initials: 'PN',
  ),
  MobileKeyboardFriend(
    id: 'jordan',
    name: 'Jordan Park',
    handle: 'jordan',
    role: 'Support',
    initials: 'JP',
  ),
  MobileKeyboardFriend(
    id: 'nina',
    name: 'Nina Patel',
    handle: 'nina',
    role: 'Data science',
    initials: 'NP',
  ),
  MobileKeyboardFriend(
    id: 'omar',
    name: 'Omar Haddad',
    handle: 'omar',
    role: 'Platform',
    initials: 'OH',
  ),
  MobileKeyboardFriend(
    id: 'lena',
    name: 'Lena Fischer',
    handle: 'lena',
    role: 'Brand',
    initials: 'LF',
  ),
];

/// Local fixture for the mobile keyboard-anchored Suggestion card example.
///
/// Configures a word-start `@` Trigger with a "Friends" Suggestion Group,
/// rich avatar rows, a trailing Owner badge, and the optional hint header
/// "Tagging friends..." shown at the top of the floating card.
class MobileKeyboardFixture {
  MobileKeyboardFixture({
    List<MobileKeyboardFriend> friends = defaultMobileKeyboardFriends,
  }) : friends = List.unmodifiable(friends) {
    triggers = List.unmodifiable([
      LdTypeaheadTrigger(
        characters: const ['@'],
        constraint: LdTypeaheadTriggerConstraint.wordStart,
        suggestionGroups: [
          LdTypeaheadSuggestionGroup(
            title: 'Friends',
            hint: 'People you can tag',
            suggestions: [
              for (final friend in this.friends)
                LdTypeaheadSuggestion(
                  title: friend.name,
                  subtitle: '@${friend.handle} · ${friend.role}',
                  leading: LdAvatar(
                    circular: true,
                    size: LdSize.s,
                    child: Text(friend.initials),
                  ),
                  trailing: friend.isFavorite
                      ? const LdBadge(size: LdSize.s, child: Text('Owner'))
                      : null,
                  value: friend,
                  filterText: '${friend.name} ${friend.handle} ${friend.role}',
                ),
            ],
          ),
        ],
        formatter: _formatFriend,
      ),
    ]);
  }

  /// Hint header shown above the keyboard-anchored Suggestion card.
  static const String hintHeader = 'Tagging friends...';

  /// Friends offered by the example mention Trigger.
  final List<MobileKeyboardFriend> friends;

  /// Triggers registered for parsing and Typeahead completion.
  late final List<LdTypeaheadTrigger> triggers;

  /// Parses [text] using this fixture's mention Triggers.
  LdQuery parse(String text) => LdQuery.parse(text, triggers: triggers);

  /// Friends mentioned as `@handle` Trigger Tokens in [text].
  List<MobileKeyboardFriend> mentionedFriends(String text) {
    final handles = {
      for (final token in parse(text).tokens)
        if (token.isTriggerMention)
          token.raw.startsWith('-')
              ? token.raw.substring(1).toLowerCase()
              : token.raw.toLowerCase(),
    };
    return [
      for (final friend in friends)
        if (handles.contains('@${friend.handle.toLowerCase()}')) friend,
    ];
  }
}

String _formatFriend(LdTypeaheadSuggestion suggestion) {
  final value = suggestion.value;
  if (value is MobileKeyboardFriend) return '@${value.handle}';
  return '@${suggestion.filterText ?? suggestion.title}';
}
