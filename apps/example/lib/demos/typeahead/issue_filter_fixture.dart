import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// A GitHub-style issue in the local Typeahead filter fixture.
class Issue {
  const Issue({
    required this.number,
    required this.title,
    required this.body,
    required this.isPullRequest,
    required this.isClosed,
    required this.labels,
  });

  final int number;
  final String title;
  final String body;
  final bool isPullRequest;
  final bool isClosed;
  final List<String> labels;

  /// Value offered by the `is:` Qualifier.
  String get type => isPullRequest ? 'pr' : 'issue';

  /// Value offered by the `state:` Qualifier.
  String get state => isClosed ? 'closed' : 'open';
}

/// Labels available to the example fixture's async `label:` source.
const defaultIssueLabels = <String>[
  'bug',
  'documentation',
  'enhancement',
  'good first issue',
  'help wanted',
];

/// Local issues evaluated by [IssueFilterFixture].
const defaultIssues = <Issue>[
  Issue(
    number: 101,
    title: 'Typeahead menu flickers on mobile',
    body: 'The suggestion menu jumps when the keyboard opens. Needs a stable anchor.',
    isPullRequest: false,
    isClosed: false,
    labels: ['bug', 'good first issue'],
  ),
  Issue(
    number: 102,
    title: 'Async label loading for issue filters',
    body: 'Load labels lazily so large repositories stay responsive.',
    isPullRequest: true,
    isClosed: false,
    labels: ['enhancement', 'documentation'],
  ),
  Issue(
    number: 103,
    title: 'Crash when parsing quoted label values',
    body: 'A label with spaces in quotes should parse as one token.',
    isPullRequest: false,
    isClosed: true,
    labels: ['bug'],
  ),
  Issue(
    number: 104,
    title: 'Improve keyboard navigation in suggestion menu',
    body: 'Arrow keys and Tab should move the highlighted row into view.',
    isPullRequest: true,
    isClosed: true,
    labels: ['good first issue', 'help wanted'],
  ),
  Issue(
    number: 105,
    title: 'Document streaming token rendering',
    body: 'Show how the query stays canonical while spans are styled.',
    isPullRequest: false,
    isClosed: false,
    labels: ['documentation', 'help wanted'],
  ),
];

/// Local fixture for composing and evaluating a GitHub-style issue Query.
///
/// Provides `is:`, `state:`, and `label:` Qualifiers. `label:` loads its Values
/// asynchronously through [loadLabelSuggestions], which owns matching of the
/// typed fragment. [filter] evaluates a parsed [LdQuery] against [issues] with
/// implicit AND across Tokens (including free text, negated, and quoted Tokens).
class IssueFilterFixture {
  IssueFilterFixture({
    List<Issue> issues = defaultIssues,
    List<String> availableLabels = defaultIssueLabels,
    this.labelLoadDelay = const Duration(milliseconds: 300),
  }) : issues = List.unmodifiable(issues),
       availableLabels = List.unmodifiable(availableLabels) {
    qualifiers = List.unmodifiable([
      LdTypeaheadQualifier(
        id: 'is',
        label: 'Type',
        description: 'Issue or pull request',
        icon: Icon(LucideIcons.circle),
        valueSuggestions: const [
          LdTypeaheadSuggestion(title: 'Issue', value: 'issue'),
          LdTypeaheadSuggestion(title: 'Pull request', value: 'pr'),
        ],
      ),
      LdTypeaheadQualifier(
        id: 'state',
        label: 'State',
        description: 'Open or closed',
        icon: Icon(LucideIcons.flag),
        valueSuggestions: const [
          LdTypeaheadSuggestion(title: 'Open', value: 'open'),
          LdTypeaheadSuggestion(title: 'Closed', value: 'closed'),
        ],
      ),
      LdTypeaheadQualifier(
        id: 'label',
        label: 'Label',
        description: 'Issue label',
        icon: Icon(LucideIcons.tag),
        hint: 'Labels load asynchronously',
        asyncValueSuggestions: loadLabelSuggestions,
      ),
    ]);
  }

  /// Local issues evaluated by [filter].
  final List<Issue> issues;

  /// Label names offered by [loadLabelSuggestions].
  final List<String> availableLabels;

  /// Artificial delay before [loadLabelSuggestions] resolves.
  final Duration labelLoadDelay;

  /// Qualifiers registered for parsing and Typeahead completion.
  late final List<LdTypeaheadQualifier> qualifiers;

  /// Parses [text] using this fixture's Qualifiers.
  LdQuery parse(String text) => LdQuery.parse(text, qualifiers: qualifiers);

  /// Parses and evaluates [text] against [issues].
  List<Issue> evaluate(String text) => filter(parse(text));

  /// Evaluates [query] Token by Token against [issues].
  ///
  /// Tokens are combined with implicit AND. Free text matches the issue
  /// number, title, body, type, state, or labels. Negated Tokens invert their
  /// match and quoted Qualifier Values are already unquoted by the parser.
  List<Issue> filter(LdQuery query) {
    return issues
        .where(
          (issue) => query.tokens.every(
            (token) => _matchesToken(issue, token),
          ),
        )
        .toList(growable: false);
  }

  /// Async `label:` Value source that receives the typed fragment.
  ///
  /// The source owns matching: it returns only Labels containing [fragment].
  Future<List<LdTypeaheadSuggestion>> loadLabelSuggestions(
    String fragment,
  ) async {
    if (labelLoadDelay > Duration.zero) {
      await Future<void>.delayed(labelLoadDelay);
    }
    final needle = fragment.trim().toLowerCase();
    return [
      for (final label in availableLabels)
        if (needle.isEmpty || label.toLowerCase().contains(needle))
          LdTypeaheadSuggestion(
            title: label,
            value: label,
            filterText: label,
          ),
    ];
  }

  bool _matchesToken(Issue issue, LdQueryToken token) {
    final matched = switch (token.kind) {
      LdQueryTokenKind.freeText => _matchesFreeText(issue, token),
      LdQueryTokenKind.triggerMention => false,
      LdQueryTokenKind.qualifier => _matchesQualifier(issue, token),
    };
    return token.isNegated ? !matched : matched;
  }

  bool _matchesFreeText(Issue issue, LdQueryToken token) {
    var raw = token.raw;
    if (token.isNegated && raw.startsWith('-')) {
      raw = raw.substring(1);
    }
    if (raw.length >= 2 && raw.startsWith('"') && raw.endsWith('"')) {
      raw = raw.substring(1, raw.length - 1);
    }
    final term = raw.trim().toLowerCase();
    if (term.isEmpty) return true;
    final haystack = [
      issue.number.toString(),
      issue.title,
      issue.body,
      issue.type,
      issue.state,
      ...issue.labels,
    ].join(' ').toLowerCase();
    return haystack.contains(term);
  }

  bool _matchesQualifier(Issue issue, LdQueryToken token) {
    final rawValue = (token.rawValue ?? '').trim().toLowerCase();
    return switch (token.qualifierId) {
      'is' => switch (rawValue) {
        'issue' => !issue.isPullRequest,
        'pr' || 'pull-request' || 'pull_request' => issue.isPullRequest,
        _ => false,
      },
      'state' => switch (rawValue) {
        'open' => !issue.isClosed,
        'closed' => issue.isClosed,
        _ => false,
      },
      'label' => issue.labels.any(
        (label) => label.toLowerCase() == rawValue,
      ),
      _ => false,
    };
  }
}
