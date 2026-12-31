import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// A teammate available to the example `@` mention Trigger.
class MentionPerson {
  const MentionPerson({
    required this.id,
    required this.name,
    required this.handle,
    required this.role,
    required this.initials,
  });

  final String id;
  final String name;
  final String handle;
  final String role;
  final String initials;
}

/// A team available to the example `@` mention Trigger.
class MentionTeam {
  const MentionTeam({required this.id, required this.name, required this.handle, required this.description});

  final String id;
  final String name;
  final String handle;
  final String description;
}

/// People offered by [MentionFixture]'s `@` mention Suggestions.
const defaultMentionPeople = <MentionPerson>[
  MentionPerson(id: 'sam', name: 'Sam Lee', handle: 'sam', role: 'Product lead', initials: 'SL'),
  MentionPerson(id: 'ada', name: 'Ada Chen', handle: 'ada', role: 'Design systems', initials: 'AC'),
  MentionPerson(id: 'marco', name: 'Marco Rossi', handle: 'marco', role: 'Staff engineer', initials: 'MR'),
  MentionPerson(id: 'priya', name: 'Priya Nair', handle: 'priya', role: 'Research', initials: 'PN'),
];

/// Teams offered by [MentionFixture]'s `@` mention Suggestions.
const defaultMentionTeams = <MentionTeam>[
  MentionTeam(
    id: 'design-systems',
    name: 'Design Systems',
    handle: 'design-systems',
    description: 'Components, tokens, and accessibility',
  ),
  MentionTeam(
    id: 'platform',
    name: 'Platform',
    handle: 'platform',
    description: 'Infrastructure and developer tooling',
  ),
];

/// Local fixture for an inline `@` mention Typeahead in a plain field.
///
/// Configures a word-start `@` Trigger that produces two titled Suggestion
/// Groups ("People" and "Teams") with rich rows: avatars or icons, a title,
/// a subtitle, and a trailing badge. Accepted mentions format as `@handle`.
class MentionFixture {
  MentionFixture({List<MentionPerson> people = defaultMentionPeople, List<MentionTeam> teams = defaultMentionTeams})
    : people = List.unmodifiable(people),
      teams = List.unmodifiable(teams) {
    triggers = List.unmodifiable([
      LdTypeaheadTrigger(
        characters: const ['@'],
        constraint: LdTypeaheadTriggerConstraint.wordStart,
        suggestionGroups: [
          LdTypeaheadSuggestionGroup(
            title: 'People',
            hint: 'Tagging teammates...',
            suggestions: [
              for (final person in this.people)
                LdTypeaheadSuggestion(
                  title: person.name,
                  subtitle: '@${person.handle} · ${person.role}',
                  leading: LdAvatar(circular: true, size: LdSize.s, child: Text(person.initials)),
                  value: person,
                  filterText: '${person.name} ${person.handle} ${person.role}',
                ),
            ],
          ),
          LdTypeaheadSuggestionGroup(
            title: 'Teams',
            hint: 'Notify a whole team',
            suggestions: [
              for (final team in this.teams)
                LdTypeaheadSuggestion(
                  title: team.name,
                  subtitle: team.description,
                  leading: const Icon(LucideIcons.users),
                  trailing: const LdBadge(size: LdSize.s, child: Text('Team')),
                  value: team,
                  filterText: '${team.name} ${team.handle} ${team.description}',
                ),
            ],
          ),
        ],
        formatter: _formatMention,
      ),
    ]);
  }

  /// People offered by the example mention Trigger.
  final List<MentionPerson> people;

  /// Teams offered by the example mention Trigger.
  final List<MentionTeam> teams;

  /// Triggers registered for parsing and Typeahead completion.
  late final List<LdTypeaheadTrigger> triggers;

  /// Parses [text] using this fixture's mention Triggers.
  LdQuery parse(String text) => LdQuery.parse(text, triggers: triggers);

  /// People mentioned as `@handle` Trigger Tokens in [text].
  List<MentionPerson> mentionedPeople(String text) {
    final handles = _mentionedHandles(text);
    return [
      for (final person in people)
        if (handles.contains('@${person.handle.toLowerCase()}')) person,
    ];
  }

  /// Teams mentioned as `@handle` Trigger Tokens in [text].
  List<MentionTeam> mentionedTeams(String text) {
    final handles = _mentionedHandles(text);
    return [
      for (final team in teams)
        if (handles.contains('@${team.handle.toLowerCase()}')) team,
    ];
  }

  Set<String> _mentionedHandles(String text) {
    return {
      for (final token in parse(text).tokens)
        if (token.isTriggerMention)
          token.raw.startsWith('-') ? token.raw.substring(1).toLowerCase() : token.raw.toLowerCase(),
    };
  }
}

String _formatMention(LdTypeaheadSuggestion suggestion) {
  final value = suggestion.value;
  if (value is MentionPerson) return '@${value.handle}';
  if (value is MentionTeam) return '@${value.handle}';
  return '@${suggestion.filterText ?? suggestion.title}';
}
