import 'package:material_ui/material_ui.dart';
import 'package:liquid/code_block.dart';
import 'package:liquid/components/component_page.dart';
import 'package:liquid/components/layout/components_accordion.dart';
import 'package:liquid/demos/spacing_padding_documentation.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_md/liquid_flutter_md.dart';

class LayoutDocumentation extends StatelessWidget {
  const LayoutDocumentation({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return ComponentPage(
        path: "lib/demos/layout_documentation.dart",
        apiComponents: [
          "LdAutoSpace",
          "LdSpacer",
          "LdContainer",
        ],
        title: "Layout & Tokens",
        demo: LdAutoSpace(children: [
          LdBundle(
            children: [
              LdText.p(
                  "To create consistent layouts, Liquid provides a set of predefined components."),
              LdText.hs("🦄 LdAutoSpace"),
              ComponentsAccordion(components: {"LdAutoSpace", "LdBundle"}),
              LdMarkdown(
                data:
                    "`LdAutoSpace` is a widget that can be used to create consistent spacing between its children. It will automatically space its children based on the theme's spacing values and the type of children",
              ),
              CodeBlock(code: """
                    LdAutoSpace(
                      children: [
                        LdText.hm("Hello World"),
                        LdText.p("This is a paragraph"),
                        LdBundle(
                          children: [
                            LdText.p("This is a bundle"),
                            LdText.p("It will auto space its children and create more space around itself"),
                          ],
                        )
                      ],
                    );
                  """),
            ],
          ),
          LdBundle(
            children: [
              LdText.hs("🖥️ LdContainer"),
              ComponentsAccordion(components: {"LdContainer"}),
              LdMarkdown(
                  data:
                      "`LdContainer` is a widget that centers content on large screens (like this page if you're on a desktop). It centers content within a comfortable reading width of 768 by default (configurable using the `maxWidth` parameter or `LdSizingConfig.containerMaxWidth`)."),
            ],
          ),
          SpacingPaddingDocumentation(),
        ]));
  }
}
