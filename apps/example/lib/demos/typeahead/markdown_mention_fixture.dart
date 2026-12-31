import 'package:liquid/demos/typeahead/mention_fixture.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_md/liquid_flutter_md.dart';
import 'package:material_ui/material_ui.dart';

/// Starting Markdown source for the Markdown `@` mention example.
const defaultMarkdownMentionSource = '# Team notes\n\nThanks @ada for the design review.\n';

/// Example fixture for inline `@` mention completion in the Markdown editor.
///
/// Reuses [MentionFixture]'s word-start `@` Trigger and grouped rich
/// Suggestions ("People" and "Teams"), pairs them with a chip builder hook,
/// and keeps the canonical Markdown source plain-text authoritative.
class MarkdownMentionFixture {
  MarkdownMentionFixture({MentionFixture? mentions}) : mentions = mentions ?? MentionFixture();

  /// Shared mention Trigger and mentioned-entity lookup.
  final MentionFixture mentions;

  /// Triggers registered on the Markdown controller and editor.
  List<LdTypeaheadTrigger> get triggers => mentions.triggers;

  /// Creates a Markdown editing controller configured for `@` mentions and
  /// inline chips.
  LdMarkdownEditingController createController({String? text}) {
    return LdMarkdownEditingController(
      text: text ?? defaultMarkdownMentionSource,
      triggers: triggers,
      chipBuilder: buildMentionChip,
    );
  }

  /// Parses canonical Markdown source using Markdown-aware Trigger tokens.
  LdQuery parse(String text) {
    final controller = createController(text: text);
    try {
      return controller.query;
    } finally {
      controller.dispose();
    }
  }

  Set<String> _mentionedHandles(String text) {
    return {
      for (final token in parse(text).tokens)
        if (token.isTriggerMention)
          token.raw.startsWith('-') ? token.raw.substring(1).toLowerCase() : token.raw.toLowerCase(),
    };
  }

  /// People mentioned as `@handle` Trigger Tokens in [text].
  List<MentionPerson> mentionedPeople(String text) {
    final handles = _mentionedHandles(text);
    return [
      for (final person in mentions.people)
        if (handles.contains('@${person.handle.toLowerCase()}')) person,
    ];
  }

  /// Teams mentioned as `@handle` Trigger Tokens in [text].
  List<MentionTeam> mentionedTeams(String text) {
    final handles = _mentionedHandles(text);
    return [
      for (final team in mentions.teams)
        if (handles.contains('@${team.handle.toLowerCase()}')) team,
    ];
  }

  bool _isKnownHandle(String raw) {
    final handle = (raw.startsWith('-') ? raw.substring(1) : raw).toLowerCase();
    return mentions.people.any((person) => '@${person.handle.toLowerCase()}' == handle) ||
        mentions.teams.any((team) => '@${team.handle.toLowerCase()}' == handle);
  }

  /// Renders a known Trigger mention Token as a compact inline chip.
  ///
  /// Returns `null` for unknown handles so they fall back to plain trigger
  /// mention text instead of rendering as a chip.
  WidgetSpan? buildMentionChip(BuildContext context, LdQueryToken token) {
    if (!_isKnownHandle(token.raw)) return null;
    final theme = LdTheme.of(context);
    return WidgetSpan(
      alignment: PlaceholderAlignment.baseline,
      baseline: TextBaseline.alphabetic,
      child: LdTag(
        key: ValueKey('markdownMentionChip-${token.raw}'),
        color: theme.secondary,
        size: LdSize.s,
        child: Text(token.raw),
      ),
    );
  }
}
