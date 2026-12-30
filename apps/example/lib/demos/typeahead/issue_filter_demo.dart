import 'package:flutter/services.dart';
import 'package:liquid/demos/typeahead/issue_filter_fixture.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Example of a GitHub-style issue filter composed with [LdTypeahead].
///
/// The canonical Query text can be copied, edited as shared text, and
/// re-parsed. Tokens are evaluated against the local [IssueFilterFixture],
/// including free text, negated Tokens, and quoted Values. The `label:`
/// Qualifier loads Labels asynchronously.
class IssueFilterDemo extends StatefulWidget {
  const IssueFilterDemo({super.key, this.fixture});

  /// Fixture used for Qualifiers, async Labels, and evaluation.
  final IssueFilterFixture? fixture;

  @override
  State<IssueFilterDemo> createState() => _IssueFilterDemoState();
}

class _IssueFilterDemoState extends State<IssueFilterDemo> {
  late final IssueFilterFixture _fixture;
  late final LdQueryEditingController _controller;
  late final TextEditingController _sharedQueryController;
  late LdQuery _query;
  String _copiedQuery = '';

  @override
  void initState() {
    super.initState();
    _fixture = widget.fixture ?? IssueFilterFixture();
    _controller = LdQueryEditingController(qualifiers: _fixture.qualifiers);
    _sharedQueryController = TextEditingController();
    _query = _controller.query;
  }

  @override
  void dispose() {
    _controller.dispose();
    _sharedQueryController.dispose();
    super.dispose();
  }

  Future<void> _copyQuery() async {
    final text = _controller.text.trim();
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    _sharedQueryController.text = text;
    setState(() {
      _copiedQuery = text;
    });
  }

  void _applySharedQuery() {
    final text = _sharedQueryController.text;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
      composing: TextRange.empty,
    );
    setState(() {
      _query = _controller.query;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context);
    final results = _fixture.filter(_query);
    final canonicalQuery = _controller.text.trim();

    return LdScaffoldBody(
      addContainer: true,
      children: [
        LdText.h('Issue filter Typeahead'),
        LdText.p(
          'Compose a GitHub-style filter such as '
          'is:issue state:open label:"good first issue". The field text stays '
          'canonical so it can be copied, edited as shared text, and re-parsed.',
        ),
        LdTypeahead(
          key: const ValueKey('issueFilterTypeahead'),
          controller: _controller,
          qualifiers: _fixture.qualifiers,
          label: 'Filter issues',
          hint: 'is:issue state:open label:"good first issue"',
          leading: const Icon(LucideIcons.search),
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
                key: const ValueKey('issueFilterCanonicalQuery'),
              ),
              if (_query.tokens.isNotEmpty)
                Wrap(
                  key: const ValueKey('issueFilterParsedTokens'),
                  spacing: theme.paddingSize(size: LdSize.s),
                  runSpacing: theme.paddingSize(size: LdSize.s),
                  children: [
                    for (final token in _query.tokens)
                      LdTag(
                        child: Text(_tokenSummary(token)),
                      ),
                  ],
                )
              else
                LdMute(child: LdText.ps('No parsed tokens')),
              Wrap(
                spacing: theme.paddingSize(size: LdSize.s),
                runSpacing: theme.paddingSize(size: LdSize.s),
                children: [
                  LdButton.outline(
                    key: const ValueKey('issueFilterCopyQuery'),
                    leading: const Icon(LucideIcons.copy),
                    onPressed: _copyQuery,
                    child: const Text('Copy query'),
                  ),
                ],
              ),
              if (_copiedQuery.isNotEmpty)
                LdText.ps(
                  'Copied query: $_copiedQuery',
                  key: const ValueKey('issueFilterCopiedQuery'),
                ),
            ],
          ),
        ),
        LdCard(
          padding: theme.pad(size: LdSize.m),
          child: LdAutoSpace(
            children: [
              LdText.hs('Share and re-parse'),
              LdInput(
                key: const ValueKey('issueFilterSharedQueryInput'),
                controller: _sharedQueryController,
                label: 'Shared query text',
                hint: 'Paste a shared query',
                onSubmitted: (_) => _applySharedQuery(),
              ),
              LdButton(
                key: const ValueKey('issueFilterApplySharedQuery'),
                leading: const Icon(LucideIcons.textCursorInput),
                onPressed: _applySharedQuery,
                child: const Text('Re-parse shared query'),
              ),
            ],
          ),
        ),
        LdText.caption('Matching issues'),
        LdText.ps('${results.length} of ${_fixture.issues.length} issues'),
        LdCard(
          padding: EdgeInsets.zero,
          child: results.isEmpty
              ? Padding(
                  padding: theme.pad(size: LdSize.m),
                  child: LdText.ps(
                    'No issues match this query.',
                    key: const ValueKey('issueFilterEmpty'),
                  ),
                )
              : Column(
                  children: [
                    for (final issue in results)
                      LdListItem(
                        key: ValueKey('issueFilterIssue-${issue.number}'),
                        title: Text(issue.title),
                        subtitle: Text(
                          '#${issue.number} · ${issue.type} · ${issue.state} · '
                          '${issue.labels.join(', ')}',
                        ),
                        leading: Icon(
                          issue.isPullRequest
                              ? LucideIcons.gitFork
                              : LucideIcons.circle,
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  String _tokenSummary(LdQueryToken token) {
    final negation = token.isNegated ? '-' : '';
    return switch (token.kind) {
      LdQueryTokenKind.freeText =>
        '$negation${token.raw.startsWith('-') ? token.raw.substring(1) : token.raw} (free text)',
      LdQueryTokenKind.qualifier =>
        '$negation${token.qualifierId}:${token.rawValue ?? ''} (qualifier)',
      LdQueryTokenKind.triggerMention => '${token.raw} (trigger mention)',
    };
  }
}
