import 'dart:math' as math;
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:provider/provider.dart';

class LdAdaptiveRadius {
  final BorderRadius ownRadius;
  final EdgeInsets insets;
  final bool isRoot;

  /// Minimum radius used when shrinking a parent radius by its insets.
  ///
  /// Nested surfaces keep a slight rounding by default, but the root drops the
  /// floor to 0 when the theme has a zero radius so sharp themes stay square at
  /// every widget level.
  final double floor;

  const LdAdaptiveRadius({
    required this.ownRadius,
    required this.insets,
    this.isRoot = false,
    this.floor = minRadius,
  });

  BorderRadius get childRadius => shrinkBy(insets);

  static const double minRadius = 3;

  LdAdaptiveRadius shrinkByInsets(EdgeInsets insets) {
    return LdAdaptiveRadius(
      ownRadius: shrinkBy(this.insets),
      insets: insets,
      isRoot: false,
      floor: floor,
    );
  }

  LdAdaptiveRadius collapseToSide(LdAppBarPosition position) {
    return LdAdaptiveRadius(
      ownRadius: BorderRadius.only(
        topLeft: Radius.circular(position == LdAppBarPosition.top ? ownRadius.topLeft.x : 0),
        topRight: Radius.circular(position == LdAppBarPosition.top ? ownRadius.topRight.x : 0),
        bottomLeft: Radius.circular(position == LdAppBarPosition.bottom ? ownRadius.bottomLeft.x : 0),
        bottomRight: Radius.circular(position == LdAppBarPosition.bottom ? ownRadius.bottomRight.x : 0),
      ),
      insets: insets,
      isRoot: isRoot,
      floor: floor,
    );
  }

  BorderRadius shrinkBy(EdgeInsets insets) {
    return BorderRadius.only(
      topLeft: Radius.circular(math.max(floor, ownRadius.topLeft.x - math.max(insets.top, insets.left))),
      topRight: Radius.circular(math.max(floor, ownRadius.topRight.x - math.max(insets.top, insets.right))),
      bottomLeft: Radius.circular(math.max(floor, ownRadius.bottomLeft.x - math.max(insets.bottom, insets.left))),
      bottomRight: Radius.circular(math.max(floor, ownRadius.bottomRight.x - math.max(insets.bottom, insets.right))),
    );
  }

  factory LdAdaptiveRadius.fromTheme(LdTheme theme, BuildContext context) {
    final themeL = theme.radiusSize(LdSize.l);
    return LdAdaptiveRadius(
      ownRadius: BorderRadius.circular(
        themeL > 0 ? max(theme.screenRadius, themeL) : 0.0,
      ),
      insets: EdgeInsets.zero,
      isRoot: true,
      floor: themeL > 0 ? minRadius : 0,
    );
  }

  factory LdAdaptiveRadius.zero() {
    return const LdAdaptiveRadius(
      ownRadius: BorderRadius.zero,
      insets: EdgeInsets.zero,
    );
  }

  @override
  String toString() {
    return 'LdAdaptiveRadius(ownRadius: $ownRadius, insets: $insets, isRoot: $isRoot, floor: $floor)';
  }

  @override
  bool operator ==(Object other) {
    if (other is LdAdaptiveRadius) {
      return ownRadius == other.ownRadius &&
          insets == other.insets &&
          isRoot == other.isRoot &&
          floor == other.floor;
    }
    return false;
  }

  @override
  int get hashCode => ownRadius.hashCode ^ insets.hashCode ^ isRoot.hashCode ^ floor.hashCode;
}

extension AdaptiveRadiusExtension on BuildContext {
  LdAdaptiveRadius get adaptiveRadius => watch<LdAdaptiveRadius?>() ?? LdAdaptiveRadius.zero();
}

extension AdjustToRadius on BorderRadius {
  EdgeInsets get adjustToRadius {
    return EdgeInsets.only(
      top: topLeft.x,
      bottom: bottomLeft.x,
      left: topLeft.x,
      right: topRight.x,
    );
  }

  BorderRadius get max {
    final maxRadius = math.max(
        math.max(
          topLeft.x,
          topRight.x,
        ),
        math.max(bottomLeft.x, bottomRight.x));
    return BorderRadius.circular(maxRadius);
  }
}
