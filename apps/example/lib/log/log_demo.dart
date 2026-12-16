import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_log/liquid_flutter_log.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Demonstrates the complete batteries-included Liquid Log setup.
///
/// The app root installs one `LiquidLogScope` and hands the same controller to
/// a `LiquidLogNavigatorObserver`. This screen exercises automatic component
/// events (button, select, input), custom logging, error capture, navigation,
/// and both the embedded and modal Log Console.
class LogDemo extends StatefulWidget {
  const LogDemo({super.key});

  @override
  State<LogDemo> createState() => _LogDemoState();
}

class _LogDemoState extends State<LogDemo> {
  static const List<LdSelectItem<String>> _sortItems = [
    LdSelectItem(value: 'ascending', child: Text('Ascending')),
    LdSelectItem(value: 'descending', child: Text('Descending')),
  ];

  String _sort = 'ascending';
  String _lastInput = '';

  @override
  Widget build(BuildContext context) {
    final controller = LiquidLogScope.of(context);
    final theme = LdTheme.of(context);

    return LdScaffold(
      body: LdAppBar(
        scrollBehavior: LdAppBarScrollBehavior.mobileOnly,
        borderMode: LdAppBarBorderMode.visible,
        addContainer: true,
        title: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Liquid Log'),
            LdBreadcrumb.fromStrings(['Diagnostics', 'Liquid Log']),
          ],
        ),
        child: LdScaffoldBody(
          addContainer: true,
          children: [
            LdText.h('Liquid Log'),
            LdText.p(
              'Liquid Log is installed once at the app root. Keyed Liquid '
              'components then emit structured Interaction Events without any '
              'per-component logging code. Every route transition is recorded '
              'by the navigator observer, and uncaught errors are chained into '
              'the same log.',
            ),
            LdSectionHeader('Automatic interactions'),
            Wrap(
              spacing: theme.paddingSize(size: LdSize.s),
              runSpacing: theme.paddingSize(size: LdSize.s),
              children: [
                LdButton(
                  key: const ValueKey('logDemoButton'),
                  eventKey: 'log-demo-button',
                  leading: const Icon(LucideIcons.pointer),
                  onPressed: () {},
                  child: const Text('Press a keyed button'),
                ),
                LdButton(
                  key: const ValueKey('logDemoNavigate'),
                  eventKey: 'log-demo-navigate',
                  mode: LdButtonMode.outline,
                  leading: const Icon(LucideIcons.arrowRight),
                  onPressed: () => context.go('/theme'),
                  child: const Text('Navigate to Theme'),
                ),
              ],
            ),
            LdSelect<String>(
              eventKey: 'log-demo-select',
              label: 'Sort order',
              value: _sort,
              items: _sortItems,
              onChanged: (value) {
                setState(() => _sort = value);
              },
            ),
            LdInput(
              eventKey: 'log-demo-input',
              hint: 'Type a value and press Enter',
              label: 'Committed input value',
              onSubmitted: (value) {
                setState(() => _lastInput = value);
              },
            ),
            if (_lastInput.isNotEmpty) LdMute(child: LdText.p('Last committed input: $_lastInput')),
            LdSectionHeader('Custom logging and errors'),
            Wrap(
              spacing: theme.paddingSize(size: LdSize.s),
              runSpacing: theme.paddingSize(size: LdSize.s),
              children: [
                LdButton(
                  key: const ValueKey('logDemoCustom'),
                  mode: LdButtonMode.outline,
                  leading: const Icon(LucideIcons.fileText),
                  onPressed: () {
                    controller
                        .logger('example.demo')
                        .info(
                          'Custom log entry from the example app',
                          category: 'demo',
                          attributes: const {'source': 'example'},
                        );
                  },
                  child: const Text('Log custom entry'),
                ),
                LdButton(
                  key: const ValueKey('logDemoCaughtError'),
                  mode: LdButtonMode.outline,
                  leading: const Icon(LucideIcons.circleAlert),
                  onPressed: () {
                    try {
                      throw StateError('Caught demo failure');
                    } on Object catch (error, stackTrace) {
                      controller
                          .logger('example.demo')
                          .error(
                            'Caught demo failure',
                            category: 'error',
                            action: 'thrown',
                            componentType: 'error',
                            error: error,
                            stackTrace: stackTrace,
                          );
                    }
                  },
                  child: const Text('Log caught error'),
                ),
                LdButton(
                  key: const ValueKey('logDemoUncaughtError'),
                  mode: LdButtonMode.outline,
                  leading: const Icon(LucideIcons.triangleAlert),
                  onPressed: () {
                    throw StateError('Uncaught demo failure');
                  },
                  child: const Text('Trigger uncaught error'),
                ),
              ],
            ),
            LdSectionHeader('Log Console'),
            LdText.p(
              'The console can be embedded in any debug or support screen, or '
              'opened modally. It filters by level, source, route, and '
              'component identity, shows structured details, and exports the '
              'currently filtered entries as JSON or plain text.',
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: LdButton(
                key: const ValueKey('logDemoOpenConsole'),
                leading: const Icon(LucideIcons.logs),
                onPressed: () => showLiquidLogConsole(context),
                child: const Text('Open the console in a modal'),
              ),
            ),
            // Deliberate fixed height: the demo embeds a live scrolling console
            // beside other page content, so it needs a bounded viewport instead
            // of growing with each entry.
            SizedBox(height: 480, child: LiquidLogConsole(key: const ValueKey('logDemoEmbeddedConsole'))),
          ],
        ),
      ),
    );
  }
}
