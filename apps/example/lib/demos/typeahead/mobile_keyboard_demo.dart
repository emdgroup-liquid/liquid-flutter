import 'package:liquid/demos/typeahead/mobile_keyboard_fixture.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Example of the mobile keyboard-anchored Suggestion card.
///
/// Wraps the field in a mobile platform preview so the default
/// [LdTypeaheadAnchor.auto] resolves to keyboard anchoring. Typing `@` opens
/// a compact floating rounded card above the soft keyboard with the
/// "Tagging friends..." hint header, about four scrollable rows, and rich
/// `LdListItem`-consistent rows.
class MobileKeyboardDemo extends StatefulWidget {
  const MobileKeyboardDemo({super.key, this.fixture, this.embedded = false});

  /// Fixture used for mention Triggers and mention lookup.
  final MobileKeyboardFixture? fixture;

  /// Whether to render only the example content for embedding in a component
  /// page instead of a full scaffold body with its own heading.
  final bool embedded;

  @override
  State<MobileKeyboardDemo> createState() => _MobileKeyboardDemoState();
}

class _MobileKeyboardDemoState extends State<MobileKeyboardDemo> {
  late final MobileKeyboardFixture _fixture;
  late final LdQueryEditingController _controller;
  late final LdTheme _mobileTheme;
  LdQuery _query = const LdQuery(text: '', tokens: []);

  @override
  void initState() {
    super.initState();
    _fixture = widget.fixture ?? MobileKeyboardFixture();
    _controller = LdQueryEditingController(triggers: _fixture.triggers);
    _query = _controller.query;
    _mobileTheme = LdTheme()..platform = LdPlatform.ios;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final friends = _fixture.mentionedFriends(_controller.text);
    final canonicalQuery = _controller.text.trim();

    return LdThemeProvider(
      platform: LdPlatform.ios,
      theme: _mobileTheme,
      child: Builder(
        builder: (context) {
          final theme = LdTheme.of(context);
          final examples = <Widget>[
            LdTypeahead(
              key: const ValueKey('mobileKeyboardTypeahead'),
              controller: _controller,
              triggers: _fixture.triggers,
              keyboardHintHeader: MobileKeyboardFixture.hintHeader,
              label: 'Tag friends',
              hint: 'Try @sam or @ada',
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
                  LdText.p(
                    canonicalQuery.isEmpty ? '(empty)' : canonicalQuery,
                    key: const ValueKey('mobileKeyboardCanonicalQuery'),
                  ),
                  if (_query.tokens.isNotEmpty)
                    Wrap(
                      key: const ValueKey('mobileKeyboardParsedTokens'),
                      spacing: theme.paddingSize(size: LdSize.s),
                      runSpacing: theme.paddingSize(size: LdSize.s),
                      children: [for (final token in _query.tokens) LdTag(child: Text(_tokenSummary(token)))],
                    )
                  else
                    LdMute(child: LdText.ps('No parsed tokens')),
                ],
              ),
            ),
            if (friends.isNotEmpty) ...[
              LdText.caption('Tagged friends'),
              LdCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final friend in friends)
                      LdListItem(
                        key: ValueKey('mobileKeyboardFriend-${friend.id}'),
                        title: Text(friend.name),
                        subtitle: Text('@${friend.handle} · ${friend.role}'),
                        leading: LdAvatar(circular: true, size: LdSize.s, child: Text(friend.initials)),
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
              LdText.h('Mobile keyboard Suggestion card'),
              LdText.p(
                'On mobile, typing @ opens a compact floating Suggestion card '
                'directly above the soft keyboard. It shows the hint header '
                '"${MobileKeyboardFixture.hintHeader}", stays about four rows '
                'tall while scrolling, keeps the keyboard open, and supports '
                'Arrow/Tab navigation with Enter to accept and Escape to close.',
              ),
              ...examples,
            ],
          );
        },
      ),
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
