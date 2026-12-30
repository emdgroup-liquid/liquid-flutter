import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

double defaultRadiusXs = 2.0;
double defaultRadiusS = 4.0;
double defaultRadiusM = 8.0;
double defaultRadiusL = 16.0;

double sharpRadius = 0.0;

double roundedRadiusXs = 4.0;
double roundedRadiusS = 8.0;
double roundedRadiusM = 16.0;
double roundedRadiusL = 32.0;

enum RadiusMode { sharp, standard, rounded }

void applyRadiusMode(LdTheme theme, RadiusMode mode) {
  theme.sizingConfig = switch (mode) {
    RadiusMode.sharp => LdSizingConfig(
      radiusXS: sharpRadius,
      radiusS: sharpRadius,
      radiusM: sharpRadius,
      radiusL: sharpRadius,
    ),
    RadiusMode.standard => LdSizingConfig(
      radiusXS: defaultRadiusXs,
      radiusS: defaultRadiusS,
      radiusM: defaultRadiusM,
      radiusL: defaultRadiusL,
    ),
    RadiusMode.rounded => LdSizingConfig(
      radiusXS: roundedRadiusXs,
      radiusS: roundedRadiusS,
      radiusM: roundedRadiusM,
      radiusL: roundedRadiusL,
    ),
  };
}

RadiusMode radiusModeFor(LdSizingConfig config) {
  if (config.radiusXS == sharpRadius &&
      config.radiusS == sharpRadius &&
      config.radiusM == sharpRadius &&
      config.radiusL == sharpRadius) {
    return RadiusMode.sharp;
  }
  if (config.radiusXS == roundedRadiusXs &&
      config.radiusS == roundedRadiusS &&
      config.radiusM == roundedRadiusM &&
      config.radiusL == roundedRadiusL) {
    return RadiusMode.rounded;
  }
  return RadiusMode.standard;
}

class RadiusSelector extends StatefulWidget {
  const RadiusSelector({super.key});

  @override
  State<RadiusSelector> createState() => _RadiusSelectorState();
}

class _RadiusSelectorState extends State<RadiusSelector> {
  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return LdSwitch<RadiusMode>(
      label: "Radius Mode",
      onChanged: (mode) => applyRadiusMode(theme, mode),
      children: const {
        RadiusMode.sharp: Text("Sharp", maxLines: 1),
        RadiusMode.standard: Text("Standard", maxLines: 1),
        RadiusMode.rounded: Text("Rounded", maxLines: 1),
      },
      value: radiusModeFor(theme.sizingConfig),
    );
  }
}
