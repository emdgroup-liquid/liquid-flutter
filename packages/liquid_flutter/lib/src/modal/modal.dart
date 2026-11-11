import 'dart:math';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter/src/modal/sheet_dismiss.dart';
import 'package:liquid_flutter/src/modal/sheet_transition.dart';
import 'package:provider/provider.dart';

/// A Page implementation for use with GoRouter that displays an LdModal.
///
/// This replaces the deprecated LdModalPage class.
class LdModalPage<T> extends Page<T> {
  final LdModalRoute<T> Function(BuildContext context) builder;

  const LdModalPage({super.key, required this.builder});

  @override
  Route<T> createRoute(BuildContext context) {
    final route = builder(context);
    final nativeRoute = route.createNativeWindowRoute<T>(
      context,
      settings: this,
    );
    if (nativeRoute != null) {
      return nativeRoute;
    }
    // Ensure the route's settings is set to this Page for page-based navigation
    return LdModalRoute<T>(
      context: route.context,
      barrierDismissible: route.barrierDismissible,
      pageBuilder: route.pageBuilder,
      modalTypeMode: route.modalTypeMode,
      scaleParent: route.scaleParent,
      maintainState: route.maintainState,
      dialogSize: route.dialogSize,
      windowMode: route.windowMode,
      windowTitle: route.windowTitle,
      sheetBorderRadius: route.sheetBorderRadius,
      fixedDialogSize: route.fixedDialogSize,
      sheetAspectRatio: route.sheetAspectRatio,
      topGapRatio: route.topGapRatio,
      dialogBorderRadius: route.dialogBorderRadius,
      sheetBreakpoint: route.sheetBreakpoint,
      sheetInsets: route.sheetInsets,
      barrierLabel: route.barrierLabel ?? LiquidLocalizations.of(context).close,
      eventKey: route.eventKey,
      logEvents: route.logEvents,
      settings: this,
    );
  }
}

class LdModalRoute<T> extends PageRoute<T> {
  final BuildContext context;

  final String? _barrierLabel;

  final LdModalTypeMode modalTypeMode;

  final LdSize? dialogSize;

  /// Whether the modal may be rendered in a native desktop dialog window.
  final LdWindowMode windowMode;

  /// Optional title for the native dialog window.
  final String? windowTitle;

  final Size? fixedDialogSize;

  final double? sheetAspectRatio;

  final double? sheetBreakpoint;

  final bool? scaleParent;

  final BorderRadius? sheetBorderRadius;
  final BorderRadius? dialogBorderRadius;
  final EdgeInsets? sheetInsets;

  @override
  final bool maintainState;

  final Widget Function(BuildContext context) pageBuilder;

  final double topGapRatio;

  /// Explicit Component Identity for the modal lifecycle events.
  ///
  /// Takes precedence over [Route.settings]'s name and the nearest
  /// [LdEventIdentityScope]. Use it for modals without a route name.
  final String? eventKey;

  /// Whether this modal emits opened/closed navigation events.
  ///
  /// When `null`, the nearest [LdEventScope]'s configuration is used.
  final bool? logEvents;

  LdModalRoute({
    required this.context,
    super.barrierDismissible = true,
    required this.pageBuilder,
    this.modalTypeMode = LdModalTypeMode.auto,
    this.scaleParent = true,
    this.maintainState = true,
    this.dialogSize,
    this.windowMode = LdWindowMode.auto,
    this.windowTitle,
    this.sheetBorderRadius,
    this.fixedDialogSize,
    this.sheetAspectRatio,
    this.dialogBorderRadius,
    this.sheetBreakpoint,
    this.sheetInsets,
    this.topGapRatio = 0.08,
    this.eventKey,
    this.logEvents,
    String? barrierLabel,
    super.settings,
  }) : _barrierLabel = barrierLabel;

  /// Component Identity resolved when the route is opened, reused on close so
  /// both lifecycle events carry the same stable identity.
  String? _logIdentity;

  /// Route context resolved when the route is opened, reused on close.
  String? _logRoute;

  bool _logOpenedEmitted = false;
  bool _logClosedEmitted = false;

  /// The modal route name, or `null` when it has no stable name.
  String? get _logRouteName {
    final name = settings.name;
    return name == null || name.isEmpty ? null : name;
  }

  String? _resolveLogRoute() {
    final routeName = _logRouteName;
    if (routeName != null) {
      return routeName;
    }
    final launchingContext = context.mounted ? context : navigator?.context;
    if (launchingContext == null) {
      return null;
    }
    final enclosingName = ModalRoute.of(launchingContext)?.settings.name;
    return enclosingName == null || enclosingName.isEmpty ? null : enclosingName;
  }

  String? _resolveLogIdentity() {
    final key = eventKey;
    if (key != null && key.isNotEmpty) {
      return key;
    }
    final routeName = _logRouteName;
    if (routeName != null) {
      return routeName;
    }
    return context.mounted ? LdEventIdentityScope.maybeIdOf(context) : null;
  }

  BuildContext? _resolveLogContext() {
    if (context.mounted && LdEventScope.maybeOf(context) != null) {
      return context;
    }
    final navigatorContext = navigator?.context;
    if (navigatorContext != null && navigatorContext.mounted && LdEventScope.maybeOf(navigatorContext) != null) {
      return navigatorContext;
    }
    return null;
  }

  void _logLifecycle(String action) {
    final identity = _logIdentity;
    if (identity == null) {
      return;
    }
    final logContext = _resolveLogContext();
    if (logContext == null) {
      return;
    }

    LdLog.interaction(
      logContext,
      action: action,
      componentType: 'modal',
      category: 'navigation',
      eventKey: identity,
      route: _logRoute,
      logEvents: logEvents,
    );
  }

  void _emitOpened() {
    if (_logOpenedEmitted) {
      return;
    }
    _logOpenedEmitted = true;
    _logIdentity = _resolveLogIdentity();
    _logRoute = _resolveLogRoute();
    _logLifecycle('opened');
  }

  void _emitClosed() {
    if (_logClosedEmitted || !_logOpenedEmitted) {
      return;
    }
    _logClosedEmitted = true;
    _logLifecycle('closed');
  }

  @override
  void didAdd() {
    super.didAdd();
    _emitOpened();
  }

  @override
  TickerFuture didPush() {
    final future = super.didPush();
    _emitOpened();
    return future;
  }

  @override
  void didReplace(Route<dynamic>? oldRoute) {
    super.didReplace(oldRoute);
    _emitOpened();
  }

  @override
  void didComplete(T? result) {
    _emitClosed();
    super.didComplete(result);
  }

  @override
  Color? get barrierColor {
    final theme = LdTheme.of(navigator!.context);
    return theme.palette.neutral.shades[8].withAlpha(150);
  }

  @override
  String? get barrierLabel {
    return _barrierLabel;
  }

  static bool hasParentSheet(BuildContext context) {
    final modalRouteInfo = Provider.of<LdModalRouteInfo?>(context, listen: false);
    if (modalRouteInfo != null) {
      return modalRouteInfo.isSheet;
    }
    final modalRoute = ModalRoute.of(context);
    return modalRoute is LdModalRoute;
  }

  Future<T?> show(BuildContext context, {bool useRootNavigator = false}) {
    final navigator = useRootNavigator ? Navigator.of(context, rootNavigator: true) : Navigator.of(context);
    final nativeRoute = createNativeWindowRoute<T>(context, settings: settings);
    if (nativeRoute != null) {
      return navigator.push<T>(nativeRoute);
    }
    return navigator.push<T>(this);
  }

  /// Creates a route that renders this modal in a native desktop dialog window.
  ///
  /// Returns `null` when windowing is unavailable, when the platform is not a
  /// supported desktop platform, or when this route should render as a sheet.
  /// Callers must fall back to pushing this route directly.
  Route<R>? createNativeWindowRoute<R>(
    BuildContext context, {
    RouteSettings? settings,
  }) {
    if (windowMode == LdWindowMode.disabled) {
      return null;
    }
    final adapter = LdWindowingScope.maybeAdapter(context);
    if (adapter == null) {
      return null;
    }
    final screenSize = MediaQuery.sizeOf(context);
    if (_shouldBeSheet(
      BoxConstraints(maxWidth: screenSize.width, maxHeight: screenSize.height),
    )) {
      return null;
    }

    final notifications = LdNotificationsController.maybeOf(context);
    final surfaceInfo = LdSurfaceInfo.maybeOf(context);
    try {
      return adapter.createDialogRoute<R>(
        context: context,
        size: _configuredDialogSize(context),
        title: windowTitle,
        settings: settings ?? this.settings,
        providers: [
          ListenableProvider<LdTheme>.value(value: LdTheme.of(context)),
          if (notifications != null)
            ListenableProvider<LdNotificationsController>.value(
              value: notifications,
            ),
          if (surfaceInfo != null) Provider<LdSurfaceInfo>.value(value: surfaceInfo),
        ],
        builder: _buildWindowContent,
      );
    } on UnsupportedError {
      return null;
    }
  }

  Size _configuredDialogSize(BuildContext context) {
    final availableSize = MediaQuery.sizeOf(context);
    late Size configuredSize;
    switch (dialogSize ?? LdSize.m) {
      case LdSize.xs:
        configuredSize = const Size(400, 300);
      case LdSize.s:
        configuredSize = const Size(300, 400);
      case LdSize.m:
        configuredSize = const Size(500, 500);
      case LdSize.l:
        configuredSize = const Size(900, 700);
    }
    if (fixedDialogSize != null) {
      configuredSize = fixedDialogSize!;
    }
    final minPadding = LdTheme.of(context).pad(size: LdSize.l);
    return Size(
      configuredSize.width.clamp(
        0.0,
        availableSize.width - minPadding.horizontal,
      ),
      configuredSize.height.clamp(
        0.0,
        availableSize.height - minPadding.vertical,
      ),
    );
  }

  Widget _buildWindowContent(BuildContext context) {
    final theme = LdTheme.of(context);
    return ColoredBox(
      color: theme.background,
      child: LdAppBarConfigProvider(
        config: LdAppBarConfig(
          scrollBehavior: LdAppBarScrollBehavior.static,
          attachedMode: LdAppBarAttachedMode.attached,
        ),
        child: Provider.value(
          value: LdModalRouteInfo(isSheet: false),
          child: Provider.value(
            value: LdAppBarMetrics.reset(context),
            child: Builder(builder: pageBuilder),
          ),
        ),
      ),
    );
  }

  /// Determines if this route should behave as a sheet based on modalTypeMode and screen size.
  bool _shouldBeSheet(BoxConstraints constraints) {
    return switch (modalTypeMode) {
      LdModalTypeMode.sheet => true,
      LdModalTypeMode.dialog => false,
      LdModalTypeMode.auto => _autoShowsSheet(constraints),
    };
  }

  bool _autoShowsSheet(BoxConstraints constraints) {
    final breakpoint = sheetBreakpoint ?? 900;
    return constraints.maxWidth < breakpoint;
  }

  double _topPadding(BuildContext context) {
    final maxWidth = MediaQuery.widthOf(context);
    final maxHeight = MediaQuery.heightOf(context);
    var topPadding = maxHeight * topGapRatio;
    if (sheetAspectRatio != null) {
      final desiredHeight = maxWidth / sheetAspectRatio!;
      final finalHeight = desiredHeight.clamp(0, maxHeight);

      return maxHeight - finalHeight;
    }

    // Adjust for view padding
    topPadding = max(topPadding, MediaQuery.of(context).padding.top);
    return topPadding;
  }

  /// Builds content for sheet mode with top gap and rounded corners.
  ///
  /// The sheet is bottom-anchored and shrinks to fit its child's intrinsic
  /// height; if the child wants more vertical space (e.g. an [LdScaffold] or
  /// any expanding widget) the sheet grows up to the cap derived from
  /// [topGapRatio] / [sheetAspectRatio].
  ///
  /// [pageBuilder] runs under [LdModalAppBarMetricsScope] and a reset
  /// [MediaQuery] (padding cleared) so sheet content does not inherit shell/tab
  /// app-bar metrics or patched padding from nested navigators.
  Widget _buildSheetContent(
    BuildContext context,
    Widget Function(BuildContext context) pageBuilder,
  ) {
    final theme = LdTheme.of(context);
    final mediaQuery = MediaQuery.of(context);
    final double topPadding = _topPadding(context);
    final double maxSheetHeight = (mediaQuery.size.height - topPadding).clamp(
      0.0,
      mediaQuery.size.height,
    );
    final BorderRadius effectiveBorderRadius =
        sheetBorderRadius ?? theme.radius(LdSize.l).copyWith(bottomLeft: Radius.zero, bottomRight: Radius.zero);
    final AnimationController? sheetController = controller;

    Widget sheet = Container(
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        borderRadius: effectiveBorderRadius,
        border: Border.all(
          color: theme.border,
          width: theme.borderWidth,
          strokeAlign: BorderSide.strokeAlignOutside,
        ),
      ),
      child: CupertinoUserInterfaceLevel(
        data: CupertinoUserInterfaceLevelData.elevated,
        child: LdSheetScrollDismissListener(
          enabled: barrierDismissible,
          routeAnimation: sheetController ?? const AlwaysStoppedAnimation<double>(1.0),
          child: Builder(builder: pageBuilder),
        ),
      ),
    );

    if (barrierDismissible && sheetController != null) {
      sheet = _LdSheetDragGestureDetector<T>(
        route: this,
        controller: sheetController,
        child: sheet,
      );
    }

    return Padding(
      padding: mediaQuery.padding.copyWith(bottom: 0),
      child: MediaQuery(
        data: mediaQuery.copyWith(
          padding: mediaQuery.padding.copyWith(top: 0),
          viewPadding: mediaQuery.viewPadding.copyWith(top: 0),
          viewInsets: mediaQuery.viewInsets.copyWith(top: 0),
        ),
        child: Builder(
          builder: (context) {
            return Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxSheetHeight),
                child: Container(
                  margin: sheetInsets,
                  child: Provider.value(
                    value: LdAppBarMetrics.reset(context),
                    child: LdAppBarConfigProvider(
                      config: LdAppBarConfig(
                        scrollBehavior: LdAppBarScrollBehavior.static,
                      ),
                      child: sheet,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Builds content for dialog mode with centered positioning.
  Widget _buildDialogContent(
    BuildContext context,
    Widget Function(BuildContext context) pageBuilder,
  ) {
    final theme = LdTheme.of(context);
    final availableSize = MediaQuery.sizeOf(context);
    late Size configuredSize;

    // Determine size based on dialogSize parameter or default to medium
    final size = dialogSize ?? LdSize.m;
    switch (size) {
      case LdSize.xs:
        configuredSize = const Size(400, 300);
        break;
      case LdSize.s:
        configuredSize = const Size(300, 400);
        break;
      case LdSize.m:
        configuredSize = const Size(500, 500);
        break;
      case LdSize.l:
        configuredSize = const Size(900, 700);
        break;
    }

    // Override with fixedDialogSize if provided
    if (fixedDialogSize != null) {
      configuredSize = fixedDialogSize!;
    }

    final minPadding = theme.pad(size: LdSize.l);

    double maxWidth = configuredSize.width.clamp(
      0.0,
      availableSize.width - minPadding.horizontal,
    );
    double maxHeight = configuredSize.height.clamp(
      0.0,
      availableSize.height - minPadding.vertical,
    );

    final mediaQuery = MediaQuery.of(context);
    return Padding(
      padding: mediaQuery.padding.copyWith(bottom: 0, top: 0),
      child: MediaQuery.removePadding(
        context: context,
        removeTop: true,
        removeLeft: true,
        removeRight: true,
        removeBottom: true,
        child: Builder(
          builder: (context) {
            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: 0,
                  maxWidth: maxWidth,
                  minHeight: 0,
                  maxHeight: maxHeight,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: dialogBorderRadius ?? theme.radius(LdSize.m),
                    border: Border.all(
                      color: theme.stroke,
                      width: LdTheme.of(context).borderWidth,
                      strokeAlign: BorderSide.strokeAlignOutside,
                    ),
                  ),
                  clipBehavior: Clip.hardEdge,
                  child: Provider.value(
                    value: LdAppBarMetrics.reset(context),
                    child: Builder(builder: pageBuilder),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    // Sized from MediaQuery rather than a LayoutBuilder, as the delegated
    // transition already does. A route's content is re-inflated whenever a
    // second route starts covering it, because the delegated transition is
    // wrapped around it; doing that inside a layout callback is what trips
    // "a _RenderLayoutBuilder was mutated in _RenderLayoutBuilder.performLayout"
    // once an OverlayPortal in the page adopts its deferred child.
    final bool isSheet = _shouldBeSheet(_screenConstraints(context));
    final modalRouteInfo = LdModalRouteInfo(isSheet: isSheet);

    return Provider.value(
      value: modalRouteInfo,
      child: LdAppBarConfigProvider(
        config: LdAppBarConfig(
          scrollBehavior: LdAppBarScrollBehavior.static,
          attachedMode: LdAppBarAttachedMode.attached,
        ),
        child: switch (isSheet) {
          true => _buildSheetContent(context, pageBuilder),
          false => _buildDialogContent(context, pageBuilder),
        },
      ),
    );
  }

  /// The full screen as constraints, for the sheet/dialog decision.
  static BoxConstraints _screenConstraints(BuildContext context) {
    final Size screenSize = MediaQuery.sizeOf(context);
    return BoxConstraints(maxWidth: screenSize.width, maxHeight: screenSize.height);
  }

  /// Builds transitions for sheet mode using CupertinoSheetTransition.
  Widget _buildSheetTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final bool linearTransition = popGestureInProgress;

    // The drag-to-dismiss gesture detector is mounted inside the sheet
    // content (see [_buildSheetContent]) so it wraps only the visible sheet.
    return LdModalSheetTransition(
      topGap: topGapRatio,
      primaryRouteAnimation: animation,
      secondaryRouteAnimation: secondaryAnimation,
      linearTransition: linearTransition,
      child: child,
    );
  }

  /// Builds transitions for dialog mode using fade and scale.
  Widget _buildDialogTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Drive tweens then dispose: [CurvedAnimation] adds a status listener on
    // [animation], and [buildTransitions] can run every frame.
    final curvedAnimation = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeIn,
    );
    final Animation<double> opacityAnimation = curvedAnimation.drive(
      Tween<double>(begin: 0, end: 1),
    );
    final Animation<double> scaleAnimation = curvedAnimation.drive(
      Tween<double>(begin: 0.8, end: 1.0),
    );
    curvedAnimation.dispose();

    return FadeTransition(
      opacity: opacityAnimation,
      child: ScaleTransition(scale: scaleAnimation, child: child),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // See buildPage: deciding this under a LayoutBuilder puts the re-inflation
    // that comes with being covered inside a layout callback.
    if (_shouldBeSheet(_screenConstraints(context))) {
      return _buildSheetTransitions(context, animation, secondaryAnimation, child);
    }
    return _buildDialogTransitions(context, animation, secondaryAnimation, child);
  }

  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) {
    // Allow transitions to other modal routes (CupertinoSheetRoute or LdModalRoute in sheet/dialog mode)
    // The delegated transition will handle the actual transition coordination
    return nextRoute is CupertinoSheetRoute || nextRoute is LdModalRoute;
  }

  // Constants for dialog stacking behavior (matching sheet behavior)
  static const double _kDialogScaleFactor = 0.0835;
  static final Animatable<double> _kDialogScaleTween = Tween<double>(
    begin: 1.0,
    end: 1.0 - _kDialogScaleFactor,
  );
  static final Animatable<Offset> _kDialogMidUpTween = Tween<Offset>(
    begin: Offset.zero,
    end: const Offset(0.0, -0.1),
  );

  /// Delegated transition for dialog mode that scales down and moves up when covered.
  static Widget _delegatedDialogSecondaryTransition(
    Animation<double> secondaryAnimation,
    Widget? child,
  ) {
    const Curve curve = Curves.linearToEaseOut;
    const Curve reverseCurve = Curves.easeInToLinear;
    final CurvedAnimation curvedAnimation = CurvedAnimation(
      curve: curve,
      reverseCurve: reverseCurve,
      parent: secondaryAnimation,
    );

    final Animation<Offset> slideAnimation = curvedAnimation.drive(
      _kDialogMidUpTween,
    );
    final Animation<double> scaleAnimation = curvedAnimation.drive(
      _kDialogScaleTween,
    );
    curvedAnimation.dispose();

    return SlideTransition(
      position: slideAnimation,
      transformHitTests: false,
      child: ScaleTransition(
        scale: scaleAnimation,
        filterQuality: FilterQuality.medium,
        alignment: Alignment.topCenter,
        child: child,
      ),
    );
  }

  /// Creates a delegated transition builder that checks if this route is a dialog.
  DelegatedTransitionBuilder _createDelegatedTransition() {
    final LdModalRoute route = this;
    return (
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
      bool allowSnapshotting,
      Widget? child,
    ) {
      // Determine dialog mode based on current MediaQuery instead of LayoutBuilder
      final Size screenSize = MediaQuery.sizeOf(context);
      final BoxConstraints constraints = BoxConstraints(
        maxWidth: screenSize.width,
        maxHeight: screenSize.height,
      );
      final bool isDialog = !route._shouldBeSheet(constraints);
      final modalRoute = ModalRoute.of(context);
      final parentIsModal = modalRoute is LdModalRoute;

      if (route.scaleParent == false) {
        return child ?? const SizedBox.shrink();
      }

      // Deliberately not gated on `secondaryAnimation.isDismissed`. Handing a
      // dialog the sheet transition while it rests and a different tree once it
      // is covered changes the shape of the tree, so the covered page gets
      // re-inflated rather than updated - which reparents its GlobalKey'd
      // subtrees and lets an OverlayPortal adopt its deferred child mid-layout.
      // Both dialog tweens start at identity, so resting looks unchanged.
      if (isDialog) {
        if (!parentIsModal) {
          return child ?? const SizedBox.shrink();
        }
        // Apply dialog stacking transition
        return _delegatedDialogSecondaryTransition(secondaryAnimation, child);
      }

      // Sheets keep the sheet transition in every state.
      return LdModalSheetTransition.delegateTransition(
        context,
        animation,
        secondaryAnimation,
        allowSnapshotting,
        child,
      );
    };
  }

  @override
  DelegatedTransitionBuilder? get delegatedTransition {
    // Provide delegated transition for both sheet and dialog modes
    return _createDelegatedTransition();
  }

  @override
  bool get opaque => false;

  @override
  Duration get transitionDuration {
    // Match CupertinoSheetRoute duration for sheet mode
    // Default to dialog duration, will be effectively longer for sheets due to transition
    return const Duration(milliseconds: 500);
  }
}

/// Gesture detector for drag-to-dismiss on sheet routes.
class _LdSheetDragGestureDetector<T> extends StatefulWidget {
  const _LdSheetDragGestureDetector({
    required this.route,
    required this.controller,
    required this.child,
  });

  final LdModalRoute<T> route;
  final AnimationController controller;
  final Widget child;

  @override
  State<_LdSheetDragGestureDetector<T>> createState() => _LdSheetDragGestureDetectorState<T>();
}

class _LdSheetDragGestureDetectorState<T> extends State<_LdSheetDragGestureDetector<T>> {
  LdSheetDragController? _dragController;
  late VerticalDragGestureRecognizer _recognizer;

  @override
  void initState() {
    super.initState();
    _recognizer = VerticalDragGestureRecognizer(debugOwner: this)
      ..onStart = _handleDragStart
      ..onUpdate = _handleDragUpdate
      ..onEnd = _handleDragEnd
      ..onCancel = _handleDragCancel;
  }

  @override
  void dispose() {
    _recognizer.dispose();
    if (_dragController != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_dragController?.navigator.mounted ?? false) {
          _dragController?.navigator.didStopUserGesture();
        }
        _dragController = null;
      });
    }
    super.dispose();
  }

  void _handleDragStart(DragStartDetails details) {
    assert(mounted);
    assert(_dragController == null);
    _dragController = LdSheetDragController(
      navigator: widget.route.navigator!,
      controller: widget.controller,
      getIsCurrent: () => widget.route.isCurrent,
      getIsActive: () => widget.route.isActive,
    );
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    assert(mounted);
    assert(_dragController != null);
    final double sheetHeight = LdSheetDismissHeight.maybeOf(context) ?? context.size?.height ?? 0;
    if (sheetHeight <= 0) return;

    _dragController!.dragUpdate(details.primaryDelta! / sheetHeight);
  }

  void _handleDragEnd(DragEndDetails details) {
    assert(mounted);
    assert(_dragController != null);
    final double sheetHeight = LdSheetDismissHeight.maybeOf(context) ?? context.size?.height ?? 0;
    if (sheetHeight <= 0) {
      _dragController = null;
      return;
    }

    final double velocity = details.velocity.pixelsPerSecond.dy / sheetHeight;
    _dragController!.dragEnd(velocity);
    _dragController = null;
  }

  void _handleDragCancel() {
    assert(mounted);
    // The scroll-dismiss listener owns downward pulls at scroll top. Do not
    // snap the route animation back when this recognizer loses the arena.
    if (_dragController != null) {
      _dragController!.navigator.didStopUserGesture();
      _dragController = null;
    }
  }

  void _handlePointerDown(PointerDownEvent event) {
    final bool canDismiss = widget.route.barrierDismissible;
    if (!canDismiss) {
      return;
    }

    if (ldSheetPrimaryScrollIsAtTop(context)) {
      return;
    }

    _recognizer.addPointer(event);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double? sheetHeight =
            constraints.hasBoundedHeight && constraints.maxHeight.isFinite ? constraints.maxHeight : null;

        return LdSheetDismissHeight(
          sheetHeight: sheetHeight,
          child: Listener(
            onPointerDown: _handlePointerDown,
            behavior: HitTestBehavior.translucent,
            child: widget.child,
          ),
        );
      },
    );
  }
}

class LdModalRouteInfo {
  final bool isSheet;
  LdModalRouteInfo({required this.isSheet});
}

extension LdModalRouteExtension on BuildContext {
  /// Whether this context is inside an [LdModalRoute].
  bool get isInLdModal {
    if (watch<LdModalRouteInfo?>() != null) {
      return true;
    }
    final modalRoute = ModalRoute.of(this);
    return modalRoute is LdModalRoute;
  }

  bool get isInSheet {
    return watch<LdModalRouteInfo?>()?.isSheet ?? false;
  }
}
