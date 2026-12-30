import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

/// Builds an inline chip for [token] in an [LdQueryEditingController].
///
/// Return `null` to keep the default styled text span for that Token.
typedef LdQueryChipBuilder = WidgetSpan? Function(
  BuildContext context,
  LdQueryToken token,
);

/// A [TextEditingController] that parses and highlights a Typeahead Query.
///
/// The controller's [text] stays the canonical, flat, copy/paste-safe Query.
/// [buildTextSpan] renders Tokens using existing theme roles and, when
/// [chipBuilder] is supplied, can replace Tokens with inline chips while
/// preserving the flat-text invariant that the emitted span tree has the same
/// character length as [text].
class LdQueryEditingController extends TextEditingController {
  LdQueryEditingController({
    super.text,
    List<LdTypeaheadQualifier> qualifiers = const [],
    List<LdTypeaheadTrigger> triggers = const [],
    this.chipBuilder,
  }) : _qualifiers = List.unmodifiable(qualifiers),
       _triggers = List.unmodifiable(triggers);

  List<LdTypeaheadQualifier> _qualifiers;
  List<LdTypeaheadTrigger> _triggers;

  /// Qualifiers used to parse [query] and highlight Qualifier Tokens.
  List<LdTypeaheadQualifier> get qualifiers => _qualifiers;

  set qualifiers(List<LdTypeaheadQualifier> value) {
    final next = List<LdTypeaheadQualifier>.unmodifiable(value);
    if (_sameQualifiers(_qualifiers, next)) return;
    _qualifiers = next;
    notifyListeners();
  }

  /// Triggers used to parse [query] and highlight Trigger mention Tokens.
  List<LdTypeaheadTrigger> get triggers => _triggers;

  set triggers(List<LdTypeaheadTrigger> value) {
    final next = List<LdTypeaheadTrigger>.unmodifiable(value);
    if (_sameTriggers(_triggers, next)) return;
    _triggers = next;
    notifyListeners();
  }

  /// Optional opt-in hook that renders a Token as an inline chip.
  LdQueryChipBuilder? chipBuilder;

  /// The Query parsed from the current canonical [text].
  LdQuery get query => LdQuery.parse(
    text,
    qualifiers: qualifiers,
    triggers: triggers,
  );

  static const TextStyle _hiddenTextStyle = TextStyle(
    fontSize: 0.001,
    height: 0.001,
    letterSpacing: 0,
    wordSpacing: 0,
    color: Color(0x00000000),
  );

  static bool _sameQualifiers(
    List<LdTypeaheadQualifier> a,
    List<LdTypeaheadQualifier> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final left = a[i];
      final right = b[i];
      if (identical(left, right)) continue;
      if (left.id != right.id) return false;
      if (left.valueParser != right.valueParser) return false;
      if (left.valueFormatter != right.valueFormatter) return false;
      if (left.label != right.label) return false;
      if (left.description != right.description) return false;
      if (left.icon != right.icon) return false;
      if (left.hint != right.hint) return false;
      if (left.multiple != right.multiple) return false;
      if (left.asyncValueSuggestions != right.asyncValueSuggestions) {
        return false;
      }
      if (left.aliases.length != right.aliases.length) return false;
      for (var j = 0; j < left.aliases.length; j++) {
        if (left.aliases[j] != right.aliases[j]) return false;
      }
      if (!_sameSuggestions(
        left.valueSuggestions,
        right.valueSuggestions,
      )) {
        return false;
      }
    }
    return true;
  }

  static bool _sameTriggers(
    List<LdTypeaheadTrigger> a,
    List<LdTypeaheadTrigger> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final left = a[i];
      final right = b[i];
      if (identical(left, right)) continue;
      if (left.constraint != right.constraint) return false;
      if (left.formatter != right.formatter) return false;
      if (left.asyncSuggestionGroups != right.asyncSuggestionGroups) {
        return false;
      }
      if (left.characters.length != right.characters.length) return false;
      for (var j = 0; j < left.characters.length; j++) {
        if (left.characters[j] != right.characters[j]) return false;
      }
      if (!_sameGroups(
        left.suggestionGroups,
        right.suggestionGroups,
      )) {
        return false;
      }
    }
    return true;
  }

  static bool _sameGroups(
    List<LdTypeaheadSuggestionGroup> a,
    List<LdTypeaheadSuggestionGroup> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final left = a[i];
      final right = b[i];
      if (identical(left, right)) continue;
      if (left.title != right.title ||
          left.hint != right.hint ||
          !_sameSuggestions(left.suggestions, right.suggestions)) {
        return false;
      }
    }
    return true;
  }

  static bool _sameSuggestions(
    List<LdTypeaheadSuggestion> a,
    List<LdTypeaheadSuggestion> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final left = a[i];
      final right = b[i];
      if (identical(left, right)) continue;
      if (left.title != right.title ||
          left.subtitle != right.subtitle ||
          left.leading != right.leading ||
          left.trailing != right.trailing ||
          left.value != right.value ||
          left.filterText != right.filterText ||
          left.rowBuilder != right.rowBuilder) {
        return false;
      }
    }
    return true;
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    if (withComposing && value.isComposingRangeValid) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }

    final source = text;
    if (source.isEmpty) {
      return TextSpan(style: style, text: '');
    }

    final theme = LdTheme.of(context);
    final baseStyle = style ?? const TextStyle();
    final parsedQuery = LdQuery.parse(
      source,
      qualifiers: qualifiers,
      triggers: triggers,
    );
    final spans = <InlineSpan>[];

    var cursor = 0;
    for (final token in parsedQuery.tokens) {
      if (token.start > cursor) {
        spans.add(
          TextSpan(
            text: source.substring(cursor, token.start),
            style: baseStyle,
          ),
        );
      }

      final chip = chipBuilder?.call(context, token);
      if (chip != null) {
        spans.add(chip);
        if (token.raw.length > 1) {
          spans.add(
            TextSpan(
              text: token.raw.substring(1),
              style: _hiddenTextStyle,
            ),
          );
        }
      } else {
        _appendTokenSpans(spans, token, baseStyle, theme);
      }
      cursor = token.end;
    }

    if (cursor < source.length) {
      spans.add(
        TextSpan(
          text: source.substring(cursor),
          style: baseStyle,
        ),
      );
    }

    return TextSpan(style: style, children: spans);
  }

  void _appendTokenSpans(
    List<InlineSpan> spans,
    LdQueryToken token,
    TextStyle baseStyle,
    LdTheme theme,
  ) {
    var body = token.raw;
    if (token.isNegated && body.startsWith('-')) {
      spans.add(
        TextSpan(
          text: '-',
          style: baseStyle.copyWith(
            color: theme.errorColor,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
      body = body.substring(1);
    }

    final tokenStyle = switch (token.kind) {
      LdQueryTokenKind.freeText => baseStyle,
      LdQueryTokenKind.qualifier => baseStyle.copyWith(
          color: theme.primaryColor,
          fontWeight: FontWeight.w600,
        ),
      LdQueryTokenKind.triggerMention => baseStyle.copyWith(
          color: theme.secondaryColor,
          fontWeight: FontWeight.w500,
        ),
    };

    spans.add(TextSpan(text: body, style: tokenStyle));
  }
}
