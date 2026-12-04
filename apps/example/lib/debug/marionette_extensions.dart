import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:marionette_flutter/marionette_flutter.dart';

/// Registers app-specific Marionette tools for the example app.
///
/// Only call this in debug builds, after the Marionette binding is initialized.
/// The extension is schema-bearing, so the MCP server exposes it as a
/// first-class tool (`app_navigation_go_to`) instead of hiding it behind
/// `call_custom_extension`.
void registerExampleMarionetteExtensions(GoRouter router) {
  if (!kDebugMode) return;

  registerMarionetteExtension(
    name: "appNavigation.goTo",
    description:
        "Change the example app's route with GoRouter. Use push=true to keep the "
        "current route on the stack (for detail routes); otherwise the stack is replaced.",
    inputSchema: const ExtensionInputSchema(
      properties: {
        "path": ExtensionParam.string(
          description: "Route location, including any query string, e.g. /task-demo or /task-demo/3",
          minLength: 1,
        ),
        "push": ExtensionParam.boolean(
          description: "Push instead of replacing the current route stack",
          defaultValue: false,
        ),
      },
      required: ["path"],
    ),
    callback: (params) async {
      final path = params["path"]?.trim();
      if (path == null || path.isEmpty) {
        return const MarionetteExtensionResult.invalidParams("path is required");
      }
      if (!path.startsWith("/")) {
        return const MarionetteExtensionResult.invalidParams("path must start with /");
      }

      final push = params["push"] == "true";
      try {
        if (push) {
          router.push(path);
        } else {
          router.go(path);
        }
      } catch (error) {
        return MarionetteExtensionResult.error(0, "Navigation failed: $error");
      }

      // Let the router rebuild once so the reported location is the settled
      // one. A redirect (for example an unsaved-edit guard) can still win.
      await WidgetsBinding.instance.endOfFrame.timeout(const Duration(milliseconds: 500), onTimeout: () {});

      final location = router.state.uri.toString();
      return MarionetteExtensionResult.success({
        "requestedPath": path,
        "push": push,
        "location": location,
        "matchedLocation": router.state.matchedLocation,
        "redirected": location != path,
      });
    },
  );
}
