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

  /// Parses canonical Markdown source using this fixture's Triggers.
  LdQuery parse(String text) => LdQuery.parse(text, triggers: triggers);

  /// People mentioned as `@handle` Trigger Tokens in [text].
  List<MentionPerson> mentionedPeople(String text) => mentions.mentionedPeople(text);

  /// Teams mentioned as `@handle` Trigger Tokens in [text].
  List<MentionTeam> mentionedTeams(String text) => mentions.mentionedTeams(text);

  /// Renders a Trigger mention Token as a compact inline chip.
  static WidgetSpan buildMentionChip(BuildContext context, LdQueryToken token) {
    final theme = LdTheme.of(context);
    return WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: LdTag(
        key: ValueKey('markdownMentionChip-${token.raw}'),
        color: theme.secondary,
        size: LdSize.s,
        child: Text(token.raw),
      ),
    );
  }
}
