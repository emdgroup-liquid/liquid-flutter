import 'package:collection/collection.dart';
import 'package:material_ui/material_ui.dart';
import 'package:liquid/code_block.dart';
import 'package:liquid/color_selector.dart';
import 'package:liquid/components/component_page.dart';
import 'package:liquid/components/layout/components_accordion.dart';
import 'package:liquid/demos/ld_color_swatches.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_emd_theme/liquid_flutter_emd_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ThemeDemo extends StatefulWidget {
  const ThemeDemo({super.key});

  @override
  State<ThemeDemo> createState() => _ThemeDemoState();
}

class _ThemeDemoState extends State<ThemeDemo> {
  late LdColor e;

  @override
  void initState() {
    super.initState();
    e = LdTheme.of(context).palette.neutral;
  }

  Color? _selectedShade;

  final colorNames = {
    shadSky: "shadSky",
    shadAmber: "shadAmber",
    shadGreen: "shadGreen",
    shadRed: "shadRed",
    richRed: "richRed",
    richGreen: "richGreen",
    richBlue: "richBlue",
    vibrantYellow: "vibrantYellow",
    vibrantCyan: "vibrantCyan",
    vibrantMagenta: "vibrantMagenta",
  };

  @override
  Widget build(BuildContext context) {
    return ComponentPage(
      path: "lib/demos/theme.dart",
      title: "Theme & Colors",
      apiComponents: const ["LdTheme", "LdThemeProvider", "LdColorNames", "LdReactiveColorBundle", "LdReactiveColor"],
      demo: LdAutoSpace(
        children: [
          LdBundle(
            children: [
              LdText.hs("LdTheme"),
              LdText.p(
                "Some more underlying contexts are explained below. For simple usage you can use the LdTheme to handle most of the coloring for you.",
              ),
              ComponentsAccordion(components: {"LdTheme"}),
            ],
          ),
          LdBundle(
            children: [
              LdText.hs("Color names"),
              LdText.p("Liquid comes with several predefined colors from the popular ShadCN color palette."),
              LdText.p(
                "For each color there are different shades available. There is a center color (which is  main shade) for each brightness (dark and light).",
              ),
              LdCard(
                child: LdAutoSpace(
                  children: [
                    ColorSelctor(
                      active: e,
                      colors: const {
                        "shadSky": shadSky,
                        "shadAmber": shadAmber,
                        "shadGreen": shadGreen,
                        "shadRed": shadRed,
                      },
                      onChanged: (v) {
                        setState(() {
                          e = v;
                          _selectedShade = null;
                        });
                      },
                    ),
                    const LdDivider(),
                    LdText.p("EMD Brand Colors (liquid_flutter_emd_theme package (see notes on license))"),
                    ColorSelctor(
                      active: e,
                      colors: const {
                        "richRed": richRed,
                        "richGreen": richGreen,
                        "richBlue": richBlue,
                        "vibrantYellow": vibrantYellow,
                        "vibrantCyan": vibrantCyan,
                        "vibrantMagenta": vibrantMagenta,
                      },
                      onChanged: (v) {
                        setState(() {
                          e = v;
                          _selectedShade = null;
                        });
                      },
                    ),
                    const LdDivider(),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 100,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                SizedBox(height: 32, child: Center(child: LdText.l("Dark center"))),
                                LdDivider(),
                                SizedBox(height: 53, child: Center(child: LdText.l("Shades"))),
                                LdDivider(),
                                SizedBox(height: 32, child: Center(child: LdText.l("Light center"))),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              LdSpring(
                                position: e.shades.indexOf(e.center(true)) * 33,
                                builder: (context, state, child) => Transform.translate(
                                  offset: Offset(state.position, 0),
                                  child: const SizedBox(height: 32, child: Icon(LucideIcons.arrowDown)),
                                ),
                              ),
                              _buildShades(),
                              LdSpring(
                                position: e.shades.indexOf(e.center(false)) * 33,
                                builder: (context, state, child) => Transform.translate(
                                  offset: Offset(state.position, 0),
                                  child: const SizedBox(height: 32, child: Icon(LucideIcons.arrowUp)),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (_selectedShade != null)
                      LdAutoSpace(
                        children: [
                          LdText.hs("Selected shade: ${e.shades.indexOf(_selectedShade!)}"),
                          CodeBlock(
                            code:
                                "final absoluteColor = ${colorNames[e]}.shades[${e.shades.indexOf(_selectedShade!)}];",
                          ),
                          LdText.hs("Relative colors:"),
                          LdText.p("Use the relative methods to get colors depending on the brightness."),
                          const LdHint(
                            type: LdHintType.warning,
                            child: Text(
                              "To not oversaturate the dark theme it is recommended to use center offsets where possible.",
                            ),
                          ),
                          CodeBlock(
                            code:
                                "final isDark = false;\n"
                                "final relativeShade = ${colorNames[e]}.relative(isDark,${e.shades.indexOf(_selectedShade!)});\n"
                                "final relativeCenterShade = ${colorNames[e]}.relativeFromCenter(isDark,${e.shades.indexOf(_selectedShade!) - e.shades.indexOf(e.center(false))});",
                          ),
                          CodeBlock(
                            code:
                                "final isDark = true;\n"
                                "final relativeShade = ${colorNames[e]}.relative(isDark,${e.shades.length - 1 - e.shades.indexOf(_selectedShade!)});\n"
                                "final relativeCenterShade = ${colorNames[e]}.relativeFromCenter(isDark,${e.shades.indexOf(_selectedShade!) - e.shades.indexOf(e.center(true))});",
                          ),
                        ],
                      )
                    else
                      const LdHint(type: LdHintType.info, child: LdText("Select a shade to view more information.")),
                  ],
                ),
              ),
              LdColorSwatches(color: e),
            ],
          ),
          LdBundle(
            children: [
              LdText.h("Reactive values"),
              LdText.p(
                "For common interaction patterns, you can use the "
                "reactive values for each color.",
              ),
              CodeBlock(
                code: """
                final theme = LdTheme.of(context);
                
                theme.primary.idle(theme.isDark);
                theme.primary.hover(theme.isDark);
                theme.primary.active(theme.isDark);
                theme.primary.focus(theme.isDark);
              """,
              ),
            ],
          ),
          LdBundle(
            children: [
              LdText.h("Global Configuration Flags"),
              LdText.p(
                "Liquid provides several global configuration flags that can be used to customize the behavior of the framework.",
              ),
              CodeBlock(
                code: """
                /// This variable defines whether TextStyle should use the `liquid_flutter`
                /// package prefix when defining the font family.
                ///
                /// If a font is defined in a package, this will be prefixed with
                /// 'packages/package_name/' (e.g. 'packages/cool_fonts/Roboto'). The
                /// prefixing is done by the constructor when the `package` argument is
                /// provided.
                ///
                /// This is particularly useful when:
                /// - You're using a package that provides custom fonts
                /// - You're creating a package that includes custom fonts
                /// - You want to keep your fonts organized in separate packages
                ///
                /// Defaults to true
                var ldIncludeFontPackage = true;
                
                /// This flag is used to disable animations in the library.
                /// This is useful for golden tests, as animations can cause flakiness
                /// and take time until they complete and the screen or widget is stable.
                ///
                /// Defaults to false
                var ldDisableAnimations = false;
                
                /// Whether LiquidFlutter should print debug messages.
                ///
                /// Defaults to [kDebugMode]
                var ldPrintDebugMessages = kDebugMode;
              """,
                expanded: true,
              ),
              LdHint(
                type: LdHintType.info,
                child: LdText(
                  "These flags should be set early in your application's lifecycle, ideally before any widgets are built.",
                ),
              ),
              LdText.p("Example usage in your main.dart file:"),
              CodeBlock(
                code: """
                // Import the liquid_flutter package
                import 'package:liquid_flutter/liquid_flutter.dart';
                
                void main() {
                  // Configure global flags
                  ldIncludeFontPackage = false;
                  ldDisableAnimations = false;
                  ldPrintDebugMessages = true; 
                  
                  runApp(MyApp());
                }
              """,
              ),
            ],
          ),
          LdBundle(
            children: [
              LdText.h("Tooltip timings"),
              LdText.p(
                "`LdTooltip` makes the first tooltip wait for `tooltipInitialDelay`. "
                "Once a tooltip has been shown, neighbouring tooltips appear after "
                "`tooltipWarmDelay` until `tooltipWarmWindow` has passed since the last "
                "tooltip was dismissed.",
              ),
              const _TooltipTimingControls(),
              ComponentsAccordion(components: {"LdTooltip"}),
            ],
          ),
          LdBundle(
            children: [
              LdText.h("Building interactive components"),
              LdText.p(
                "To build custom interactive components, you can use the `LdTouchableSurface`. This handles the different states of the component and will automatically change the color based on the theme.",
              ),
              ComponentsAccordion(components: {"LdTouchableSurface"}),
              CodeBlock(
                code: """
                  LdTouchableSurface(
                    onTap: () {
                      // Called when the user taps the surface
                    },
                    // Use the reactive primary color from  the theme.
                    color: LdTheme.of(context).primary,
                    // Builder for your custom component
                    builder: (context, colors, status) => Container(
                        padding: LdTheme.of(context).pad(),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: theme.radius(LdSize.m),
                        ),
                        child: Center(
                          child: Text(
                            "Hello World",
                            // Apply the text color from the color bundle
                            style: TextStyle(color: colors.text, height: 1),
                          ),
                    ))
                  );
                """,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Row _buildShades() {
    final theme = LdTheme.of(context, listen: true);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ...e.shades.mapIndexed(
          (index, shade) => SizedBox(
            width: 32,
            child: Column(
              children: [
                const LdDivider(),
                SizedBox(
                  height: 53,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      LdTooltip(
                        message: "${shade.toString()} \n",
                        child: LdTouchableSurface(
                          active: _selectedShade == shade,

                          onPressed: () {
                            setState(() {
                              _selectedShade = shade;
                            });
                          },
                          builder: (context, status, _) => Container(
                            height: 32,
                            width: 32,
                            decoration: BoxDecoration(
                              color: shade,
                              border: Border.all(color: status.active ? theme.absolute : theme.border, width: 2),
                            ),
                            child: Center(
                              child: Text(
                                "A",
                                style: TextStyle(
                                  color: e.contrastingText(shade, isDark: theme.isDark, background: theme.background),
                                  height: 1,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [SizedBox(height: 32, width: 32)]),
                const LdDivider(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Selectors for the three tooltip timing knobs on [LdTheme].
///
/// Changing a value updates the shared theme at runtime, so the next hover
/// uses the new timing without a restart.
class _TooltipTimingControls extends StatelessWidget {
  const _TooltipTimingControls();

  static const List<Duration> _durations = [
    Duration.zero,
    Duration(milliseconds: 100),
    Duration(milliseconds: 250),
    Duration(milliseconds: 500),
    Duration(seconds: 1),
    Duration(seconds: 2),
  ];

  static const List<String> _labels = ["Hover me", "And me", "Me too"];

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);

    Widget selector({
      required String label,
      required Duration value,
      required ValueChanged<Duration> onChanged,
    }) {
      return LdSelect<Duration>(
        label: label,
        value: value,
        items: [
          for (final duration in _durations)
            LdSelectItem<Duration>(
              value: duration,
              child: Text("${duration.inMilliseconds} ms"),
            ),
        ],
        onChanged: onChanged,
      );
    }

    return LdAutoSpace(
      children: [
        selector(
          label: "Initial delay (cold)",
          value: theme.tooltipInitialDelay,
          onChanged: (value) => theme.tooltipInitialDelay = value,
        ),
        selector(
          label: "Warm delay",
          value: theme.tooltipWarmDelay,
          onChanged: (value) => theme.tooltipWarmDelay = value,
        ),
        selector(
          label: "Warm window",
          value: theme.tooltipWarmWindow,
          onChanged: (value) => theme.tooltipWarmWindow = value,
        ),
        const LdDivider(),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final label in _labels)
              LdTooltip(
                message: label,
                child: LdButton.outline(
                  onPressed: () {},
                  child: Text(label),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
