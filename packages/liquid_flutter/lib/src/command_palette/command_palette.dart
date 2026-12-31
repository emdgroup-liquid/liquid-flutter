library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

part 'command_item.dart';
part 'command_scope.dart';
part 'command_palette_controller.dart';
part 'command_scope_provider.dart';
part 'command_palette_show.dart';
part 'command_palette_shell.dart';
part 'command_palette_row.dart';
part 'command_palette_console.dart';

/// Whether palette animations should run for [context].
///
/// Combines the package-wide test flag with the platform's reduced-motion
/// accessibility setting.
bool _animationsEnabled(BuildContext context) {
  return !ldDisableAnimations && !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);
}
