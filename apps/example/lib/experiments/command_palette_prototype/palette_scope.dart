// PROTOTYPE — throwaway code. See README.md in this folder.
//
// Application-scoped palette layers.
//
// A widget subtree can contribute a [PaletteLayer] with
// [PaletteScopeProvider]. Providers nest, so the contributions form a stack
// ordered by tree depth: the deepest mounted scope is the most specific context
// and opens the palette first. The page reads the stack from a
// [PaletteScopeController] when it opens the palette (the palette itself is a
// route, so it is not a descendant of those providers).
//
// This is deliberately an InheritedWidget scope rather than a Provider: the
// registration needs the *depth* of every contribution, not only the nearest
// ancestor. The provider widget is the public API either way.

import 'package:material_ui/material_ui.dart';

import 'palette_data.dart';

/// Keeps the mounted layer contributions in tree order.
///
/// Entries are sorted by depth, so [layers] always runs broad → specific. When
/// several scopes share a depth, the one mounted first stays first.
class PaletteScopeController {
  final List<_ScopeEntry> _entries = [];
  int _sequence = 0;

  /// Contributions ordered by tree depth (outermost first, deepest last).
  List<PaletteLayer> get layers {
    final sorted = [..._entries]
      ..sort((a, b) {
        final depth = a.depth.compareTo(b.depth);
        return depth != 0 ? depth : a.sequence.compareTo(b.sequence);
      });
    return [for (final entry in sorted) entry.layer];
  }

  /// The most specific contribution, i.e. the palette's starting layer.
  PaletteLayer? get deepest => layers.isEmpty ? null : layers.last;

  Object _register(PaletteLayer layer, int depth) {
    final token = Object();
    _entries.add(_ScopeEntry(token: token, depth: depth, sequence: _sequence++, layer: layer));
    return token;
  }

  void _update(Object token, PaletteLayer layer) {
    final index = _entries.indexWhere((entry) => entry.token == token);
    if (index >= 0) _entries[index] = _entries[index].copyWith(layer: layer);
  }

  void _remove(Object token) {
    _entries.removeWhere((entry) => entry.token == token);
  }
}

class _ScopeEntry {
  final Object token;
  final int depth;
  final int sequence;
  final PaletteLayer layer;

  const _ScopeEntry({required this.token, required this.depth, required this.sequence, required this.layer});

  _ScopeEntry copyWith({PaletteLayer? layer}) =>
      _ScopeEntry(token: token, depth: depth, sequence: sequence, layer: layer ?? this.layer);
}

/// Provides a [PaletteScopeController] and the root depth.
///
/// Wrap the region whose widgets contribute palette layers. Any widget in the
/// example page can open the palette from the controller; the controller may be
/// owned by a page state and disposed with it.
class PaletteScopeHost extends StatelessWidget {
  final PaletteScopeController controller;
  final Widget child;

  const PaletteScopeHost({super.key, required this.controller, required this.child});

  @override
  Widget build(BuildContext context) {
    return PaletteScopeNode(controller: controller, depth: 0, child: child);
  }
}

/// Contributes [layer] to the nearest [PaletteScopeHost].
///
/// Nesting providers deepens the stack. The layer is unregistered when the
/// provider leaves the tree, so only contexts that are currently mounted take
/// part — navigating a file detail or a comment thread is enough to change what
/// ⌘K opens with.
class PaletteScopeProvider extends StatelessWidget {
  final PaletteLayer layer;
  final Widget child;

  const PaletteScopeProvider({super.key, required this.layer, required this.child});

  @override
  Widget build(BuildContext context) {
    final parent = PaletteScopeNode.maybeOf(context);
    final depth = (parent?.depth ?? 0) + 1;

    return PaletteScopeNode(
      controller: parent?.controller,
      depth: depth,
      child: _PaletteScopeRegistration(controller: parent?.controller, depth: depth, layer: layer, child: child),
    );
  }
}

/// Carries the controller and the current nesting depth.
class PaletteScopeNode extends InheritedWidget {
  final PaletteScopeController? controller;
  final int depth;

  const PaletteScopeNode({super.key, required this.controller, required this.depth, required super.child});

  static PaletteScopeNode? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PaletteScopeNode>();

  @override
  bool updateShouldNotify(PaletteScopeNode oldWidget) => controller != oldWidget.controller || depth != oldWidget.depth;
}

class _PaletteScopeRegistration extends StatefulWidget {
  final PaletteScopeController? controller;
  final int depth;
  final PaletteLayer layer;
  final Widget child;

  const _PaletteScopeRegistration({
    required this.controller,
    required this.depth,
    required this.layer,
    required this.child,
  });

  @override
  State<_PaletteScopeRegistration> createState() => _PaletteScopeRegistrationState();
}

class _PaletteScopeRegistrationState extends State<_PaletteScopeRegistration> {
  Object? _token;

  @override
  void initState() {
    super.initState();
    _register();
  }

  @override
  void didUpdateWidget(_PaletteScopeRegistration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller || oldWidget.depth != widget.depth) {
      _unregister();
      _register();
      return;
    }
    if (oldWidget.layer != widget.layer) {
      final controller = widget.controller;
      final token = _token;
      if (controller != null && token != null) {
        controller._update(token, widget.layer);
      }
    }
  }

  @override
  void dispose() {
    _unregister();
    super.dispose();
  }

  void _register() {
    final controller = widget.controller;
    if (controller != null) _token = controller._register(widget.layer, widget.depth);
  }

  void _unregister() {
    final controller = widget.controller;
    final token = _token;
    if (controller != null && token != null) controller._remove(token);
    _token = null;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
