import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

/// Hosts the production command palette for the task demo.
///
/// The controller lives above the monkey shell so the
/// [LdMonkeyActionPaletteScope]s mounted by the master and detail pages can
/// register their actions. The same controller is used by the ⌘K shortcut and
/// by the app-bar Actions buttons.
class TaskPaletteHost extends StatefulWidget {
  const TaskPaletteHost({super.key, required this.child});

  final Widget child;

  @override
  State<TaskPaletteHost> createState() => _TaskPaletteHostState();
}

class _TaskPaletteHostState extends State<TaskPaletteHost> {
  final _controller = LdCommandPaletteController();
  bool _paletteOpen = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _openPalette() async {
    if (_paletteOpen || !mounted) return;

    setState(() => _paletteOpen = true);
    try {
      await LdCommandPalette.show(context, _controller, LdCommandPalettePresentation.spotlight);
    } finally {
      if (mounted) {
        setState(() => _paletteOpen = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return TaskPaletteScope(
      open: _openPalette,
      child: LdCommandScopeHost(
        controller: _controller,
        child: LdCommandPalette(controller: _controller, enabled: !_paletteOpen, child: widget.child),
      ),
    );
  }
}

/// Exposes the task palette opener to app-bar actions below [TaskPaletteHost].
class TaskPaletteScope extends InheritedWidget {
  const TaskPaletteScope({super.key, required this.open, required super.child});

  final Future<void> Function() open;

  static Future<void> openPaletteOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<TaskPaletteScope>();
    return scope?.open() ?? Future<void>.value();
  }

  @override
  bool updateShouldNotify(TaskPaletteScope oldWidget) => open != oldWidget.open;
}
