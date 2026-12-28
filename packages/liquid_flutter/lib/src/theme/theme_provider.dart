import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter/src/feedback/feedback_dispatch.dart';
import 'package:provider/provider.dart';

enum LdThemeBrightnessMode {
  auto,
  light,
  dark,
}

/// Provides a theme to all the components in the widget tree
/// Theme can be accessed using LdTheme.of(context)
class LdThemeProvider extends StatefulWidget {
  final Widget child;
  final LdTheme? theme;

  final LdThemeBrightnessMode brightnessMode;

  final LdThemeSize? size;
  final LdPlatform? platform;

  /// The dark palette to use when [autoBrightness] is true defaults to [deepOcean]
  final LdPalette? darkPalette;

  /// The light palette to use when [autoBrightness] is true defaults to [ocean]
  final LdPalette? lightPalette;

  /// If true the theme will change based on the type of the device
  /// will use LdThemeSize.m on mobile and LdThemeSize.s on desktop

  /// Screen corner radius in logical pixels for device or window chrome.
  final Future<double>? screenRadius;

  /// When this stream emits `true`, [screenRadius] is overridden to `0` (e.g. maximized desktop window).
  final Stream<bool>? windowMaximizedStream;

  /// Applies a window decoration to the theme if the platform is macOS
  final bool applyWindowDecoration;

  /// Optional feedback configuration applied to the provided [LdTheme].
  ///
  /// Feedback configuration is not a visual concern, so updating it does not
  /// notify theme listeners or trigger widget rebuilds.
  final LdFeedbackConfig? feedbackConfig;

  /// Optional feedback backend provided to the subtree.
  ///
  /// Defaults to [HapticFeedbackBackend] gated by the effective platform when
  /// omitted.
  final LdFeedbackBackend? feedbackBackend;

  const LdThemeProvider({
    required this.child,
    super.key,
    this.theme,
    this.brightnessMode = LdThemeBrightnessMode.auto,
    this.darkPalette,
    this.lightPalette,
    this.screenRadius,
    this.windowMaximizedStream,
    this.applyWindowDecoration = true,
    this.size,
    this.platform,
    this.feedbackConfig,
    this.feedbackBackend,
  });

  @override
  State<LdThemeProvider> createState() => _LdThemeProviderState();
}

class _LdThemeProviderState extends State<LdThemeProvider> with WidgetsBindingObserver {
  final LdLocationLockRegistry _locationLockRegistry = LdLocationLockRegistry();
  final LdTooltipWarmthRegistry _tooltipWarmthRegistry = LdTooltipWarmthRegistry();

  LdPalette? _palette;

  LdThemeSize? _themeSize;
  LdTheme? _createdTheme;

  LdPalette get _darkPalette => widget.darkPalette ?? shadDefaultDark;
  LdPalette get _lightPalette => widget.lightPalette ?? shadDefault;
  LdTheme get _theme => widget.theme ?? _createdTheme!;

  late LdFeedbackBackend _feedbackBackend;

  LdNotificationsController? _notificationController;
  late final LdNotificationHapticDispatcher _notificationDispatcher = _dispatchNotificationHaptic;

  /// Underlying theme feedback config preserved while [widget.feedbackConfig]
  /// overrides it.
  LdFeedbackConfig _baseFeedbackConfig = const LdFeedbackConfig();
  bool _hasFeedbackOverride = false;

  double? _baseScreenRadius;
  bool _isWindowMaximized = false;
  StreamSubscription<bool>? _windowMaximizedSubscription;

  @override
  void initState() {
    super.initState();

    if (widget.theme == null) {
      _createdTheme = LdTheme();
    }
    _palette = _theme.palette;
    _themeSize = _theme.themeSize;
    _feedbackBackend = _resolveFeedbackBackend();
    _applyFeedbackConfig();
    _theme.addListener(themeChanged);
    WidgetsBinding.instance.addObserver(this);

    _applyScreenRadius();
    _listenToWindowMaximizedStream();
    _runAfterFrame(_applyInitialTheme);
  }

  void _runAfterFrame(VoidCallback callback) {
    if (!mounted) {
      return;
    }

    final phase = SchedulerBinding.instance.schedulerPhase;
    final shouldDefer = switch (phase) {
      SchedulerPhase.idle || SchedulerPhase.postFrameCallbacks => false,
      _ => true,
    };

    if (!shouldDefer) {
      callback();
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      callback();
    });
  }

  void _applyInitialTheme() {
    _applyPlatformOverride();
    _applyBrightness();
    _applyThemeSize();
  }

  LdFeedbackBackend _resolveFeedbackBackend() {
    return widget.feedbackBackend ?? HapticFeedbackBackend(platform: widget.platform ?? _theme.platform);
  }

  void _refreshDefaultFeedbackBackend() {
    if (widget.feedbackBackend != null) {
      return;
    }
    final current = _feedbackBackend;
    if (current is HapticFeedbackBackend && current.platform == (widget.platform ?? _theme.platform)) {
      return;
    }
    _feedbackBackend = _resolveFeedbackBackend();
  }

  void _applyFeedbackConfig() {
    final override = widget.feedbackConfig;
    if (override != null) {
      if (!_hasFeedbackOverride) {
        _baseFeedbackConfig = _theme.feedbackConfig;
        _hasFeedbackOverride = true;
      }
      if (_theme.feedbackConfig != override) {
        _theme.feedbackConfig = override;
      }
      return;
    }
    if (!_hasFeedbackOverride) {
      return;
    }
    _hasFeedbackOverride = false;
    if (_theme.feedbackConfig != _baseFeedbackConfig) {
      _theme.feedbackConfig = _baseFeedbackConfig;
    }
  }

  void _applyScreenRadius() {
    final screenRadius = widget.screenRadius;
    if (screenRadius == null) {
      return;
    }
    screenRadius.then((radius) {
      if (!mounted) {
        return;
      }
      _baseScreenRadius = radius;
      _updateEffectiveScreenRadius();
    });
  }

  void _listenToWindowMaximizedStream() {
    final stream = widget.windowMaximizedStream;
    if (stream == null) {
      return;
    }
    _windowMaximizedSubscription = stream.listen((isMaximized) {
      if (!mounted) {
        return;
      }
      _isWindowMaximized = isMaximized;
      _updateEffectiveScreenRadius();
    });
  }

  void _updateEffectiveScreenRadius() {
    final base = _baseScreenRadius;
    if (base == null) {
      return;
    }
    final effective = _isWindowMaximized ? 0.0 : base;
    _runAfterFrame(() {
      if (_theme.screenRadius == effective) {
        return;
      }
      _theme.screenRadius = effective;
      // [_windowDecoration] lives in this State's build; theme listeners alone do not rebuild it.
      setState(() {});
    });
  }

  @override
  void didChangePlatformBrightness() {
    super.didChangePlatformBrightness();
    _applyBrightness();
  }

  void _applyBrightness() {
    final targetPalette = switch (widget.brightnessMode) {
      LdThemeBrightnessMode.auto =>
        WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark ? _darkPalette : _lightPalette,
      LdThemeBrightnessMode.light => _lightPalette,
      LdThemeBrightnessMode.dark => _darkPalette,
    };

    if (_theme.palette == targetPalette) {
      return;
    }
    _theme.setPalette(targetPalette);
  }

  void _applyThemeSize() {
    final targetThemeSize = widget.size ??
        switch (_theme.platform.isDesktop) {
          true => LdThemeSize.s,
          false => LdThemeSize.m,
        };

    if (_theme.themeSize == targetThemeSize) {
      return;
    }
    _theme.setThemeSize(targetThemeSize);
  }

  void _applyPlatformOverride() {
    final platform = widget.platform;
    if (platform == null || _theme.platform == platform) {
      return;
    }
    _theme.platform = platform;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncNotificationDispatcher();
  }

  void _syncNotificationDispatcher() {
    final controller = LdNotificationsController.maybeOf(context);
    if (identical(controller, _notificationController)) {
      return;
    }
    _notificationController?.detachNotificationHapticDispatcher(_notificationDispatcher);
    _notificationController = controller;
    controller?.attachNotificationHapticDispatcher(_notificationDispatcher);
  }

  void _dispatchNotificationHaptic(HapticsType type, bool foreground) {
    if (!mounted) {
      return;
    }
    final themeConfig = _theme.feedbackConfig;
    final effectiveConfig = themeConfig.copyWith(
      hapticsEnabled: themeConfig.hapticsEnabled && foreground,
    );
    unawaited(
      ldDispatchDirectHapticWithBackend(
        _feedbackBackend,
        type,
        effectiveConfig,
      ),
    );
  }

  @override
  void didUpdateWidget(covariant LdThemeProvider oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncNotificationDispatcher();

    if (oldWidget.theme != widget.theme) {
      oldWidget.theme?.removeListener(themeChanged);
      widget.theme?.addListener(themeChanged);
      _palette = _theme.palette;
      _themeSize = _theme.themeSize;
      _hasFeedbackOverride = false;
    }

    if (oldWidget.theme != widget.theme || oldWidget.feedbackConfig != widget.feedbackConfig) {
      _applyFeedbackConfig();
    }

    final didThemeInputsChange = oldWidget.brightnessMode != widget.brightnessMode ||
        oldWidget.size != widget.size ||
        oldWidget.platform != widget.platform;

    if (didThemeInputsChange) {
      _runAfterFrame(_applyInitialTheme);
    }

    if (oldWidget.feedbackBackend != widget.feedbackBackend ||
        oldWidget.platform != widget.platform ||
        oldWidget.theme != widget.theme) {
      _feedbackBackend = _resolveFeedbackBackend();
    }

    if (oldWidget.screenRadius != widget.screenRadius) {
      _baseScreenRadius = null;
      _applyScreenRadius();
    }

    if (oldWidget.windowMaximizedStream != widget.windowMaximizedStream) {
      _windowMaximizedSubscription?.cancel();
      _isWindowMaximized = false;
      _listenToWindowMaximizedStream();
      _updateEffectiveScreenRadius();
    }
  }

  @override
  void dispose() {
    _notificationController?.detachNotificationHapticDispatcher(_notificationDispatcher);
    _notificationController = null;
    _theme.removeListener(themeChanged);
    WidgetsBinding.instance.removeObserver(this);
    _windowMaximizedSubscription?.cancel();
    _locationLockRegistry.dispose();
    _tooltipWarmthRegistry.dispose();
    _createdTheme?.dispose();
    super.dispose();
  }

  void themeChanged() async {
    _refreshDefaultFeedbackBackend();
    final paletteChanged = _palette != _theme.palette;
    final sizeChanged = _themeSize != _theme.themeSize;

    if (paletteChanged || sizeChanged) {
      _palette = _theme.palette;
      _themeSize = _theme.themeSize;
    }

    // Values this State derives from the theme — the window decoration and the
    // [LdAdaptiveRadius] handed to the subtree — are produced in `build`, which
    // is not itself a theme dependent. Rebuild so changes such as switching to
    // a sharp (zero) radius config are reflected immediately.
    if (mounted) {
      _runAfterFrame(() {
        if (mounted) {
          setState(() {});
        }
      });
    }
  }

  BoxDecoration? get _windowDecoration {
    if (widget.applyWindowDecoration && _theme.platform == LdPlatform.macos) {
      return BoxDecoration(
        color: _theme.background,
        borderRadius: BorderRadius.circular(
          min(_theme.screenRadius, _theme.radiusSize(LdSize.l)),
        ),
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final windowDecoration = _windowDecoration;
    return Provider<LdFeedbackBackend>.value(
      value: _feedbackBackend,
      child: ChangeNotifierProvider<LdLocationLockRegistry>.value(
        value: _locationLockRegistry,
        child: ChangeNotifierProvider<LdTooltipWarmthRegistry>.value(
          value: _tooltipWarmthRegistry,
          child: Container(
            decoration: windowDecoration,
            clipBehavior: windowDecoration != null ? Clip.hardEdge : Clip.none,
            child: Provider.value(
              value: LdSurfaceInfo(isSurface: false),
              child: Provider.value(
                value: LdAdaptiveRadius.fromTheme(_theme, context),
                child: ChangeNotifierProvider.value(
                  value: _theme,
                  builder: (context, child) {
                    return Directionality(
                      textDirection: TextDirection.ltr,
                      child: DefaultTextStyle.merge(
                        style: ldBuildTextStyle(
                          _theme,
                          LdTextType.paragraph,
                          LdSize.m,
                        ),
                        child: child!,
                      ),
                    );
                  },
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
