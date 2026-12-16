import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import 'package:liquid/router.dart';

import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_log/liquid_flutter_log.dart';
import 'package:liquid_flutter_window_utils/liquid_flutter_window_utils.dart';
import 'package:liquid_flutter_window_utils/screen_radius_defaults.dart';

import 'package:provider/provider.dart';

GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

final searchFocusNode = FocusNode();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoRouter.optionURLReflectsImperativeAPIs = true;

  // Window callbacks for macOS
  LdAppBarWidget.callbacks = LdWindowCallbacks(
    onClose: () {
      LiquidFlutterWindowUtils.instance.closeWindow();
    },
    onMinimize: () {
      LiquidFlutterWindowUtils.instance.minimizeWindow();
    },
    onMaximize: () {
      LiquidFlutterWindowUtils.instance.maximizeWindow();
    },
    onMove: () {
      LiquidFlutterWindowUtils.instance.startDragging();
    },
  );

  // Listen for window ready events
  LiquidFlutterWindowUtils.instance.windowReadyStream.listen((isReady) async {
    if (isReady) {
      // You can perform any initialization here that requires the window to be ready
      await LiquidFlutterWindowUtils.instance.configureWindow();
    }
  });

  final screenRadius = await getScreenRadius();

  runApp(LiquidExample(screenRadius: screenRadius));
}

class LiquidExample extends StatefulWidget {
  const LiquidExample({required this.screenRadius, super.key});

  final double screenRadius;

  @override
  State<LiquidExample> createState() => _LiquidExampleState();
}

class _LiquidExampleState extends State<LiquidExample> {
  /// One controller for the whole app, shared by the scope and the router.
  final LiquidLogController _logController = LiquidLogController();

  /// Records route transitions into the shared log.
  ///
  /// Router observers are constructed before the widget scope exists, so the
  /// controller is passed in explicitly.
  late final LiquidLogNavigatorObserver _logObserver = LiquidLogNavigatorObserver(controller: _logController);

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    unawaited(_logController.dispose());
    super.dispose();
  }

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return LiquidLogScope(
      controller: _logController,
      captureErrors: true,
      child: Provider<AppRouter>(
        create: (context) => AppRouter(observers: [_logObserver]),
        child: Builder(
          builder: (BuildContext context) {
            return CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () {
                  searchFocusNode.requestFocus();
                },
                const SingleActivator(LogicalKeyboardKey.keyK, control: true): () {
                  searchFocusNode.requestFocus();
                },
              },
              child: LdNotificationProvider(
                child: LdThemeProvider(
                  screenRadius: Future.value(widget.screenRadius),
                  windowMaximizedStream: LiquidFlutterWindowUtils.instance.windowMaximizedStream,
                  child: LdThemedAppBuilder(
                    appBuilder: (context, theme) {
                      // We use a root navigator because else our nested navigation will not work
                      var router = context.read<AppRouter>().router;

                      return MaterialApp.router(
                        localizationsDelegates: liquidLocalizationsDelegates,
                        locale: const Locale('en'),
                        title: 'Liquid Design Demo',
                        debugShowCheckedModeBanner: false,
                        theme: theme,
                        routerConfig: router,
                      );
                    },
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
