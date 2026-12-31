import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid/router.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

import 'package:liquid_flutter_emd_theme/liquid_flutter_emd_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

class MainNavigationDrawer extends StatefulWidget {
  final bool persistent;
  const MainNavigationDrawer({super.key, this.persistent = false});

  @override
  State<MainNavigationDrawer> createState() => _MainNavigationDrawerState();
}

enum ComponentCategory { layout, formElements, feedback, interaction, dataDisplay }

class _Component {
  final String title;
  final String route;
  final IconData icon;
  final ComponentCategory category;

  const _Component(this.title, this.route, this.icon, this.category);
}

const components = [
  // Layout
  _Component("Bento Gallery", "/components/bento-gallery", LucideIcons.grid3x3, ComponentCategory.layout),
  _Component("Accordion", "/components/accordion", LucideIcons.listCollapse, ComponentCategory.layout),
  _Component("Autospace", "/components/autospace", LucideIcons.alignVerticalDistributeCenter, ComponentCategory.layout),
  _Component("Card", "/components/card", LucideIcons.square, ComponentCategory.layout),
  _Component("Divider", "/components/divider", LucideIcons.minus, ComponentCategory.layout),
  _Component("Drawer", "/components/drawer", LucideIcons.menu, ComponentCategory.layout),
  _Component("Multi Panel Layout", "/components/multi-panel-layout", LucideIcons.panelTop, ComponentCategory.layout),
  _Component("AppBar", "/components/appbar", LucideIcons.layoutDashboard, ComponentCategory.layout),
  _Component("Spring", "/components/spring", LucideIcons.shell, ComponentCategory.layout),
  _Component("List Item", "/components/list-item", LucideIcons.listTree, ComponentCategory.layout),
  _Component("List", "/components/list", LucideIcons.list, ComponentCategory.layout),
  _Component("Selectable List", "/components/selectable-list", LucideIcons.listCheck, ComponentCategory.layout),

  // Form Elements
  _Component("Checkbox", "/components/checkbox", LucideIcons.circleCheck, ComponentCategory.formElements),
  _Component("Choose", "/components/choose", LucideIcons.textSelect, ComponentCategory.formElements),
  _Component("Emoji Picker", "/components/emoji-picker", LucideIcons.smile, ComponentCategory.formElements),
  _Component(
    "Attachment Picker",
    "/components/attachment-picker",
    LucideIcons.paperclip,
    ComponentCategory.formElements,
  ),
  _Component("Date/Time Picker", "/components/date-time-picker", LucideIcons.calendar, ComponentCategory.formElements),
  _Component("Recurrence Picker", "/components/recurrence-picker", LucideIcons.repeat, ComponentCategory.formElements),
  _Component("Input", "/components/input", LucideIcons.textCursorInput, ComponentCategory.formElements),
  _Component("Input Group", "/components/input-group", LucideIcons.unfoldHorizontal, ComponentCategory.formElements),
  _Component("Typeahead", "/components/typeahead", LucideIcons.atSign, ComponentCategory.formElements),
  _Component("Radio", "/components/radio", LucideIcons.circle, ComponentCategory.formElements),
  _Component("Select", "/components/select", LucideIcons.arrowDown, ComponentCategory.formElements),
  _Component(
    "Slider (Confirmation)",
    "/components/slider",
    LucideIcons.gitCommitHorizontal,
    ComponentCategory.formElements,
  ),
  _Component(
    "Slider (Value)",
    "/components/value-slider",
    LucideIcons.slidersHorizontal,
    ComponentCategory.formElements,
  ),
  _Component("Markdown Editor", "/components/markdown-editor", LucideIcons.penLine, ComponentCategory.formElements),
  _Component("Submit", "/components/submit", LucideIcons.send, ComponentCategory.formElements),
  _Component("Switch", "/components/switch", LucideIcons.betweenHorizontalStart, ComponentCategory.formElements),
  _Component("Toggle", "/components/toggle", Icons.toggle_on, ComponentCategory.formElements),

  // Feedback & Indicators
  _Component("Badge", "/components/badge", LucideIcons.tag, ComponentCategory.feedback),
  _Component("Exception", "/components/exception", LucideIcons.circleAlert, ComponentCategory.feedback),
  _Component("Hint", "/components/hint", LucideIcons.info, ComponentCategory.feedback),
  _Component("Indicator", "/components/indicator", LucideIcons.circleAlert, ComponentCategory.feedback),
  _Component("Loader", "/components/loader", LucideIcons.loaderCircle, ComponentCategory.feedback),
  _Component("Notification", "/components/notification", LucideIcons.bell, ComponentCategory.feedback),
  _Component("Reveal", "/components/reveal", LucideIcons.eye, ComponentCategory.feedback),

  // Navigation & Interaction
  _Component("Metaball (Experiment)", "/experiments/metaball", LucideIcons.sparkles, ComponentCategory.interaction),
  _Component("Command Palette", "/components/command-palette", LucideIcons.command, ComponentCategory.interaction),
  _Component("Action Runner", "/components/action-runner", LucideIcons.tableOfContents, ComponentCategory.interaction),
  _Component("Breadcrumb", "/components/breadcrumb", LucideIcons.arrowRight, ComponentCategory.interaction),
  _Component("Button", "/components/button", LucideIcons.pointer, ComponentCategory.interaction),
  _Component("Context Menu", "/components/context-menu", LucideIcons.squareMousePointer, ComponentCategory.interaction),
  _Component("Conversation", "/components/conversation", LucideIcons.messagesSquare, ComponentCategory.interaction),
  _Component("Outgoing pipeline", "/components/outgoing-pipeline", LucideIcons.send, ComponentCategory.interaction),
  _Component("GenUI Catalog", "/components/genui-catalog", LucideIcons.layoutGrid, ComponentCategory.interaction),
  _Component("Modal", "/components/modal", LucideIcons.messageSquare, ComponentCategory.interaction),
  _Component("Orb", "/components/orb", LucideIcons.droplet, ComponentCategory.interaction),
  _Component("Speed Reader", "/components/speed-reader", LucideIcons.bookOpen, ComponentCategory.interaction),
  _Component("Tab Navigation", "/components/tab", LucideIcons.betweenVerticalEnd, ComponentCategory.interaction),
  _Component("Tab + PageView", "/components/tab-pageview", LucideIcons.panelsTopLeft, ComponentCategory.interaction),
  _Component("Tooltip", "/components/tooltip", LucideIcons.messageSquare, ComponentCategory.interaction),
  _Component("Navigation Rail", "/components/navigation-rail", LucideIcons.panelLeft, ComponentCategory.interaction),

  // Data Display
  _Component("Counter", "/components/counter", LucideIcons.hash, ComponentCategory.dataDisplay),
  _Component("Avatar", "/components/avatar", LucideIcons.user, ComponentCategory.dataDisplay),
  _Component("Icon", "/components/icon", LucideIcons.image, ComponentCategory.dataDisplay),
  _Component("Markdown", "/components/markdown", LucideIcons.fileText, ComponentCategory.dataDisplay),
  _Component("Table", "/components/table", LucideIcons.grid3x3, ComponentCategory.dataDisplay),
  _Component("Tag", "/components/tag", LucideIcons.tag, ComponentCategory.dataDisplay),
];

/// Identifies a route chosen from the main navigation command palette.
///
/// The wrapper keeps app-level navigation distinguishable from command
/// selections produced by page-specific scopes.
class MainNavigationDestination {
  const MainNavigationDestination(this.route);

  final String route;
}

IconData _categoryIcon(ComponentCategory category) => switch (category) {
  ComponentCategory.layout => LucideIcons.layoutDashboard,
  ComponentCategory.formElements => LucideIcons.textCursorInput,
  ComponentCategory.feedback => LucideIcons.bell,
  ComponentCategory.interaction => LucideIcons.pointer,
  ComponentCategory.dataDisplay => LucideIcons.grid3x3,
};

String _categoryTitle(ComponentCategory category) {
  switch (category) {
    case ComponentCategory.layout:
      return "Layout";
    case ComponentCategory.formElements:
      return "Form Elements";
    case ComponentCategory.feedback:
      return "Feedback & Indicators";
    case ComponentCategory.interaction:
      return "Navigation & Interaction";
    case ComponentCategory.dataDisplay:
      return "Data Display";
  }
}

/// Commands that navigate to the example app's top-level destinations.
LdCommandScope buildMainNavigationPaletteScope() {
  LdCommandItem destination(String id, String title, IconData icon) {
    return LdCommand(
      id: id,
      title: Text(title),
      leading: Icon(icon),
      invoke: (invocation) {
        invocation.close(MainNavigationDestination(id));
        return LdCommandDisposition.dismiss;
      },
    );
  }

  return LdCommandScope(
    id: 'main-navigation',
    title: 'Go to',
    searchHint: 'destinations',
    leading: const Icon(LucideIcons.compass),
    groups: [
      LdCommandGroup(
        id: 'home',
        title: 'Home',
        icon: LucideIcons.house,
        items: [destination('/', 'Home', LucideIcons.house)],
      ),
      for (final category in ComponentCategory.values)
        LdCommandGroup(
          id: category.name,
          title: _categoryTitle(category),
          icon: _categoryIcon(category),
          items: [
            for (final component in components.where((c) => c.category == category))
              destination(component.route, component.title, component.icon),
          ],
        ),
    ],
  );
}

class _MainNavigationDrawerState extends State<MainNavigationDrawer> {
  AppRouter? appRouter;

  final ScrollController _scrollController = ScrollController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
  }

  @override
  void initState() {
    appRouter = context.read<AppRouter>();

    appRouter?.router.routeInformationProvider.addListener(_routeChange);

    super.initState();
  }

  @override
  void dispose() {
    appRouter?.router.routeInformationProvider.removeListener(_routeChange);
    _scrollController.dispose();

    super.dispose();
  }

  void _routeChange() {
    if (mounted) {
      setState(() {});
    }
  }

  void _showPage(BuildContext context, String name) {
    final state = context.read<LdDrawerState>();
    if (!state.isSideBySide) {
      Navigator.of(context).maybePop();
    }

    context.read<AppRouter>().router.go(name);

    setState(() {});
  }

  Widget _renderComponent(BuildContext context, _Component component) {
    final isActive = GoRouterState.of(context).uri.path.startsWith(component.route);

    return LdDrawerItemSection(
      active: isActive,
      leading: Icon(component.icon),
      onPressed: () {
        _showPage(context, component.route);
      },
      child: Text(component.title),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LdScaffold(
      body: LdAppBar(
        debugName: "Drawer AppBar",
        title: SizedBox.shrink(),
        child: Builder(
          builder: (context) {
            return LdScaffoldBody(
              children: [
                LdDrawerItemSection(
                  active: GoRouterState.of(context).uri.path == "/",
                  leading: const Icon(LucideIcons.house),
                  onPressed: () => _showPage(context, "/"),
                  child: const Text("Home"),
                ),
                const LdSectionHeader("Demos"),
                LdDrawerItemSection(
                  active: GoRouterState.of(context).uri.path == "/chemical",
                  leading: const Icon(LdIcons.beaker),
                  onPressed: () => _showPage(context, "/chemical"),
                  child: const Text("Magic"),
                ),
                LdDrawerItemSection(
                  active: GoRouterState.of(context).uri.path.startsWith("/experiments/metaball"),
                  leading: const Icon(LucideIcons.sparkles),
                  onPressed: () => _showPage(context, "/experiments/metaball"),
                  child: const Text("Metaball"),
                ),
                LdDrawerItemSection(
                  active: GoRouterState.of(context).uri.path == "/log",
                  leading: const Icon(LucideIcons.logs),
                  onPressed: () => _showPage(context, "/log"),
                  child: const Text("Liquid Log"),
                ),
                LdDrawerItemSection(
                  leading: const Text("🐵"),
                  child: const Text("Monkey Demos"),
                  initiallyExpanded: true,
                  children: [
                    LdDrawerItemSection(
                      active: GoRouterState.of(context).uri.path.startsWith("/task-demo"),
                      leading: const Icon(LucideIcons.check),
                      onPressed: () => _showPage(context, "/task-demo/38"),
                      child: const Text("Task"),
                    ),
                    LdDrawerItemSection(
                      active: GoRouterState.of(context).uri.path.startsWith("/movie-demo"),
                      leading: const Icon(LucideIcons.film),
                      onPressed: () => _showPage(context, "/movie-demo"),
                      child: const Text("Movie"),
                    ),
                    LdDrawerItemSection(
                      active: GoRouterState.of(context).uri.path.startsWith("/projects"),
                      leading: const Icon(LucideIcons.folder),
                      onPressed: () => _showPage(context, "/projects"),
                      child: const Text("Projects"),
                    ),
                  ],
                ),

                const LdSectionHeader("Documentation"),
                LdDrawerItemSection(
                  active: GoRouterState.of(context).uri.path == "/theme",
                  leading: const Icon(LucideIcons.paintbrush),
                  onPressed: () => _showPage(context, "/theme"),
                  child: const Text("Theme"),
                ),
                LdDrawerItemSection(
                  active: GoRouterState.of(context).uri.path == "/layout",
                  leading: const Icon(LucideIcons.layoutDashboard),
                  onPressed: () => _showPage(context, "/layout"),
                  child: const Text("Layout"),
                ),
                LdDrawerItemSection(
                  active: GoRouterState.of(context).uri.path == "/radius",
                  leading: const Icon(LucideIcons.radius),
                  onPressed: () => _showPage(context, "/radius"),
                  child: const Text("Border Radius"),
                ),
                LdDrawerItemSection(
                  active: GoRouterState.of(context).uri.path == "/typography",
                  leading: const Icon(LucideIcons.textSelect),
                  onPressed: () => _showPage(context, "/typography"),
                  child: const Text("Typography"),
                ),
                LdDrawerItemSection(
                  active: GoRouterState.of(context).uri.path == "/material",
                  leading: const Icon(LucideIcons.sprayCan),
                  onPressed: () => _showPage(context, "/material"),
                  child: const Text("Material"),
                ),
                const LdSectionHeader("Patterns"),
                LdDrawerItemSection(
                  onPressed: () => _showPage(context, "/patterns/monkey"),
                  active: GoRouterState.of(context).uri.path.startsWith("/patterns/monkey"),
                  leading: Text("🐵"),
                  child: const Text("Monkey"),
                  children: [
                    LdDrawerItemSection(
                      active: GoRouterState.of(context).uri.path == ("/patterns/monkey"),
                      onPressed: () => _showPage(context, "/patterns/monkey"),
                      child: const Text("Overview"),
                    ),
                    LdDrawerItemSection(
                      active: GoRouterState.of(context).uri.path == ("/patterns/monkey/repository"),
                      onPressed: () => _showPage(context, "/patterns/monkey/repository"),
                      child: const Text("Data Model"),
                    ),
                    LdDrawerItemSection(
                      active: GoRouterState.of(context).uri.path == ("/patterns/monkey/pattern"),
                      onPressed: () => _showPage(context, "/patterns/monkey/pattern"),
                      child: const Text("Pattern Configuration"),
                    ),
                    LdDrawerItemSection(
                      active: GoRouterState.of(context).uri.path == ("/patterns/monkey/actions"),
                      onPressed: () => _showPage(context, "/patterns/monkey/actions"),
                      child: const Text("Actions"),
                    ),
                    LdDrawerItemSection(
                      active: GoRouterState.of(context).uri.path == ("/patterns/monkey/sorting-filtering"),
                      onPressed: () => _showPage(context, "/patterns/monkey/sorting-filtering"),
                      child: const Text("Sorting & Filtering"),
                    ),
                    LdDrawerItemSection(
                      active: GoRouterState.of(context).uri.path == ("/patterns/monkey/backend"),
                      onPressed: () => _showPage(context, "/patterns/monkey/backend"),
                      child: const Text("Backend API"),
                    ),
                  ],
                ),

                for (var category in ComponentCategory.values) ...[
                  LdSectionHeader(_categoryTitle(category)),
                  for (var component in components.where((e) => e.category == category))
                    _renderComponent(context, component),
                ],

                LdDrawerItemSection(
                  onPressed: () => launchUrl(Uri.parse("https://emd.design/imprint")),
                  trailing: const Icon(LucideIcons.externalLink),
                  child: const Text("Imprint"),
                ),
                LdDrawerItemSection(
                  onPressed: () => launchUrl(Uri.parse("https://emd.design/privacy")),
                  trailing: const Icon(LucideIcons.externalLink),
                  child: const Text("Privacy"),
                ),
                LdDrawerItemSection(
                  onPressed: () => launchUrl(Uri.parse("https://emd.design/terms")),
                  trailing: const Icon(LucideIcons.externalLink),
                  child: const Text("Terms of use"),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
