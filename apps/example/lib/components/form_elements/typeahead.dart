import 'package:material_ui/material_ui.dart';
import 'package:liquid/components/component_page.dart';
import 'package:liquid/components/component_well/component_well.dart';
import 'package:liquid/demos/typeahead/issue_filter_demo.dart';
import 'package:liquid/demos/typeahead/markdown_mention_demo.dart';
import 'package:liquid/demos/typeahead/mention_demo.dart';
import 'package:liquid/demos/typeahead/mobile_keyboard_demo.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

class TypeaheadDemo extends StatelessWidget {
  const TypeaheadDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return ComponentPage(
      path: "lib/components/form_elements/typeahead.dart",
      title: "LdTypeahead",
      category: "Form Elements",
      apiComponents: const [
        "LdTypeahead",
        "LdQueryEditingController",
        "LdQuery",
        "LdQueryToken",
        "LdQueryTokenKind",
        "LdTypeaheadQualifier",
        "LdTypeaheadTrigger",
        "LdTypeaheadSuggestion",
        "LdTypeaheadSuggestionGroup",
        "LdTypeaheadAnchor",
      ],
      demo: LdAutoSpace(
        children: [
          ComponentWell(
            title: LdText.hs("GitHub-style issue filter"),
            description: const LdText(
              "Compose qualifiers such as is:issue state:open label:\"good first issue\" "
              "with static and async Values. The canonical query can be copied, shared, "
              "and re-parsed while matching issues update live.",
            ),
            child: const IssueFilterDemo(embedded: true),
          ),
          ComponentWell(
            title: LdText.hs("Inline @ mentions"),
            description: const LdText(
              "Type @ in a plain field to open a caret-anchored menu with grouped rich "
              "Suggestions. Accepting a mention inserts its formatted @handle and keeps "
              "the text canonical.",
            ),
            child: const MentionDemo(embedded: true),
          ),
          ComponentWell(
            title: LdText.hs("Markdown @ mentions"),
            description: const LdText(
              "Enable Triggers in LdMarkdownEditor to complete @mentions with rich grouped "
              "rows while the Markdown source stays plain text and accepted mentions render "
              "as inline chips.",
            ),
            child: const MarkdownMentionDemo(embedded: true),
          ),
          ComponentWell(
            title: LdText.hs("Mobile keyboard suggestion card"),
            description: const LdText(
              "On mobile, typing @ shows a compact scrollable Suggestion card above the soft "
              "keyboard with an optional hint header and full keyboard navigation.",
            ),
            child: const MobileKeyboardDemo(embedded: true),
          ),
        ],
      ),
    );
  }
}
