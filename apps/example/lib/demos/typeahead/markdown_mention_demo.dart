import 'package:liquid/demos/typeahead/markdown_mention_fixture.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_md/liquid_flutter_md.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Example of inline `@` mentions in the Markdown editor.
///
/// Typing `@` opens the shared caret-anchored Suggestion Menu with grouped
/// rich rows (avatars/icons, title, subtitle, badge). Accepting a Suggestion
/// inserts its formatted `@handle` plus a trailing space and closes the menu.
/// The canonical Markdown source stays plain text while accepted mentions
/// render as inline chips through the chip builder hook.
class MarkdownMentionDemo extends StatefulWidget {
  const MarkdownMentionDemo({super.key, this.fixture, this.embedded = false});

  /// Fixture used for mention Triggers, chips, and mention lookup.
  final MarkdownMentionFixture? fixture;

  /// Whether to render only the example content for embedding in a component
  /// page instead of a full scaffold body with its own heading.
  final bool embedded;

  @override
  State<MarkdownMentionDemo> createState() => _MarkdownMentionDemoState();
}

class _MarkdownMentionDemoState extends State<MarkdownMentionDemo> {
  late final MarkdownMentionFixture _fixture;
  late final LdMarkdownEditingController _controller;
  LdQuery _query = const LdQuery(text: '', tokens: []);

  @override
  void initState() {
    super.initState();
    _fixture = widget.fixture ?? MarkdownMentionFixture();
    _controller = _fixture.createController();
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

    final examples = <Widget>[
      LdCard(
        padding: theme.pad(size: LdSize.m),
        child: LdMarkdownEditor(
          key: const ValueKey('markdownMentionEditor'),
          controller: _controller,
          triggers: _fixture.triggers,
          chipBuilder: MarkdownMentionFixture.buildMentionChip,
          minLines: 6,
          hintText: 'Write Markdown and mention teammates with @…',
          onChanged: (text) {
            setState(() => _query = _controller.query);
          },
        ),
      ),
      LdCard(
        padding: theme.pad(size: LdSize.m),
        child: LdAutoSpace(
          children: [
            LdText.caption('Canonical Markdown source'),
            LdText.p(_controller.text, key: const ValueKey('markdownMentionCanonicalSource')),
            if (_query.tokens.isNotEmpty)
              Wrap(
                key: const ValueKey('markdownMentionParsedTokens'),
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
                  key: ValueKey('markdownMentionPerson-${person.id}'),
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
                  key: ValueKey('markdownMentionTeam-${team.id}'),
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
        LdText.h('Markdown @ mention Triggers'),
        LdText.p(
          'Type @ in the Markdown editor to open a caret-anchored Suggestion '
          'Menu with grouped rich rows. Accepting a row inserts its formatted '
          '@handle plus a trailing space; the Markdown source stays canonical '
          'while mentions render as inline chips.',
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
