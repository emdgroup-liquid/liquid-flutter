import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_log/liquid_log.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../export/liquid_log_export.dart';
import '../export/liquid_log_exporter_stub.dart'
    if (dart.library.io) '../export/liquid_log_exporter_io.dart'
    if (dart.library.js_interop) '../export/liquid_log_exporter_web.dart';
import '../liquid_log_controller.dart';
import '../liquid_log_scope.dart';

/// An embeddable Liquid surface that displays captured log entries.
///
/// The console reads the entries of a [LiquidLogController] and shows message,
/// level, source, and timestamp for each entry. Errors are highlighted with
/// their error context. A filter bar narrows entries by level, text, source,
/// route, and component identity. Tapping an entry opens a structured detail
/// view. Use [showLiquidLogConsole] to present the same console modally.
///
/// The console is not an automatic overlay: place it in a debug or support
/// screen, or open it through [showLiquidLogConsole].
class LiquidLogConsole extends StatefulWidget {
  /// Creates a console.
  ///
  /// When [controller] is `null`, the console uses the controller of the
  /// nearest `LiquidLogScope`. [showStackTraces] controls whether stack traces
  /// are shown in entry rows and in the structured detail view. Stack traces
  /// are captured and shown in every build mode. [initialLevelFilter] hides
  /// entries below the given level; the level filter in the console chrome can
  /// change or clear it at runtime.
  ///
  /// [exporter] delivers the entries that currently match the filters and
  /// search, either as JSON or plain text. When `null`, a platform exporter
  /// shares a file on native platforms and downloads one on the web.
  const LiquidLogConsole({
    super.key,
    this.controller,
    this.showStackTraces = true,
    this.exporter,
    this.initialLevelFilter,
  });

  /// The controller to read from, or `null` to use the nearest
  /// `LiquidLogScope`.
  final LiquidLogController? controller;

  /// Whether stack traces are shown in entry rows and detail views.
  final bool showStackTraces;

  /// The exporter used when the user confirms an export.
  ///
  /// Defaults to a platform exporter that shares a file on native platforms
  /// and downloads one on the web. Supply a different exporter to route
  /// exports elsewhere or to fake delivery in tests.
  final LiquidLogExporter? exporter;

  /// Hides entries below this level when non-null.
  final LiquidLogLevel? initialLevelFilter;

  @override
  State<LiquidLogConsole> createState() => _LiquidLogConsoleState();
}

class _LiquidLogConsoleState extends State<LiquidLogConsole> {
  LiquidLogController? _controller;
  StreamSubscription<LiquidLogEntry>? _subscription;
  List<LiquidLogEntry> _entries = const [];

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  late LiquidLogExporter _exporter;

  LiquidLogLevel? _levelFilter;
  String? _sourceFilter;
  String? _routeFilter;
  String? _componentFilter;

  @override
  void initState() {
    super.initState();
    _exporter = widget.exporter ?? createLiquidLogExporter();
    _levelFilter = widget.initialLevelFilter;
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final explicit = widget.controller;
    if (explicit != null) {
      _bindController(explicit);
      return;
    }
    _bindController(LiquidLogScope.dependOn(context));
  }

  @override
  void didUpdateWidget(covariant LiquidLogConsole oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialLevelFilter != widget.initialLevelFilter) {
      _levelFilter = widget.initialLevelFilter;
    }
    if (!identical(oldWidget.exporter, widget.exporter)) {
      _exporter = widget.exporter ?? createLiquidLogExporter();
    }
    if (!identical(oldWidget.controller, widget.controller)) {
      _bindController(widget.controller ?? LiquidLogScope.dependOn(context));
    }
  }

  @override
  void dispose() {
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    _scrollController.dispose();
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  void _bindController(LiquidLogController controller) {
    if (identical(_controller, controller)) {
      return;
    }
    unawaited(_subscription?.cancel());
    _controller = controller;
    _entries = controller.entries;
    _subscription = controller.stream.listen(_onEntry);
  }

  void _onEntry(LiquidLogEntry entry) {
    if (!mounted) {
      return;
    }
    _refreshEntries();
  }

  void _onSearchChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  /// Applies live entry updates without moving the user's scroll position.
  void _refreshEntries() {
    final offset = _scrollController.hasClients
        ? _scrollController.offset
        : null;
    setState(() {
      _entries = _controller?.entries ?? const [];
    });
    if (offset == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) {
        return;
      }
      final position = _scrollController.position;
      final target = offset.clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if ((position.pixels - target).abs() > 0.5) {
        _scrollController.jumpTo(target);
      }
    });
  }

  List<String> _distinctValues(String? Function(LiquidLogEntry entry) select) {
    final values = <String>{};
    for (final entry in _entries) {
      final value = select(entry);
      if (value != null && value.isNotEmpty) {
        values.add(value);
      }
    }
    return values.toList()..sort();
  }

  String? _effectiveFilter(String? filter, List<String> options) {
    if (filter == null || !options.contains(filter)) {
      return null;
    }
    return filter;
  }

  bool _matchesSearch(LiquidLogEntry entry, String query) {
    bool matches(Object? candidate) {
      return candidate?.toString().toLowerCase().contains(query) ?? false;
    }

    if (matches(entry.message) ||
        matches(entry.source) ||
        matches(entry.route) ||
        matches(entry.componentType) ||
        matches(entry.componentId) ||
        matches(entry.category) ||
        matches(entry.action) ||
        matches(entry.value) ||
        matches(entry.errorString)) {
      return true;
    }
    return entry.attributes.values.any(matches);
  }

  List<LiquidLogEntry> _applyFilters({
    required String? sourceFilter,
    required String? routeFilter,
    required String? componentFilter,
  }) {
    final levelFilter = _levelFilter;
    final query = _searchController.text.trim().toLowerCase();

    return [
      for (final entry in _entries)
        if ((levelFilter == null || entry.level >= levelFilter) &&
            (sourceFilter == null || entry.source == sourceFilter) &&
            (routeFilter == null || entry.route == routeFilter) &&
            (componentFilter == null || entry.componentId == componentFilter) &&
            (query.isEmpty || _matchesSearch(entry, query)))
          entry,
    ];
  }

  Future<void> _confirmClear() async {
    final locale = LiquidLocalizations.of(context);
    final confirmed = await ldConfirmModal(
      context: context,
      title: Text(locale.logConsoleClearConfirmTitle),
      description: locale.logConsoleClearConfirmBody,
      indicatorType: LdIndicatorType.warning,
    );
    if (!mounted || confirmed != true) {
      return;
    }
    _controller?.clear();
    setState(() {
      _entries = _controller?.entries ?? const [];
    });
  }

  Future<void> _confirmExport(List<LiquidLogEntry> entries) async {
    final format = await LdModalRoute<LiquidLogExportFormat>(
      context: context,
      dialogSize: LdSize.s,
      pageBuilder: (context) => const _LiquidLogExportDialog(),
    ).show(context);
    if (!mounted || format == null) {
      return;
    }

    final request = LiquidLogExportRequest(
      entries: List.unmodifiable(entries),
      format: format,
      suggestedFileName: _liquidLogExportFileName(format, DateTime.now()),
    );
    try {
      await _exporter.export(request);
    } on Object catch (error, stackTrace) {
      if (!mounted) {
        return;
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'liquid_flutter_log',
          context: ErrorDescription('while exporting log entries'),
        ),
      );
    }
  }

  Future<void> _openDetails(LiquidLogEntry entry) async {
    await LdModalRoute<void>(
      context: context,
      dialogSize: LdSize.l,
      pageBuilder: (context) => _LiquidLogConsoleDetails(
        key: const ValueKey('liquidLogConsoleDetails'),
        entry: entry,
        showStackTraces: widget.showStackTraces,
      ),
    ).show(context);
  }

  @override
  Widget build(BuildContext context) {
    final locale = LiquidLocalizations.of(context);

    final sources = _distinctValues((entry) => entry.source);
    final routes = _distinctValues((entry) => entry.route);
    final components = _distinctValues((entry) => entry.componentId);

    final sourceFilter = _effectiveFilter(_sourceFilter, sources);
    final routeFilter = _effectiveFilter(_routeFilter, routes);
    final componentFilter = _effectiveFilter(_componentFilter, components);

    final entries = _applyFilters(
      sourceFilter: sourceFilter,
      routeFilter: routeFilter,
      componentFilter: componentFilter,
    );

    final Widget body;
    if (_entries.isEmpty) {
      body = LdScaffoldBodyCentered(
        child: _LiquidLogConsoleMessage(
          key: const ValueKey('liquidLogConsoleEmpty'),
          icon: LucideIcons.logs,
          title: locale.logConsoleEmptyTitle,
          body: locale.logConsoleEmptyBody,
        ),
      );
    } else {
      final Widget content;
      if (entries.isEmpty) {
        content = LdScaffoldBodyCentered(
          child: _LiquidLogConsoleMessage(
            key: const ValueKey('liquidLogConsoleFilteredEmpty'),
            icon: LucideIcons.listFilter,
            title: locale.logConsoleFilteredEmptyTitle,
            body: locale.logConsoleFilteredEmptyBody,
          ),
        );
      } else {
        content = LdScaffoldBody(
          key: const ValueKey('liquidLogConsoleList'),
          scrollController: _scrollController,
          itemCount: entries.length,
          itemBuilder: (context, index) => _LiquidLogConsoleEntry(
            key: ValueKey('liquidLogConsoleEntry.$index'),
            entry: entries[index],
            showStackTraces: widget.showStackTraces,
            onPressed: () => _openDetails(entries[index]),
          ),
        );
      }

      body = _LiquidLogConsolePinnedBody(
        header: _LiquidLogConsoleFilterBar(
          searchController: _searchController,
          levelFilter: _levelFilter,
          sourceFilter: sourceFilter,
          routeFilter: routeFilter,
          componentFilter: componentFilter,
          sources: sources,
          routes: routes,
          components: components,
          onLevelChanged: (level) => setState(() => _levelFilter = level),
          onSourceChanged: (source) => setState(() => _sourceFilter = source),
          onRouteChanged: (route) => setState(() => _routeFilter = route),
          onComponentChanged: (component) =>
              setState(() => _componentFilter = component),
        ),
        child: content,
      );
    }

    return LdScaffold(
      key: const ValueKey('liquidLogConsole'),
      body: LdAppBar.top(
        title: Text(locale.logConsoleTitle),
        actions: [
          LdAppBarAction(
            key: const ValueKey('liquidLogConsoleExport'),
            leading: const Icon(LucideIcons.share),
            tooltip: locale.logConsoleExport,
            logEvents: false,
            onPressed: () => _confirmExport(entries),
            child: Text(locale.logConsoleExport),
          ),
          LdAppBarAction(
            key: const ValueKey('liquidLogConsoleClear'),
            leading: const Icon(LucideIcons.trash2),
            tooltip: locale.logConsoleClear,
            logEvents: false,
            onPressed: _confirmClear,
            child: Text(locale.logConsoleClear),
          ),
        ],
        child: body,
      ),
    );
  }
}

/// Lays out a pinned [header] above a scrolling [child] inside the console's
/// attached app bar.
///
/// The bar floats above its child and reports its height through
/// [MediaQueryData.padding]. Without clearing that inset once above the pinned
/// header, the header would slide underneath the bar and the scrolling list
/// below it would reserve the same inset a second time as dead space.
class _LiquidLogConsolePinnedBody extends StatelessWidget {
  const _LiquidLogConsolePinnedBody({
    required this.header,
    required this.child,
  });

  final Widget header;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final topInset = mediaQuery.padding.top;

    return MediaQuery(
      data: mediaQuery.copyWith(padding: mediaQuery.padding.copyWith(top: 0)),
      child: Column(
        children: [
          SizedBox(height: topInset),
          header,
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _LiquidLogConsoleFilterBar extends StatelessWidget {
  const _LiquidLogConsoleFilterBar({
    required this.searchController,
    required this.levelFilter,
    required this.sourceFilter,
    required this.routeFilter,
    required this.componentFilter,
    required this.sources,
    required this.routes,
    required this.components,
    required this.onLevelChanged,
    required this.onSourceChanged,
    required this.onRouteChanged,
    required this.onComponentChanged,
  });

  final TextEditingController searchController;
  final LiquidLogLevel? levelFilter;
  final String? sourceFilter;
  final String? routeFilter;
  final String? componentFilter;
  final List<String> sources;
  final List<String> routes;
  final List<String> components;
  final ValueChanged<LiquidLogLevel?> onLevelChanged;
  final ValueChanged<String?> onSourceChanged;
  final ValueChanged<String?> onRouteChanged;
  final ValueChanged<String?> onComponentChanged;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final locale = LiquidLocalizations.of(context);

    return Container(
      decoration: BoxDecoration(
        color: theme.surface,
        border: Border(bottom: BorderSide(color: theme.border)),
      ),
      padding: theme.pad(size: LdSize.s),
      child: LdAutoSpace(
        defaultSpacing: LdSize.s,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LdInput(
            key: const ValueKey('liquidLogConsoleSearch'),
            hint: locale.logConsoleSearchHint,
            controller: searchController,
            showClear: true,
            size: LdSize.s,
            logEvents: false,
            captureValue: false,
          ),
          Wrap(
            spacing: theme.paddingSize(size: LdSize.s),
            runSpacing: theme.paddingSize(size: LdSize.s),
            children: [
              SizedBox(
                width: 160,
                child: LdSelect<LiquidLogLevel?>(
                  key: const ValueKey('liquidLogConsoleLevelFilter'),
                  label: locale.logConsoleLevelFilterLabel,
                  size: LdSize.s,
                  logEvents: false,
                  value: levelFilter,
                  onChanged: onLevelChanged,
                  items: [
                    LdSelectItem(
                      value: null,
                      key: const ValueKey('liquidLogConsoleLevelFilter.all'),
                      child: Text(locale.logConsoleAllLevels),
                    ),
                    for (final level in LiquidLogLevel.values)
                      LdSelectItem(
                        value: level,
                        key: ValueKey(
                          'liquidLogConsoleLevelFilter.${level.name}',
                        ),
                        child: Text(_levelLabel(locale, level)),
                      ),
                  ],
                ),
              ),
              _stringFilterSelect(
                key: const ValueKey('liquidLogConsoleSourceFilter'),
                label: locale.logConsoleSourceFilterLabel,
                value: sourceFilter,
                onChanged: onSourceChanged,
                optionPrefix: 'liquidLogConsoleSourceFilter',
                allLabel: locale.logConsoleAllSources,
                values: sources,
              ),
              _stringFilterSelect(
                key: const ValueKey('liquidLogConsoleRouteFilter'),
                label: locale.logConsoleRouteFilterLabel,
                value: routeFilter,
                onChanged: onRouteChanged,
                optionPrefix: 'liquidLogConsoleRouteFilter',
                allLabel: locale.logConsoleAllRoutes,
                values: routes,
              ),
              _stringFilterSelect(
                key: const ValueKey('liquidLogConsoleComponentFilter'),
                label: locale.logConsoleComponentFilterLabel,
                value: componentFilter,
                onChanged: onComponentChanged,
                optionPrefix: 'liquidLogConsoleComponentFilter',
                allLabel: locale.logConsoleAllComponents,
                values: components,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stringFilterSelect({
    required Key key,
    required String label,
    required String? value,
    required ValueChanged<String?> onChanged,
    required String optionPrefix,
    required String allLabel,
    required List<String> values,
  }) {
    return SizedBox(
      width: 180,
      child: LdSelect<String?>(
        key: key,
        label: label,
        size: LdSize.s,
        logEvents: false,
        value: value,
        onChanged: onChanged,
        items: _stringItems(
          optionPrefix: optionPrefix,
          allLabel: allLabel,
          values: values,
        ),
      ),
    );
  }

  List<LdSelectItem<String?>> _stringItems({
    required String optionPrefix,
    required String allLabel,
    required List<String> values,
  }) {
    return [
      LdSelectItem(
        value: null,
        key: ValueKey('$optionPrefix.all'),
        child: Text(allLabel),
      ),
      for (final value in values)
        LdSelectItem(
          value: value,
          key: ValueKey('$optionPrefix.$value'),
          child: Text(value),
        ),
    ];
  }
}

class _LiquidLogConsoleMessage extends StatelessWidget {
  const _LiquidLogConsoleMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: LdAutoSpace(
        children: [
          Center(child: LdMute(child: Icon(icon))),
          Center(child: LdText.hs(title, textAlign: TextAlign.center)),
          Center(
            child: LdMute(child: LdText.p(body, textAlign: TextAlign.center)),
          ),
        ],
      ),
    );
  }
}

/// Opens the [LiquidLogConsole] in an [LdModalRoute].
///
/// When [controller] is `null`, the console uses the controller of the nearest
/// `LiquidLogScope`, resolved from [context]. The console stays live while the
/// modal is open and can be dismissed without stopping logging.
///
/// [showStackTraces] and [initialLevelFilter] behave as on [LiquidLogConsole].
/// [exporter] overrides the platform export delivery, which is useful in
/// tests.
Future<void> showLiquidLogConsole(
  BuildContext context, {
  LiquidLogController? controller,
  bool showStackTraces = true,
  LiquidLogExporter? exporter,
  LiquidLogLevel? initialLevelFilter,
}) async {
  final resolved = controller ?? LiquidLogScope.of(context);

  await LdModalRoute<void>(
    context: context,
    dialogSize: LdSize.l,
    pageBuilder: (modalContext) => LiquidLogConsole(
      key: const ValueKey('liquidLogConsoleModal'),
      controller: resolved,
      showStackTraces: showStackTraces,
      exporter: exporter,
      initialLevelFilter: initialLevelFilter,
    ),
  ).show(context);
}

class _LiquidLogExportDialog extends StatefulWidget {
  const _LiquidLogExportDialog();

  @override
  State<_LiquidLogExportDialog> createState() => _LiquidLogExportDialogState();
}

class _LiquidLogExportDialogState extends State<_LiquidLogExportDialog> {
  LiquidLogExportFormat _format = LiquidLogExportFormat.json;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final locale = LiquidLocalizations.of(context);

    return LdScaffold(
      key: const ValueKey('liquidLogConsoleExportDialog'),
      body: LdAppBar(
        title: Text(locale.logConsoleExportTitle),
        backgroundMode: LdAppBarBackgroundMode.whenScrolled,
        borderMode: LdAppBarBorderMode.whenScrolled,
        shadowMode: LdAppBarShadowMode.whenScrolled,
        child: LdAppBar(
          attachedMode: LdAppBarAttachedMode.attached,
          positionMode: LdAppBarPositionMode.bottom,
          actions: [
            LdFlexibleChild(
              child: LdButton.vague(
                size: LdSize.l,
                width: double.infinity,
                color: theme.error,
                logEvents: false,
                onPressed: () => Navigator.of(context).pop(),
                child: Text(locale.cancel),
              ),
            ),
            LdFlexibleChild(
              child: LdButton.vague(
                key: const ValueKey('liquidLogConsoleExportConfirm'),
                size: LdSize.l,
                width: double.infinity,
                autoFocus: true,
                color: theme.primary,
                logEvents: false,
                onPressed: () => Navigator.of(context).pop(_format),
                child: Text(locale.logConsoleExportConfirm),
              ),
            ),
          ],
          child: LdScaffoldBody(
            minimumPadding: theme.pad(size: LdSize.l),
            shrinkWrap: true,
            children: [
              Center(
                child: LdIndicator(
                  type: LdIndicatorType.warning,
                  customSize: 24,
                ).padVertical(size: LdSize.l),
              ),
              Center(
                child: LdText.p(
                  locale.logConsoleExportWarning,
                  textAlign: TextAlign.center,
                ),
              ),
              ldSpacerL,
              Center(
                child: LdMute(
                  child: LdText.p(
                    locale.logConsoleExportScope,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              ldSpacerL,
              LdSwitch<LiquidLogExportFormat>(
                key: const ValueKey('liquidLogConsoleExportFormat'),
                label: locale.logConsoleExportFormatLabel,
                size: LdSize.s,
                logEvents: false,
                captureValue: false,
                value: _format,
                onChanged: (format) => setState(() => _format = format),
                children: {
                  LiquidLogExportFormat.json: Text(
                    locale.logConsoleExportFormatJson,
                    key: const ValueKey('liquidLogConsoleExportFormatJson'),
                  ),
                  LiquidLogExportFormat.text: Text(
                    locale.logConsoleExportFormatText,
                    key: const ValueKey('liquidLogConsoleExportFormatText'),
                  ),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiquidLogConsoleDetails extends StatelessWidget {
  const _LiquidLogConsoleDetails({
    super.key,
    required this.entry,
    required this.showStackTraces,
  });

  final LiquidLogEntry entry;
  final bool showStackTraces;

  @override
  Widget build(BuildContext context) {
    final locale = LiquidLocalizations.of(context);
    final stackTrace = showStackTraces ? entry.stackTrace?.toString() : null;
    final attributes = entry.attributes;

    return LdScaffold(
      body: LdAppBar.top(
        title: Text(locale.logConsoleDetailsTitle),
        child: LdScaffoldBody(
          children: [
            _LiquidLogConsoleDetailField(
              label: locale.logConsoleDetailMessage,
              value: entry.message,
            ),
            _LiquidLogConsoleDetailField(
              label: locale.logConsoleDetailTimestamp,
              value: _formatTimestamp(entry.timestamp),
            ),
            _LiquidLogConsoleDetailField(
              label: locale.logConsoleDetailLevel,
              value: _levelLabel(locale, entry.level),
            ),
            _LiquidLogConsoleDetailField(
              label: locale.logConsoleDetailSource,
              value: entry.source,
            ),
            if (entry.category != null)
              _LiquidLogConsoleDetailField(
                label: locale.logConsoleDetailCategory,
                value: entry.category!,
              ),
            if (entry.action != null)
              _LiquidLogConsoleDetailField(
                label: locale.logConsoleDetailAction,
                value: entry.action!,
              ),
            if (entry.componentType != null)
              _LiquidLogConsoleDetailField(
                label: locale.logConsoleDetailComponentType,
                value: entry.componentType!,
              ),
            if (entry.componentId != null)
              _LiquidLogConsoleDetailField(
                label: locale.logConsoleDetailComponentId,
                value: entry.componentId!,
              ),
            if (entry.route != null)
              _LiquidLogConsoleDetailField(
                label: locale.logConsoleDetailRoute,
                value: entry.route!,
              ),
            if (entry.value != null)
              _LiquidLogConsoleDetailField(
                label: locale.logConsoleDetailValue,
                value: entry.value!,
              ),
            if (attributes.isNotEmpty)
              _LiquidLogConsoleDetailField(
                label: locale.logConsoleDetailAttributes,
                value: [
                  for (final attribute in attributes.entries)
                    '${attribute.key}: ${attribute.value}',
                ].join('\n'),
              ),
            if (entry.errorString != null)
              _LiquidLogConsoleDetailField(
                label: locale.logConsoleDetailError,
                value: entry.errorString!,
                isError: true,
              ),
            if (stackTrace != null)
              _LiquidLogConsoleDetailField(
                label: locale.logConsoleDetailStackTrace,
                value: stackTrace,
              ),
          ],
        ),
      ),
    );
  }
}

class _LiquidLogConsoleDetailField extends StatelessWidget {
  const _LiquidLogConsoleDetailField({
    required this.label,
    required this.value,
    this.isError = false,
  });

  final String label;
  final String value;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LdMute(child: LdText.lxs(label)),
        ldSpacerXS,
        LdText.pxs(value, color: isError ? theme.errorColor : null),
      ],
    );
  }
}

class _LiquidLogConsoleEntry extends StatelessWidget {
  const _LiquidLogConsoleEntry({
    super.key,
    required this.entry,
    required this.showStackTraces,
    required this.onPressed,
  });

  final LiquidLogEntry entry;
  final bool showStackTraces;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final locale = LiquidLocalizations.of(context);
    final error = entry.errorString;
    final stackTrace = showStackTraces ? entry.stackTrace?.toString() : null;

    return LdListItem(
      leading: Icon(
        _levelIcon(entry.level),
        color: _levelColor(theme, entry.level),
      ),
      trailing: LdMute(child: const Icon(LucideIcons.chevronRight)),
      onPressed: onPressed,
      logEvents: false,
      title: Text(entry.message),
      subtitle: LdAutoSpace(
        defaultSpacing: LdSize.xs,
        children: [
          Wrap(
            spacing: theme.paddingSize(size: LdSize.xs),
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              LdText.pxs(_levelLabel(locale, entry.level)),
              LdMute(child: LdText.pxs(entry.source)),
              LdMute(child: LdText.pxs(_formatTimestamp(entry.timestamp))),
            ],
          ),
          if (error != null) LdText.pxs(error, color: theme.errorColor),
          if (stackTrace != null)
            LdMute(
              child: LdText.pxs(
                stackTrace,
                maxLines: 8,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
    );
  }
}

IconData _levelIcon(LiquidLogLevel level) {
  return switch (level) {
    LiquidLogLevel.trace => LucideIcons.activity,
    LiquidLogLevel.debug => LucideIcons.bug,
    LiquidLogLevel.info => LucideIcons.info,
    LiquidLogLevel.warning => LucideIcons.triangleAlert,
    LiquidLogLevel.error => LucideIcons.circleAlert,
    LiquidLogLevel.fatal => LucideIcons.octagonAlert,
  };
}

Color _levelColor(LdTheme theme, LiquidLogLevel level) {
  return switch (level) {
    LiquidLogLevel.trace || LiquidLogLevel.debug => theme.textMuted,
    LiquidLogLevel.info => theme.primaryColor,
    LiquidLogLevel.warning => theme.warningColor,
    LiquidLogLevel.error || LiquidLogLevel.fatal => theme.errorColor,
  };
}

String _levelLabel(LiquidLocalizations locale, LiquidLogLevel level) {
  return switch (level) {
    LiquidLogLevel.trace => locale.logConsoleLevelTrace,
    LiquidLogLevel.debug => locale.logConsoleLevelDebug,
    LiquidLogLevel.info => locale.logConsoleLevelInfo,
    LiquidLogLevel.warning => locale.logConsoleLevelWarning,
    LiquidLogLevel.error => locale.logConsoleLevelError,
    LiquidLogLevel.fatal => locale.logConsoleLevelFatal,
  };
}

String _formatTimestamp(DateTime timestamp) {
  final local = timestamp.toLocal();
  String pad(int value, int width) => value.toString().padLeft(width, '0');

  return '${pad(local.year, 4)}-${pad(local.month, 2)}-${pad(local.day, 2)} '
      '${pad(local.hour, 2)}:${pad(local.minute, 2)}:${pad(local.second, 2)}.'
      '${pad(local.millisecond, 3)}';
}

String _liquidLogExportFileName(
  LiquidLogExportFormat format,
  DateTime timestamp,
) {
  final utc = timestamp.toUtc();
  String pad(int value) => value.toString().padLeft(2, '0');

  final stamp =
      '${utc.year}${pad(utc.month)}${pad(utc.day)}-'
      '${pad(utc.hour)}${pad(utc.minute)}${pad(utc.second)}';
  return 'liquid_log_$stamp.${format.fileExtension}';
}
