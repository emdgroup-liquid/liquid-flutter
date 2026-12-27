// ignore_for_file: implementation_imports, invalid_use_of_internal_member

import 'dart:ui';

import 'package:flutter/src/widgets/_window_positioner.dart' as fw_positioner;

/// Positions a native dialog centered over its parent window.
///
/// macOS can report an empty display rect before a newly created satellite
/// window is associated with a screen. Centering over the parent keeps the
/// dialog visible in that case instead of letting constraint adjustment
/// produce an off-screen frame.
class LdDialogWindowPositioner extends fw_positioner.WindowPositioner {
  const LdDialogWindowPositioner()
      : super(
          parentAnchor: fw_positioner.WindowPositionerAnchor.center,
          childAnchor: fw_positioner.WindowPositionerAnchor.center,
          constraintAdjustment: const fw_positioner.WindowPositionerConstraintAdjustment(
            slideX: true,
            slideY: true,
            resizeX: true,
            resizeY: true,
          ),
        );

  @override
  Rect placeWindow({
    required Size childSize,
    required Rect anchorRect,
    required Rect parentRect,
    required Rect displayRect,
  }) {
    if (displayRect.width <= 0 || displayRect.height <= 0) {
      return Rect.fromCenter(
        center: parentRect.center,
        width: childSize.width,
        height: childSize.height,
      );
    }
    return super.placeWindow(
      childSize: childSize,
      anchorRect: anchorRect,
      parentRect: parentRect,
      displayRect: displayRect,
    );
  }
}
