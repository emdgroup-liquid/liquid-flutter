import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_log/liquid_log.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../liquid_log_controller.dart';
import '../liquid_log_scope.dart';

/// An embeddable Liquid surface that displays captured log entries.
///
/// The console reads the entries of a [LiquidLogController] and shows message,
/// level, source, and timestamp for each entry. Errors are highlighted with
/// their error context. Use [showLiquidLogConsole] to present the same console
/// modally.
///
/// The console is not an automatic overlay: place it in a debug or support
/// screen, or open it through [showLiquidLogConsole].
class LiquidLogConsole extends StatefulWidget {
  /// Creates a console.
  ///
  /// When [controller] is `null`, the console uses the controller of the
  /// nearest `LiquidLogScope`. [showStackTraces] controls whether stack traces
  /// of error entries are shown below their error message. [initialLevelFilter]
  /// hides entries below the given level; this is the only filter in the MVP
  /// console.
  const LiquidLogConsole({
    super.key,
    this.controller,
    this.showStackTraces = true,
    this.initialLevelFilter,
  });

  /// The controller to read from, or `null` to use the nearest
  /// `LiquidLogScope`.
  final LiquidLogController? controller;

  /// Whether stack traces of error entries are shown.
  final bool showStackTraces;

  /// Hides entries below this level when non-null.
  final LiquidLogLevel? initialLevelFilter;

  @override
  State<LiquidLogConsole> createState() => _LiquidLogConsoleState();
}

class _LiquidLogConsoleState extends State<LiquidLogConsole> {
  LiquidLogController? _controller;
  StreamSubscription<LiquidLogEntry>? _subscription;
  List<LiquidLogEntry> _entries = const [];
  LiquidLogLevel? _levelFilter;

  @override
  void initState() {
    super.initState();
    _levelFilter = widget.initialLevelFilter;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bindController(widget.controller ?? LiquidLogScope.of(context));
  }

  @override
  void didUpdateWidget(covariant LiquidLogConsole oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialLevelFilter != widget.initialLevelFilter) {
      _levelFilter = widget.initialLevelFilter;
    }
    if (!identical(oldWidget.controller, widget.controller)) {
      _bindController(widget.controller ?? LiquidLogScope.of(context));
    }
  }

  @override
  void dispose() {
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
    setState(() {
      _entries = _controller?.entries ?? const [];
    });
  }

  List<LiquidLogEntry> get _filteredEntries {
    final filter = _levelFilter;
    if (filter == null) {
      return _entries;
    }
    return [
      for (final entry in _entries)
        if (entry.level >= filter) entry,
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

  @override
  Widget build(BuildContext context) {
    final locale = LiquidLocalizations.of(context);
    final entries = _filteredEntries;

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
    } else if (entries.isEmpty) {
      body = LdScaffoldBodyCentered(
        child: _LiquidLogConsoleMessage(
          key: const ValueKey('liquidLogConsoleFilteredEmpty'),
          icon: LucideIcons.listFilter,
          title: locale.logConsoleFilteredEmptyTitle,
          body: locale.logConsoleFilteredEmptyBody,
        ),
      );
    } else {
      body = LdScaffoldBody(
        key: const ValueKey('liquidLogConsoleList'),
        itemCount: entries.length,
        itemBuilder: (context, index) => _LiquidLogConsoleEntry(
          key: ValueKey('liquidLogConsoleEntry.$index'),
          entry: entries[index],
          showStackTraces: widget.showStackTraces,
        ),
      );
    }

    return LdScaffold(
      key: const ValueKey('liquidLogConsole'),
      body: LdAppBar.top(
        title: Text(locale.logConsoleTitle),
        actions: [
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
          Center(
            child: LdText.hs(title, textAlign: TextAlign.center),
          ),
          Center(
            child: LdMute(
              child: LdText.p(body, textAlign: TextAlign.center),
            ),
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
Future<void> showLiquidLogConsole(
  BuildContext context, {
  LiquidLogController? controller,
  bool showStackTraces = true,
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
      initialLevelFilter: initialLevelFilter,
    ),
  ).show(context);
}

class _LiquidLogConsoleEntry extends StatelessWidget {
  const _LiquidLogConsoleEntry({
    super.key,
    required this.entry,
    required this.showStackTraces,
  });

  final LiquidLogEntry entry;
  final bool showStackTraces;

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
      title: Text(entry.message),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
