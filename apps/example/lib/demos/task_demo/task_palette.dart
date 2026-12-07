import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Hosts the production command palette for the task demo.
///
/// The controller lives above the monkey shell so the palette scope mounted
/// by the shell can register the route's palette actions. The same controller
/// is used by the ⌘K shortcut and by the predefined open-palette action.
class TaskPaletteHost extends StatefulWidget {
  const TaskPaletteHost({super.key, required this.child});

  final Widget child;

  @override
  State<TaskPaletteHost> createState() => _TaskPaletteHostState();
}

class _TaskPaletteHostState extends State<TaskPaletteHost> {
  final _controller = LdCommandPaletteController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableProvider<LdCommandPaletteController>.value(
      value: _controller,
      child: LdCommandScopeHost(
        controller: _controller,
        child: LdCommandPalette(controller: _controller, child: widget.child),
      ),
    );
  }
}
