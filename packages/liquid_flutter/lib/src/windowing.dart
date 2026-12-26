// Experimental integration with Flutter's desktop windowing API.
//
// The windowing API is still marked `@internal` by Flutter and is only
// available from Flutter 3.50 (behind `flutter config --enable-windowing`).
// Importing it directly here keeps the rest of Liquid Flutter free of
// implementation imports. Every entry point is guarded at runtime so that
// mobile, web, older Flutter versions and apps without the feature flag keep
// using the existing overlay implementation.
//
// ignore_for_file: implementation_imports, invalid_use_of_internal_member

import 'dart:async';
import 'dart:ui' show AppExitType;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/src/foundation/_features.dart' show isWindowingEnabled;
import 'package:flutter/src/widgets/_window.dart' as fw;
import 'package:flutter/src/widgets/_window_positioner.dart' as fw_positioner;
import 'package:flutter/widgets.dart';
import 'package:liquid_flutter/src/size_reporting_widget.dart';
import 'package:liquid_flutter/src/surface.dart';
import 'package:liquid_flutter/src/windowing_macos_chrome_stub.dart'
    if (dart.library.ffi) 'package:liquid_flutter/src/windowing_macos_chrome_ffi.dart' as macos_chrome;
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

/// Whether Liquid Flutter should use native windows for popups, tooltips and
/// dialogs.
enum LdWindowMode {
  /// Use a native window whenever the platform supports it. Falls back to the
  /// overlay implementation everywhere else.
  auto,

  /// Always use the overlay implementation, even on a supported desktop
  /// platform.
  disabled,
}

/// Alignment of a child window relative to its anchor.
enum LdWindowAlign {
  /// Align the leading edge of the child with the leading edge of the anchor.
  start,

  /// Center the child on the anchor.
  center,

  /// Align the trailing edge of the child with the trailing edge of the anchor.
  end,
}

/// Describes where a child window should be placed relative to its anchor.
class LdWindowPosition {
  const LdWindowPosition({
    this.above = false,
    this.align = LdWindowAlign.start,
    this.offset = Offset.zero,
  });

  /// Whether the window should open above the anchor instead of below it.
  final bool above;

  /// Horizontal alignment relative to the anchor.
  final LdWindowAlign align;

  /// Additional logical-pixel offset applied after anchoring.
  final Offset offset;
}

/// A handle to a native child window (popup or tooltip).
abstract class LdWindowHandle {
  /// Whether the underlying window has been closed.
  bool get isClosed;

  /// Completes when the window is closed, either by the caller or by the
  /// platform.
  Future<void> get closed;

  /// Updates the anchor rectangle of the window.
  void updateAnchor(Rect anchorRect);

  /// Closes the window.
  void close();
}

/// Tracks the global rectangle of a widget and reports layout changes.
///
/// Native popup and tooltip windows are positioned in screen space, so their
/// anchor has to follow the widget they point at when the window resizes or
/// the page scrolls.
class LdWindowAnchorTracker {
  LdWindowAnchorTracker({required this.target, required this.onChanged}) {
    _lastRect = _rectOf(target);
    _schedule();
  }

  /// Key attached to the widget that should be tracked.
  final GlobalKey target;

  /// Called whenever the tracked rectangle changes.
  final ValueChanged<Rect> onChanged;

  Rect? _lastRect;
  bool _active = true;

  /// Stops tracking the widget.
  void dispose() {
    _active = false;
  }

  void _schedule() {
    if (!_active) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_active) {
        return;
      }
      _tick();
      _schedule();
    });
  }

  void _tick() {
    final rect = _rectOf(target);
    if (rect != null && rect != _lastRect) {
      _lastRect = rect;
      onChanged(rect);
    }
  }

  static Rect? _rectOf(GlobalKey key) {
    final renderObject = key.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) {
      return null;
    }
    return MatrixUtils.transformRect(
      renderObject.getTransformTo(null),
      Offset.zero & renderObject.size,
    );
  }
}

/// Hosts [child] in a native regular window when the desktop windowing API is
/// available.
///
/// Use this with [runWidget] (not [runApp]):
///
/// ```dart
/// void main() {
///   runWidget(
///     LdWindowRoot(
///       title: 'My App',
///       child: const MyApp(),
///     ),
///   );
/// }
/// ```
///
/// When windowing is unavailable, the widget renders [child] into the implicit
/// view so the same entry point still works on mobile, web and older Flutter
/// versions.
class LdWindowRoot extends StatefulWidget {
  const LdWindowRoot({
    super.key,
    required this.child,
    this.title = 'Liquid Flutter',
    this.size = const Size(1280, 800),
    this.constraints,
    this.onCloseRequested,
  });

  /// The application widget.
  final Widget child;

  /// Native window title.
  final String title;

  /// Initial content size of the native window.
  final Size size;

  /// Optional size constraints for the native window.
  final BoxConstraints? constraints;

  /// Called when the user requests to close the window.
  ///
  /// Defaults to exiting the application.
  final VoidCallback? onCloseRequested;

  @override
  State<LdWindowRoot> createState() => _LdWindowRootState();
}

class _LdWindowRootState extends State<LdWindowRoot> {
  fw.WindowController? _controller;

  @override
  void initState() {
    super.initState();
    if (!LdWindowing.isCompiledIn || !LdWindowing.isSupportedPlatform) {
      return;
    }
    try {
      _controller = _createRegularWindowController(
        size: widget.size,
        constraints: _normalizeWindowConstraints(widget.constraints),
        title: widget.title,
        delegate: _LdWindowRootDelegate(widget.onCloseRequested),
      );
    } on UnsupportedError {
      _controller = null;
    }
  }

  @override
  void dispose() {
    final controller = _controller;
    _controller = null;
    controller?.destroy();
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = _LdNativePopupDismisser(child: widget.child);
    final controller = _controller;
    if (controller != null) {
      return fw.WindowManager(
        initialWindows: [
          fw.WindowEntry(controller: controller, builder: (_) => content),
        ],
      );
    }
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    if (view != null) {
      return View(view: view, child: content);
    }
    return content;
  }
}

/// Closes native popup windows when the user interacts with the app window.
///
/// Popup windows are separate operating-system windows, so a tap in the main
/// window never reaches them. They also behave like native menus: the tap that
/// dismisses them must not immediately reopen the menu.
class _LdNativePopupDismisser extends StatefulWidget {
  const _LdNativePopupDismisser({required this.child});

  final Widget child;

  @override
  State<_LdNativePopupDismisser> createState() => _LdNativePopupDismisserState();
}

class _LdNativePopupDismisserState extends State<_LdNativePopupDismisser> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _LdPopupRegistry.dismissAll();
      case AppLifecycleState.resumed:
      case AppLifecycleState.inactive:
        break;
    }
  }

  void _onPointerDown(PointerDownEvent event) {
    _LdPopupRegistry.dismissAll(
      suppressNextTap: true,
      except: fw.WindowScope.maybeOf(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onPointerDown,
      onPointerUp: (_) => _LdPopupRegistry.clearTapSuppression(),
      child: widget.child,
    );
  }
}

/// Whether the current tap already dismissed a native popup window.
///
/// Components use this to keep the tap that closes a popup from reopening it,
/// which matches how native menus behave.
bool consumeNativePopupDismissal() => _LdPopupRegistry.consumeTapSuppression();

/// Tracks open native popup windows in the current isolate.
///
/// Native windows are not part of the widget tree, so the handles are kept in a
/// small registry that the app window uses to dismiss them.
class _LdPopupRegistry {
  static final Map<LdWindowHandle, DateTime> _open = <LdWindowHandle, DateTime>{};
  static bool _suppressNextTap = false;

  /// Popups created by the gesture that is currently being dispatched must not
  /// be dismissed by that same gesture.
  static const Duration _gestureGrace = Duration(milliseconds: 250);

  static void track(LdWindowHandle handle) {
    _open[handle] = DateTime.now();
    unawaited(
      handle.closed.whenComplete(() {
        _open.remove(handle);
      }),
    );
  }

  static void clearTapSuppression() {
    _suppressNextTap = false;
  }

  static void dismissAll({
    bool suppressNextTap = false,
    fw.BaseWindowController? except,
  }) {
    if (_open.isEmpty) {
      return;
    }
    final now = DateTime.now();
    final dismissable = _open.entries
        .where((entry) => now.difference(entry.value) > _gestureGrace)
        .where(
          (entry) =>
              except == null ||
              entry.key is! _LdChildWindowHandle ||
              (entry.key as _LdChildWindowHandle).controller != except,
        )
        .map((entry) => entry.key)
        .toList(growable: false);
    if (dismissable.isEmpty) {
      return;
    }
    if (suppressNextTap) {
      _suppressNextTap = true;
    }
    for (final handle in dismissable) {
      _open.remove(handle);
      handle.close();
    }
  }

  /// Returns `true` when the current tap already dismissed a native popup.
  static bool consumeTapSuppression() {
    final suppressed = _suppressNextTap;
    _suppressNextTap = false;
    return suppressed;
  }
}

class _LdWindowRootDelegate with fw.WindowControllerDelegate {
  _LdWindowRootDelegate(this.onCloseRequested);

  final VoidCallback? onCloseRequested;

  @override
  void onWindowCloseRequested(fw.WindowController controller) {
    if (onCloseRequested != null) {
      onCloseRequested!();
      return;
    }
    ServicesBinding.instance.exitApplication(AppExitType.required);
  }
}

// Popup and tooltip windows are transparent and sized to their content, so the
// content needs room to draw the shadow and the outer border.
const double _kNativeWindowShadowInset = 20;

BoxConstraints _insetConstraints(BoxConstraints constraints, double inset) {
  // The window starts out at 0x0 and grows to fit its content. A non-zero
  // minimum makes that first metrics update invalid, so the window never
  // receives its content size. Minimums are applied to the content instead.
  return BoxConstraints(
    maxWidth: constraints.hasBoundedWidth ? constraints.maxWidth + inset * 2 : double.infinity,
    maxHeight: constraints.hasBoundedHeight ? constraints.maxHeight + inset * 2 : double.infinity,
  );
}

// Aligns the visible content with the anchor after the shadow inset moved the
// window edges outward.
LdWindowPosition _insetPosition(LdWindowPosition position, double inset) {
  final dx = switch (position.align) {
    LdWindowAlign.start => -inset,
    LdWindowAlign.center => 0.0,
    LdWindowAlign.end => inset,
  };
  final dy = position.above ? inset : -inset;
  return LdWindowPosition(
    above: position.above,
    align: position.align,
    offset: position.offset + Offset(dx, dy),
  );
}

// Flutter rejects window metrics outside the declared constraints. An
// unbounded maximum (the default of `BoxConstraints(minWidth: ..)`) cannot be
// represented natively, so give it a large finite bound.
BoxConstraints? _normalizeWindowConstraints(BoxConstraints? constraints) {
  if (constraints == null || (constraints.hasBoundedWidth && constraints.hasBoundedHeight)) {
    return constraints;
  }
  const double maxFinite = 100000;
  return BoxConstraints(
    minWidth: constraints.minWidth,
    minHeight: constraints.minHeight,
    maxWidth: constraints.hasBoundedWidth ? constraints.maxWidth : maxFinite,
    maxHeight: constraints.hasBoundedHeight ? constraints.maxHeight : maxFinite,
  );
}

fw.WindowController _createRegularWindowController({
  required Size size,
  required BoxConstraints? constraints,
  required String title,
  required fw.WindowControllerDelegate delegate,
}) {
  return fw.WindowController(
    title: title,
    size: size,
    constraints: constraints,
    delegate: delegate,
  );
}

/// Provides a native windowing implementation to the components in
/// [Liquid Flutter].
///
/// The default scope uses Flutter's desktop windowing API. Installing a scope
/// with [enabled] set to `false`, or with a custom [adapter] (useful in tests),
/// overrides that behaviour.
class LdWindowingScope extends InheritedWidget {
  const LdWindowingScope({
    super.key,
    this.enabled = true,
    this.adapter,
    required super.child,
  });

  /// Whether native windows may be used below this scope.
  final bool enabled;

  /// Optional adapter override. When null, [LdNativeWindowingAdapter] is used.
  final LdWindowingAdapter? adapter;

  static LdWindowingAdapter? maybeAdapter(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<LdWindowingScope>();
    if (scope != null && !scope.enabled) {
      return null;
    }
    final adapter = scope?.adapter ?? const LdNativeWindowingAdapter();
    return adapter.isAvailable(context) ? adapter : null;
  }

  @override
  bool updateShouldNotify(LdWindowingScope oldWidget) {
    return enabled != oldWidget.enabled || adapter != oldWidget.adapter;
  }
}

/// Platform and feature-flag helpers for the desktop windowing API.
abstract final class LdWindowing {
  /// Whether the app was compiled with `flutter config --enable-windowing`.
  static bool get isCompiledIn => isWindowingEnabled;

  /// Whether the current platform can host native windows.
  static bool get isSupportedPlatform {
    if (kIsWeb || kIsWasm) {
      return false;
    }
    return switch (defaultTargetPlatform) {
      TargetPlatform.macOS || TargetPlatform.linux || TargetPlatform.windows => true,
      _ => false,
    };
  }

  /// Whether native windows are available in [context].
  static bool isAvailable(BuildContext context) => LdWindowingScope.maybeAdapter(context) != null;
}

/// Creates native windows for Liquid Flutter components.
///
/// Components ask [LdWindowingScope] for an adapter and always fall back to
/// their overlay implementation when [isAvailable] returns `false` or when a
/// factory returns `null`.
abstract class LdWindowingAdapter {
  /// Whether this adapter can create native windows in [context].
  bool isAvailable(BuildContext context);

  /// Shows a popup window, typically used for context menus.
  ///
  /// Returns `null` when the window could not be created. Callers must then
  /// fall back to the overlay implementation.
  LdWindowHandle? showPopup({
    required BuildContext context,
    required Rect anchorRect,
    required WidgetBuilder builder,
    LdWindowPosition position = const LdWindowPosition(),
    BoxConstraints constraints = const BoxConstraints(),
    List<SingleChildWidget> providers = const [],
  });

  /// Shows a tooltip window anchored to [anchorRect].
  ///
  /// Returns `null` when the window could not be created.
  LdWindowHandle? showTooltip({
    required BuildContext context,
    required Rect anchorRect,
    required WidgetBuilder builder,
    LdWindowPosition position = const LdWindowPosition(),
    BoxConstraints constraints = const BoxConstraints(),
    List<SingleChildWidget> providers = const [],
  });

  /// Creates a [Route] that hosts its content in a native dialog window.
  ///
  /// The route is pushed into the existing navigator so that
  /// `Navigator.pop(result)` and the returned `Future` keep working.
  /// Returns `null` when a native dialog window cannot be created.
  Route<T>? createDialogRoute<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    required Size size,
    String? title,
    RouteSettings? settings,
    List<SingleChildWidget> providers = const [],
    Color? barrierColor,
    bool barrierDismissible = true,
    String? barrierLabel,
  });
}

/// The default adapter backed by Flutter's desktop windowing API.
class LdNativeWindowingAdapter implements LdWindowingAdapter {
  const LdNativeWindowingAdapter();

  @override
  bool isAvailable(BuildContext context) {
    return LdWindowing.isCompiledIn &&
        LdWindowing.isSupportedPlatform &&
        fw.WindowRegistry.maybeOf(context) != null &&
        fw.WindowScope.maybeOf(context) != null;
  }

  @override
  LdWindowHandle? showPopup({
    required BuildContext context,
    required Rect anchorRect,
    required WidgetBuilder builder,
    LdWindowPosition position = const LdWindowPosition(),
    BoxConstraints constraints = const BoxConstraints(),
    List<SingleChildWidget> providers = const [],
  }) {
    return _showChildWindow(
      context: context,
      anchorRect: anchorRect,
      builder: builder,
      position: position,
      constraints: constraints,
      providers: providers,
      createController: (parent, positioner, delegate) => _createPopupWindowController(
        parent: parent,
        anchorRect: anchorRect,
        positioner: positioner,
        constraints: _insetConstraints(constraints, _kNativeWindowShadowInset),
        delegate: delegate as fw.PopupWindowControllerDelegate,
      ),
      createDelegate: _LdPopupWindowDelegate.new,
      isPopup: true,
    );
  }

  @override
  LdWindowHandle? showTooltip({
    required BuildContext context,
    required Rect anchorRect,
    required WidgetBuilder builder,
    LdWindowPosition position = const LdWindowPosition(),
    BoxConstraints constraints = const BoxConstraints(),
    List<SingleChildWidget> providers = const [],
  }) {
    return _showChildWindow(
      context: context,
      anchorRect: anchorRect,
      builder: builder,
      position: position,
      constraints: constraints,
      providers: providers,
      createController: (parent, positioner, delegate) => _createTooltipWindowController(
        parent: parent,
        anchorRect: anchorRect,
        positioner: positioner,
        constraints: _insetConstraints(constraints, _kNativeWindowShadowInset),
        delegate: delegate as fw.TooltipWindowControllerDelegate,
      ),
      createDelegate: _LdTooltipWindowDelegate.new,
      isPopup: false,
    );
  }

  LdWindowHandle? _showChildWindow({
    required BuildContext context,
    required Rect anchorRect,
    required WidgetBuilder builder,
    required LdWindowPosition position,
    required BoxConstraints constraints,
    required List<SingleChildWidget> providers,
    required fw.BaseWindowController Function(
      fw.BaseWindowController parent,
      fw_positioner.WindowPositioner positioner,
      Object delegate,
    ) createController,
    required _LdChildWindowDelegate Function(VoidCallback onDestroyed) createDelegate,
    required bool isPopup,
  }) {
    if (!LdWindowing.isCompiledIn || !LdWindowing.isSupportedPlatform) {
      return null;
    }
    final parent = fw.WindowScope.maybeOf(context);
    final registry = fw.WindowRegistry.maybeOf(context);
    if (parent == null || registry == null) {
      return null;
    }

    try {
      final ambient = _LdWindowAmbient.capture(context);
      late final _LdChildWindowHandle handle;
      final delegate = createDelegate(() => handle.handlePlatformDestroyed());
      final controller = createController(
        parent,
        _toPositioner(
          _insetPosition(position, _kNativeWindowShadowInset),
        ),
        delegate,
      );
      final entry = fw.WindowEntry(
        controller: controller,
        builder: (windowContext) => _wrapWindowContent(
          windowContext,
          providers,
          builder,
          onPop: (_) => handle.close(),
          ambient: ambient,
          shadowInset: _kNativeWindowShadowInset,
          contentConstraints: BoxConstraints(
            minWidth: constraints.minWidth,
            minHeight: constraints.minHeight,
          ),
          // Popups and tooltips size themselves to their content. A navigator
          // would expand to the full window constraints and defeat that.
          navigatorShim: false,
        ),
      );
      handle = _LdChildWindowHandle(
        controller: controller,
        registry: registry,
        entry: entry,
      );
      if (isPopup) {
        _LdPopupRegistry.track(handle);
      }
      registry.register(entry);
      return handle;
    } on UnsupportedError {
      return null;
    } on FlutterError {
      return null;
    }
  }

  @override
  Route<T>? createDialogRoute<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    required Size size,
    String? title,
    RouteSettings? settings,
    List<SingleChildWidget> providers = const [],
    Color? barrierColor,
    bool barrierDismissible = true,
    String? barrierLabel,
  }) {
    if (!LdWindowing.isCompiledIn || !LdWindowing.isSupportedPlatform) {
      return null;
    }
    final parent = fw.WindowScope.maybeOf(context);
    final registry = fw.WindowRegistry.maybeOf(context);
    if (parent == null || registry == null) {
      return null;
    }

    try {
      return _LdDialogWindowRoute<T>(
        parent: parent,
        registry: registry,
        size: size,
        title: title,
        settings: settings,
        builder: builder,
        providers: providers,
        ambient: _LdWindowAmbient.capture(context),
        barrierColor: barrierColor,
        barrierDismissible: barrierDismissible,
        barrierLabel: barrierLabel,
      );
    } on UnsupportedError {
      return null;
    } on FlutterError {
      return null;
    }
  }
}

fw.BaseWindowController _createPopupWindowController({
  required fw.BaseWindowController parent,
  required Rect anchorRect,
  required fw_positioner.WindowPositioner positioner,
  required BoxConstraints constraints,
  required fw.PopupWindowControllerDelegate delegate,
}) {
  return fw.PopupWindowController(
    parent: parent,
    anchorRect: anchorRect,
    positioner: positioner,
    constraints: constraints,
    delegate: delegate,
  );
}

fw.BaseWindowController _createTooltipWindowController({
  required fw.BaseWindowController parent,
  required Rect anchorRect,
  required fw_positioner.WindowPositioner positioner,
  required BoxConstraints constraints,
  required fw.TooltipWindowControllerDelegate delegate,
}) {
  return fw.TooltipWindowController(
    parent: parent,
    anchorRect: anchorRect,
    positioner: positioner,
    constraints: constraints,
    delegate: delegate,
  );
}

BoxConstraints _dialogContentConstraints(Size size) {
  return BoxConstraints(
    maxWidth: size.width,
    maxHeight: size.height,
  );
}

({fw.BaseWindowController controller, bool contentSized}) _createDialogWindowController({
  required fw.BaseWindowController parent,
  required Size size,
  required String? title,
  required _LdDialogWindowRoute<dynamic> route,
}) {
  final constraints = _dialogContentConstraints(size);
  // A native dialog is an external window. Satellite windows are positioned
  // relative to the parent but stay modeless, which lets the parent window
  // route provide a real dismissible backdrop. Flutter's Linux windowing
  // implementation does not support satellites yet, so keep the modal dialog
  // there.
  if (defaultTargetPlatform == TargetPlatform.linux) {
    return (
      controller: fw.DialogWindowController(
        parent: parent,
        size: size,
        title: title,
        delegate: _LdDialogWindowDelegate(route),
      ),
      contentSized: false,
    );
  }
  try {
    final controller = fw.SatelliteWindowController.shrinkWrap(
      parent: parent,
      title: title,
      delegate: _LdSatelliteDialogDelegate(route),
      constraints: constraints,
      initialPositioner: fw_positioner.WindowPositioner(
        parentAnchor: fw_positioner.WindowPositionerAnchor.center,
        childAnchor: fw_positioner.WindowPositionerAnchor.center,
        constraintAdjustment: const fw_positioner.WindowPositionerConstraintAdjustment(
          slideX: true,
          slideY: true,
          resizeX: true,
          resizeY: true,
        ),
      ),
    );
    if (defaultTargetPlatform == TargetPlatform.macOS) {
      // Satellite windows are NSPanels with a utility title bar and traffic
      // lights. Remove the chrome so dialogs read as content panels while
      // remaining modeless over the parent's modal barrier.
      macos_chrome.configureNativeModalWindow(controller);
    }
    return (controller: controller, contentSized: true);
  } on UnimplementedError {
    // Flutter 3.50 does not implement satellites on macOS yet. Fall back to a
    // modal dialog window and shrink it to the measured content after layout.
    return (
      controller: fw.DialogWindowController(
        parent: parent,
        size: size,
        constraints: constraints,
        title: title,
        delegate: _LdDialogWindowDelegate(route),
      ),
      contentSized: true,
    );
  }
}

fw_positioner.WindowPositioner _toPositioner(LdWindowPosition position) {
  final parentAnchor = switch ((position.above, position.align)) {
    (false, LdWindowAlign.start) => fw_positioner.WindowPositionerAnchor.bottomLeft,
    (false, LdWindowAlign.center) => fw_positioner.WindowPositionerAnchor.bottom,
    (false, LdWindowAlign.end) => fw_positioner.WindowPositionerAnchor.bottomRight,
    (true, LdWindowAlign.start) => fw_positioner.WindowPositionerAnchor.topLeft,
    (true, LdWindowAlign.center) => fw_positioner.WindowPositionerAnchor.top,
    (true, LdWindowAlign.end) => fw_positioner.WindowPositionerAnchor.topRight,
  };
  final childAnchor = switch ((position.above, position.align)) {
    (false, LdWindowAlign.start) => fw_positioner.WindowPositionerAnchor.topLeft,
    (false, LdWindowAlign.center) => fw_positioner.WindowPositionerAnchor.top,
    (false, LdWindowAlign.end) => fw_positioner.WindowPositionerAnchor.topRight,
    (true, LdWindowAlign.start) => fw_positioner.WindowPositionerAnchor.bottomLeft,
    (true, LdWindowAlign.center) => fw_positioner.WindowPositionerAnchor.bottom,
    (true, LdWindowAlign.end) => fw_positioner.WindowPositionerAnchor.bottomRight,
  };
  return fw_positioner.WindowPositioner(
    parentAnchor: parentAnchor,
    childAnchor: childAnchor,
    offset: position.offset,
    constraintAdjustment: const fw_positioner.WindowPositionerConstraintAdjustment(
      flipX: true,
      flipY: true,
      slideX: true,
      slideY: true,
      resizeX: true,
      resizeY: true,
    ),
  );
}

class _LdWindowAmbient {
  const _LdWindowAmbient({
    required this.delegates,
    required this.locale,
    required this.directionality,
    required this.mediaQuery,
    this.windowingScope,
  });

  final List<LocalizationsDelegate<dynamic>>? delegates;
  final Locale? locale;
  final TextDirection directionality;
  final MediaQueryData? mediaQuery;
  final LdWindowingScope? windowingScope;

  static _LdWindowAmbient capture(BuildContext context) {
    final localizations = context.findAncestorWidgetOfExactType<Localizations>();
    return _LdWindowAmbient(
      delegates: localizations?.delegates.toList(growable: false),
      locale: Localizations.maybeLocaleOf(context),
      directionality: Directionality.maybeOf(context) ?? TextDirection.ltr,
      mediaQuery: MediaQuery.maybeOf(context),
      windowingScope: context.getInheritedWidgetOfExactType<LdWindowingScope>(),
    );
  }
}

Widget _wrapWindowContent(
  BuildContext context,
  List<SingleChildWidget> providers,
  WidgetBuilder builder, {
  required void Function(Object? result) onPop,
  required _LdWindowAmbient ambient,
  double shadowInset = 0,
  bool navigatorShim = true,
  bool shrinkWrap = true,
  bool dismissOnEscape = false,
  BoxConstraints? contentConstraints,
}) {
  Widget content = Builder(builder: builder);
  if (contentConstraints != null) {
    content = ConstrainedBox(constraints: contentConstraints, child: content);
  }
  if (shadowInset > 0) {
    content = Padding(padding: EdgeInsets.all(shadowInset), child: content);
  }
  if (navigatorShim) {
    content = _LdWindowNavigatorShim(
      onPop: onPop,
      shrinkWrap: shrinkWrap,
      dismissOnEscape: dismissOnEscape,
      child: content,
    );
  }
  Widget result = providers.isEmpty ? content : MultiProvider(providers: providers, builder: (context, _) => content);
  // A tap inside any window must dismiss popups opened from it, just like a
  // tap in the app window. The window that receives the tap is excluded.
  result = _LdNativePopupDismisser(child: result);
  if (providers.every((provider) => provider is! Provider<LdSurfaceInfo>)) {
    // Window content is rendered outside the app's tree, so provide the same
    // default surface information that `LdThemeProvider` installs at the root.
    result = Provider<LdSurfaceInfo>(
      create: (_) => LdSurfaceInfo(isSurface: false),
      child: result,
    );
  }

  if (context.findAncestorWidgetOfExactType<MediaQuery>() == null && ambient.mediaQuery != null) {
    result = MediaQuery(data: ambient.mediaQuery!, child: result);
  }
  if (context.findAncestorWidgetOfExactType<Directionality>() == null) {
    result = Directionality(textDirection: ambient.directionality, child: result);
  }
  if (context.findAncestorWidgetOfExactType<Localizations>() == null &&
      ambient.delegates != null &&
      ambient.locale != null) {
    result = Localizations(
      locale: ambient.locale!,
      delegates: ambient.delegates!,
      child: result,
    );
  }
  // Native window content is rendered outside the app's tree, so re-install
  // the windowing scope that was active where the window was opened. This
  // keeps opt-outs (`enabled: false`) and test adapters working for components
  // inside native dialogs and popups.
  final scope = ambient.windowingScope;
  if (scope != null) {
    result = LdWindowingScope(
      enabled: scope.enabled,
      adapter: scope.adapter,
      child: result,
    );
  }
  return result;
}

/// A minimal navigator that lets window content call
/// `Navigator.of(context).pop()` even though the content is rendered outside
/// the main navigator (the window manager lives above it).
class _LdWindowNavigatorShim extends StatefulWidget {
  const _LdWindowNavigatorShim({
    required this.child,
    required this.onPop,
    this.shrinkWrap = true,
    this.dismissOnEscape = false,
  });

  final Widget child;
  final void Function(Object? result) onPop;
  final bool shrinkWrap;
  final bool dismissOnEscape;

  @override
  State<_LdWindowNavigatorShim> createState() => _LdWindowNavigatorShimState();
}

class _LdWindowNavigatorShimState extends State<_LdWindowNavigatorShim> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    Widget navigator = Navigator(
      key: _navigatorKey,
      pages: <Page<void>>[_LdWindowContentPage(child: widget.child)],
      // ignore: deprecated_member_use
      onPopPage: (Route<dynamic> route, dynamic result) {
        widget.onPop(result);
        // The native window owns the lifecycle; keep the shim route mounted
        // until the window closes.
        return false;
      },
    );
    if (widget.shrinkWrap) {
      // Let the navigator and its overlay shrink to the dialog content instead
      // of expanding to the window's maximum constraints. Dialog content
      // applies those maximum constraints itself.
      navigator = UnconstrainedBox(
        alignment: Alignment.topLeft,
        child: navigator,
      );
    }
    if (widget.dismissOnEscape) {
      navigator = CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () {
            _navigatorKey.currentState?.maybePop();
          },
        },
        child: Focus(autofocus: true, child: navigator),
      );
    }
    return HeroControllerScope.none(child: navigator);
  }
}

class _LdWindowContentPage extends Page<void> {
  const _LdWindowContentPage({required this.child});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) {
    return _LdWindowContentRoute(child: child, settings: this);
  }
}

class _LdWindowContentRoute extends PageRouteBuilder<void> {
  _LdWindowContentRoute({required Widget child, super.settings})
      : super(
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (context, animation, secondaryAnimation) => child,
        );

  // The shim navigator has a single page, so it is always the first route.
  // Treat pop requests as handled so `Navigator.maybePop` reaches `onPopPage`
  // and closes the native window, matching how modal routes behave in the app
  // navigator. Keep `doNotPop` from PopScope descendants (e.g. pickers that
  // cannot be dismissed) effective.
  @override
  RoutePopDisposition get popDisposition {
    final disposition = super.popDisposition;
    if (disposition == RoutePopDisposition.doNotPop) {
      return disposition;
    }
    return RoutePopDisposition.pop;
  }
}

abstract class _LdChildWindowDelegate {
  _LdChildWindowDelegate(this.onDestroyed);

  final VoidCallback onDestroyed;

  void handleDestroyed() => onDestroyed();
}

class _LdPopupWindowDelegate extends _LdChildWindowDelegate with fw.PopupWindowControllerDelegate {
  _LdPopupWindowDelegate(super.onDestroyed);

  @override
  void onWindowDestroyed() {
    handleDestroyed();
    super.onWindowDestroyed();
  }
}

class _LdTooltipWindowDelegate extends _LdChildWindowDelegate with fw.TooltipWindowControllerDelegate {
  _LdTooltipWindowDelegate(super.onDestroyed);

  @override
  void onWindowDestroyed() {
    handleDestroyed();
    super.onWindowDestroyed();
  }
}

class _LdChildWindowHandle implements LdWindowHandle {
  _LdChildWindowHandle({
    required fw.BaseWindowController controller,
    required fw.WindowRegistry registry,
    required fw.WindowEntry entry,
  })  : _controller = controller,
        _registry = registry,
        _entry = entry;

  final fw.BaseWindowController _controller;
  final fw.WindowRegistry _registry;
  final fw.WindowEntry _entry;

  fw.BaseWindowController get controller => _controller;
  final Completer<void> _closed = Completer<void>();
  bool _isClosed = false;

  @override
  bool get isClosed => _isClosed;

  @override
  Future<void> get closed => _closed.future;

  void handlePlatformDestroyed() {
    _finish(alreadyDestroyed: true);
  }

  @override
  void updateAnchor(Rect anchorRect) {
    if (_isClosed) {
      return;
    }
    try {
      switch (_controller) {
        case final fw.TooltipWindowController tooltip:
          tooltip.updatePosition(anchorRect: anchorRect);
        case final fw.PopupWindowController popup:
          popup.updatePosition(anchorRect: anchorRect);
        default:
          break;
      }
    } on UnsupportedError {
      // The feature flag may have been turned off between build and update.
    }
  }

  @override
  void close() {
    _finish(alreadyDestroyed: false);
  }

  void _finish({required bool alreadyDestroyed}) {
    if (_isClosed) {
      return;
    }
    _isClosed = true;
    if (!_closed.isCompleted) {
      _closed.complete();
    }
    // Tearing down the window unmounts the widget tree rendered into it. This
    // must not happen while that tree is handling the event that closed it:
    // destroying the native view from inside pointer event dispatch crashes.
    // A zero-duration timer runs after the platform event has been handled.
    Timer.run(() => _destroy(alreadyDestroyed: alreadyDestroyed));
  }

  void _destroy({required bool alreadyDestroyed}) {
    try {
      _registry.unregister(_entry);
    } on UnsupportedError {
      // Ignore: the feature is no longer enabled.
    }
    try {
      if (!alreadyDestroyed && !_controller.isDestroyed) {
        _controller.destroy();
      }
    } on UnsupportedError {
      // Ignore: the feature is no longer enabled.
    }
    _controller.dispose();
  }
}

void _activateController(fw.BaseWindowController controller) {
  try {
    switch (controller) {
      case final fw.WindowController controller:
        controller.activate();
      case final fw.DialogWindowController controller:
        controller.activate();
      case final fw.PopupWindowController controller:
        controller.activate();
      case final fw.SatelliteWindowController controller:
        controller.activate();
      default:
        break;
    }
  } on UnsupportedError {
    // Ignore: the feature is no longer enabled.
  } on StateError {
    // The window has already been destroyed.
  }
}

class _LdDialogWindowDelegate with fw.DialogWindowControllerDelegate {
  _LdDialogWindowDelegate(this.route);

  final _LdDialogWindowRoute<dynamic> route;

  @override
  void onWindowCloseRequested(fw.DialogWindowController controller) {
    route.popFromWindow(null);
  }

  @override
  void onWindowDestroyed() {
    route.handleWindowDestroyed();
    super.onWindowDestroyed();
  }
}

class _LdSatelliteDialogDelegate with fw.SatelliteWindowControllerDelegate {
  _LdSatelliteDialogDelegate(this.route);

  final _LdDialogWindowRoute<dynamic> route;

  @override
  void onWindowCloseRequested(fw.SatelliteWindowController controller) {
    route.popFromWindow(null);
  }

  @override
  void onWindowDestroyed() {
    route.handleWindowDestroyed();
    super.onWindowDestroyed();
  }
}

class _LdDialogWindowRoute<T> extends Route<T> {
  _LdDialogWindowRoute({
    required fw.BaseWindowController parent,
    required fw.WindowRegistry registry,
    required Size size,
    required String? title,
    required WidgetBuilder builder,
    required List<SingleChildWidget> providers,
    required _LdWindowAmbient ambient,
    Color? barrierColor,
    bool barrierDismissible = true,
    String? barrierLabel,
    super.settings,
  })  : _parent = parent,
        _registry = registry,
        _builder = builder,
        _providers = providers,
        _title = title,
        _size = size,
        _ambient = ambient,
        _barrierColor = barrierColor,
        _barrierDismissible = barrierDismissible,
        _barrierLabel = barrierLabel {
    final created = _createDialogWindowController(
      parent: _parent,
      size: _size,
      title: _title,
      route: this,
    );
    _controller = created.controller;
    // Content-sized dialogs let the navigator shrink to the content instead
    // of filling the configured maximum window size. Fixed-size dialog
    // windows (Linux) should let the navigator fill that window.
    _shrinkWrapContent = created.contentSized;
  }

  final fw.BaseWindowController _parent;
  final fw.WindowRegistry _registry;
  final WidgetBuilder _builder;
  final List<SingleChildWidget> _providers;
  final String? _title;
  final Size _size;
  final _LdWindowAmbient _ambient;
  final Color? _barrierColor;
  final bool _barrierDismissible;
  final String? _barrierLabel;

  late final fw.BaseWindowController _controller;
  late final bool _shrinkWrapContent;
  late final List<OverlayEntry> _overlayEntries;
  fw.WindowEntry? _entry;
  bool _registerScheduled = false;
  bool _registered = false;
  bool _popping = false;
  bool _popped = false;
  bool _destroyed = false;
  bool _destroyScheduled = false;
  Size? _appliedContentSize;

  @override
  List<OverlayEntry> get overlayEntries => _overlayEntries;

  @override
  void install() {
    super.install();

    // In the parent window, cover the app with the same dismissible barrier an
    // overlay modal has. The dialog itself lives in a separate native window.
    _overlayEntries = <OverlayEntry>[
      OverlayEntry(
        builder: (BuildContext context) => ModalBarrier(
          dismissible: _barrierDismissible,
          onDismiss: () => popFromWindow(null),
          color: _barrierColor,
          semanticsLabel: _barrierLabel,
        ),
      ),
    ];

    final fw.WindowEntry entry = fw.WindowEntry(
      controller: _controller,
      builder: (windowContext) => _wrapWindowContent(
        windowContext,
        _providers,
        (context) {
          Widget content = ConstrainedBox(
            constraints: _dialogContentConstraints(_size),
            child: _builder(context),
          );
          if (_shrinkWrapContent && _controller is fw.DialogWindowController) {
            content = SizeReportingWidget(
              onSizeChange: _applyContentSize,
              child: content,
            );
          }
          return content;
        },
        onPop: popFromWindow,
        ambient: _ambient,
        shrinkWrap: _shrinkWrapContent,
        dismissOnEscape: _barrierDismissible,
      ),
    );
    _entry = entry;
    _registerScheduled = true;
    // `install` can run during a build (for example when a page-based route
    // is added through `Navigator.pages`). Registering notifies the
    // `WindowManager`, which must not happen while the tree is building.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _registerScheduled = false;
      if (_destroyed || _popped || _destroyScheduled) {
        return;
      }
      try {
        _registry.register(entry);
        _registered = true;
      } on UnsupportedError {
        _unregisterAndDestroy();
        return;
      }
      // Activate after the window content has rendered its first frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_destroyed && !_popped && !_destroyScheduled && !_controller.isDestroyed) {
          _activateController(_controller);
        }
      });
    });
  }

  /// Resizes a content-sized dialog window to the measured content while
  /// honoring the configured maximum dialog size.
  void _applyContentSize(Size size) {
    if (!_shrinkWrapContent || _destroyed || _popped || _destroyScheduled) {
      return;
    }
    final controller = _controller;
    if (controller.isDestroyed) {
      return;
    }
    final width = size.width <= 0 ? 1.0 : size.width.clamp(1.0, _size.width);
    final height = size.height <= 0 ? 1.0 : size.height.clamp(1.0, _size.height);
    final next = Size(width, height);
    if (next == _appliedContentSize) {
      return;
    }
    _appliedContentSize = next;
    try {
      if (controller is fw.DialogWindowController) {
        controller.setSize(next);
      }
    } on UnsupportedError {
      // Ignore: the feature is no longer enabled.
    }
  }

  void popFromWindow(Object? result) {
    if (_popping || _destroyed || _destroyScheduled) {
      return;
    }
    _popping = true;
    final navigator = this.navigator;
    if (navigator == null || !navigator.mounted) {
      _unregisterAndDestroy();
      return;
    }
    if (isCurrent) {
      navigator.pop(result);
    } else {
      final settings = this.settings;
      navigator.removeRoute(this, result);
      if (settings is Page<Object?>) {
        // `removeRoute` completes the route directly without notifying
        // `Navigator.onDidRemovePage`, unlike an imperative pop.
        navigator.widget.onDidRemovePage?.call(settings);
      }
    }
    if (!_popped) {
      // The navigator can decline a page-based pop (for example when a
      // custom `onPopPage` callback returns false). Allow a later close
      // request to try again.
      _popping = false;
    }
  }

  /// Handles the platform destroying the dialog window without a close request.
  ///
  /// For example, the parent window can be destroyed while a satellite dialog
  /// is open. Removing the route clears its barrier and completes the route
  /// future instead of leaving an orphaned route in the navigator.
  void handleWindowDestroyed() {
    if (_destroyed) {
      return;
    }
    if (_popping || _popped || _destroyScheduled) {
      _unregisterAndDestroy();
      return;
    }
    popFromWindow(null);
  }

  void _unregisterAndDestroy() {
    if (_destroyed || _destroyScheduled) {
      return;
    }
    _destroyScheduled = true;
    // Destroying the window unmounts the content rendered into it, which must
    // not happen while the navigator updates its history or while a pointer
    // event is being dispatched.
    Timer.run(_destroy);
  }

  void _destroy() {
    if (_destroyed) {
      return;
    }
    _destroyed = true;
    final entry = _entry;
    if (entry != null) {
      _entry = null;
      if (_registered && !_registerScheduled) {
        _registered = false;
        try {
          _registry.unregister(entry);
        } on UnsupportedError {
          // Ignore: the feature is no longer enabled.
        }
      }
    }
    try {
      if (!_controller.isDestroyed) {
        _controller.destroy();
      }
    } on UnsupportedError {
      // Ignore: the feature is no longer enabled.
    }
    _controller.dispose();
    _activateParentWindow();
  }

  /// Returns input focus to the window that opened this dialog.
  ///
  /// Closing a native dialog does not always make its parent window key again,
  /// which leaves the parent view unfocused and unable to receive keyboard
  /// input. Activating the parent restores the view focus event.
  void _activateParentWindow() {
    if (_parent.isDestroyed) {
      return;
    }
    _activateController(_parent);
  }

  @override
  void didComplete(T? result) {
    _popped = true;
    _unregisterAndDestroy();
    super.didComplete(result);
  }

  @override
  bool didPop(T? result) {
    final bool returnValue = super.didPop(result);
    if (returnValue) {
      // The route has no transition, so finish it synchronously instead of
      // waiting for an exit animation that never plays.
      navigator?.finalizeRoute(this);
    }
    return returnValue;
  }

  @override
  void dispose() {
    // The route is disposed while the navigator tree is being torn down or
    // while its overlay entries are unmounted. Destroying the native window
    // synchronously would remove the FlutterView from inside that teardown.
    _unregisterAndDestroy();
    super.dispose();
  }
}
