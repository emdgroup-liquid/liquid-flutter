// PROTOTYPE — throwaway code. See README.md in this folder.
//
// Variant A — "Spotlight": a compact floating panel near the top of the window.
// The panel itself (search + close, scope strip, grouped list, footer) lives in
// palette_spotlight.dart and is shared with variant B; this file only sets the
// geometry: top-centred, 620 px wide, hugging its content.

import 'package:material_ui/material_ui.dart';

import '../palette_data.dart';
import '../palette_kit.dart';
import '../palette_spotlight.dart';

class CommandPaletteVariantA extends StatefulWidget {
  final PaletteCloseCallback onClose;
  final List<PaletteLayer> layers;

  const CommandPaletteVariantA({super.key, required this.onClose, this.layers = const []});

  @override
  State<CommandPaletteVariantA> createState() => _CommandPaletteVariantAState();
}

class _CommandPaletteVariantAState extends SpotlightPaletteState<CommandPaletteVariantA> {
  @override
  PaletteCloseCallback get onClose => widget.onClose;

  @override
  List<PaletteLayer> get layers => widget.layers;

  @override
  Widget buildFloatingPanel(BuildContext context, Widget panel) {
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < 600;

    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: EdgeInsets.only(
          top: size.height * (compact ? 0.07 : 0.13),
          left: compact ? 8 : 24,
          right: compact ? 8 : 24,
        ),
        child: PaletteLift(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 620, maxHeight: floatingMaxHeight(size, compact: compact)),
            child: panel,
          ),
        ),
      ),
    );
  }
}
