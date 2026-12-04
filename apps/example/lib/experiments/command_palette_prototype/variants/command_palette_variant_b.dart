// PROTOTYPE — throwaway code. See README.md in this folder.
//
// Variant B — "Command dock": the same Spotlight panel, docked to the right and
// stretched to the available height. Only geometry differs from variant A.

import 'package:material_ui/material_ui.dart';

import '../palette_data.dart';
import '../palette_kit.dart';
import '../palette_spotlight.dart';

class CommandPaletteVariantB extends StatefulWidget {
  final PaletteCloseCallback onClose;
  final List<PaletteLayer> layers;

  const CommandPaletteVariantB({super.key, required this.onClose, this.layers = const []});

  @override
  State<CommandPaletteVariantB> createState() => _CommandPaletteVariantBState();
}

class _CommandPaletteVariantBState extends SpotlightPaletteState<CommandPaletteVariantB> {
  @override
  PaletteCloseCallback get onClose => widget.onClose;

  @override
  List<PaletteLayer> get layers => widget.layers;

  @override
  double get sheetHeightFactor => 0.8;

  @override
  bool get fillsHeight => true;

  @override
  Widget buildFloatingPanel(BuildContext context, Widget panel) {
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < 600;

    return Padding(
      padding: EdgeInsets.all(compact ? 8 : 24),
      child: Align(
        alignment: Alignment.centerRight,
        child: PaletteLift(
          slideFrom: const Offset(18, 0),
          child: SizedBox(width: compact ? double.infinity : 420, height: double.infinity, child: panel),
        ),
      ),
    );
  }
}
