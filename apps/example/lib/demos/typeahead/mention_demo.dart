import 'package:liquid/demos/typeahead/mention_fixture.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Example of inline `@` mentions in a plain `LdInput`-style field.
///
/// Typing `@` opens a caret-anchored Suggestion Menu with grouped rich rows
/// (avatars/icons, title, subtitle). Accepting a Suggestion inserts its
/// formatted `@handle` plus a trailing space, closes the menu, and lets the
/// parsed Query expose the mention as a Trigger Token.
class MentionDemo extends StatefulWidget {
  const MentionDemo({super.key, this.fixture, this.embedded = false});

  /// Fixture used for mention Triggers and mention lookup.
  final MentionFixture? fixture;

  /// Whether to render only the example content for embedding in a component
  /// page instead of a full scaffold body with its own heading.
  final bool embedded;

  @override
  State<MentionDemo> createState() => _MentionDemoState();
}

class _MentionDemoState extends State<MentionDemo> {
  late final MentionFixture _fixture;
  late final LdQueryEditingController _controller;
  late LdQuery _query;

  @override
  void initState() {
    super.initState();
    _fixture = widget.fixture ?? MentionFixture();
    _controller = LdQueryEditingController(triggers: _fixture.triggers);
    _query = _controller.query;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context);
    final people = _fixture.mentionedPeople(_controller.text);
    final teams = _fixture.mentionedTeams(_controller.text);
    final canonicalQuery = _controller.text.trim();

    final examples = <Widget>[
      LdTypeahead(
        key: const ValueKey('mentionTypeahead'),
        controller: _controller,
        triggers: _fixture.triggers,
        label: 'Add a mention',
        hint: 'Try @sam or @design',
        leading: const Icon(LucideIcons.atSign),
        showClear: true,
        onChanged: (text, query) {
          setState(() => _query = query);
        },
        onCleared: () {
          setState(() => _query = _controller.query);
        },
      ),
      LdCard(
        padding: theme.pad(size: LdSize.m),
        child: LdAutoSpace(
          children: [
            LdText.caption('Canonical query'),
            LdText.p(canonicalQuery.isEmpty ? '(empty)' : canonicalQuery, key: const ValueKey('mentionCanonicalQuery')),
            if (_query.tokens.isNotEmpty)
              Wrap(
                key: const ValueKey('mentionParsedTokens'),
                spacing: theme.paddingSize(size: LdSize.s),
                runSpacing: theme.paddingSize(size: LdSize.s),
                children: [for (final token in _query.tokens) LdTag(child: Text(_tokenSummary(token)))],
              )
            else
              LdMute(child: LdText.ps('No parsed tokens')),
          ],
        ),
      ),
      if (people.isNotEmpty) ...[
        LdText.caption('Mentioned people'),
        LdCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final person in people)
                LdListItem(
                  key: ValueKey('mentionPerson-${person.id}'),
                  title: Text(person.name),
                  subtitle: Text('@${person.handle} · ${person.role}'),
                  leading: LdAvatar(circular: true, size: LdSize.s, child: Text(person.initials)),
                ),
            ],
          ),
        ),
      ],
      if (teams.isNotEmpty) ...[
        LdText.caption('Mentioned teams'),
        LdCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final team in teams)
                LdListItem(
                  key: ValueKey('mentionTeam-${team.id}'),
                  title: Text(team.name),
                  subtitle: Text('@${team.handle} · ${team.description}'),
                  leading: const Icon(LucideIcons.users),
                ),
            ],
          ),
        ),
      ],
    ];
    if (widget.embedded) return LdAutoSpace(children: examples);
    return LdScaffoldBody(
      addContainer: true,
      children: [
        LdText.h('Inline @ mention Typeahead'),
        LdText.p(
          'Type @ in this plain field to open a caret-anchored Suggestion Menu '
          'with grouped rich rows. Accepting a row inserts its formatted '
          '@handle plus a trailing space and returns to normal editing.',
        ),
        ...examples,
      ],
    );
  }

  String _tokenSummary(LdQueryToken token) {
    final negation = token.isNegated ? '-' : '';
    return switch (token.kind) {
      LdQueryTokenKind.freeText =>
        '$negation${token.raw.startsWith('-') ? token.raw.substring(1) : token.raw} (free text)',
      LdQueryTokenKind.qualifier => '$negation${token.qualifierId}:${token.rawValue ?? ''} (qualifier)',
      LdQueryTokenKind.triggerMention => '${token.raw} (trigger mention)',
    };
  }
}
