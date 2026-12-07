import 'package:flutter/widgets.dart';
import 'package:liquid_log/liquid_log.dart';

import 'liquid_log_controller.dart';

/// A [NavigatorObserver] that records route transitions as Liquid Log entries.
///
/// Every push, pop, replacement, and removal becomes one entry with source
/// `liquid.navigation`, category `navigation`, level debug, and component type
/// `route`. The route name is used as the Component Identity. Unnamed routes and
/// routes without arguments are tolerated; unnamed routes use [unnamedRoute].
///
/// Semantic navigation emitted by Liquid components (for example tab or
/// navigation-rail selections) is recorded separately with source `liquid`, so
/// both views can be correlated by route and timestamp.
///
/// Route arguments are excluded by default. Set [includeArguments] to capture a
/// safe, string-only representation of them; raw argument objects are never
/// retained.
///
/// A router observer is usually constructed before the widget scope exists, so
/// pass either a [logger] created from an existing log or the [controller] that
/// owns it. When neither is supplied the observer does nothing.
class LiquidLogNavigatorObserver extends NavigatorObserver {
  /// Creates a navigation observer.
  ///
  /// [logger] and [controller] are mutually exclusive. When [controller] is
  /// supplied, entries are recorded with [navigationSource]. [includeArguments]
  /// opts into capturing a safe representation of route arguments.
  LiquidLogNavigatorObserver({
    LiquidLogger? logger,
    LiquidLogController? controller,
    this.includeArguments = false,
  })  : assert(
          logger == null || controller == null,
          'Provide either a logger or a controller, not both.',
        ),
        _logger = logger ?? controller?.logger(navigationSource);

  /// The source attached to automatic route transition entries.
  static const String navigationSource = 'liquid.navigation';

  /// The identity used for routes without a name.
  static const String unnamedRoute = '<unnamed>';

  final LiquidLogger? _logger;

  /// Whether route arguments are captured as a safe string representation.
  final bool includeArguments;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _record('pushed', route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _record('popped', route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _record('replaced', newRoute, oldRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _record('removed', route, previousRoute);
  }

  void _record(
      String action, Route<dynamic>? route, Route<dynamic>? previousRoute) {
    final logger = _logger;
    if (logger == null || route == null) {
      return;
    }

    final routeName = _routeName(route);
    logger.interaction(
      LiquidLogInteraction(
        action: action,
        componentType: 'route',
        componentId: routeName ?? unnamedRoute,
        route: routeName,
        level: LiquidLogLevel.debug,
        category: 'navigation',
        attributes: {
          if (previousRoute != null)
            'previousRoute': _routeName(previousRoute) ?? unnamedRoute,
          if (includeArguments && route.settings.arguments != null)
            'arguments': _safeValue(route.settings.arguments, 0),
        },
      ),
    );
  }

  static String? _routeName(Route<dynamic> route) {
    final name = route.settings.name;
    return name == null || name.isEmpty ? null : name;
  }

  static Object? _safeValue(Object? value, int depth) {
    if (value == null || value is String || value is num || value is bool) {
      return value;
    }
    if (depth >= 4) {
      return value.toString();
    }
    if (value is Map) {
      return {
        for (final entry in value.entries)
          entry.key.toString(): _safeValue(entry.value, depth + 1),
      };
    }
    if (value is Iterable) {
      return [for (final item in value) _safeValue(item, depth + 1)];
    }
    return value.toString();
  }
}
