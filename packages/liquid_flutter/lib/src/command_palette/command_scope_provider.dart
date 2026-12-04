part of 'command_palette.dart';

/// Supplies a [LdCommandPaletteController] to descendant
/// [LdCommandScopeProvider]s.
///
/// The provider widgets register their scopes with this controller at their
/// tree depth. A controller may also be passed directly to an individual
/// provider.
class LdCommandScopeHost extends StatelessWidget {
  const LdCommandScopeHost({
    super.key,
    required this.controller,
    required this.child,
  });

  final LdCommandPaletteController controller;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return _LdCommandScopeNode(
      controller: controller,
      depth: 0,
      child: child,
    );
  }
}

/// Contributes a [LdCommandScope] to the nearest [LdCommandScopeHost].
///
/// Providers nest, so contributions form a tree ordered by depth: the deepest
/// mounted scope is the most specific context. The scope is registered when
/// the provider mounts and removed when it leaves the tree.
class LdCommandScopeProvider extends StatefulWidget {
  const LdCommandScopeProvider({
    super.key,
    required this.scope,
    required this.child,
    this.controller,
  });

  final LdCommandScope scope;
  final Widget child;

  /// Optional controller. When omitted, the nearest [LdCommandScopeHost]
  /// supplies it.
  final LdCommandPaletteController? controller;

  @override
  State<LdCommandScopeProvider> createState() => _LdCommandScopeProviderState();
}

class _LdCommandScopeProviderState extends State<LdCommandScopeProvider> {
  LdCommandPaletteController? _controller;
  LdCommandPaletteController? _inheritedController;
  Object? _parentToken;
  Object? _registeredParentToken;
  Object? _token;
  int _parentDepth = 0;
  int _depth = 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final parent = _LdCommandScopeNode.maybeOf(context);
    _inheritedController = parent?.controller;
    _parentDepth = parent?.depth ?? 0;
    _parentToken = parent?.token;
    _syncRegistration();
  }

  @override
  void didUpdateWidget(LdCommandScopeProvider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _syncRegistration(force: true);
      return;
    }
    if (oldWidget.scope != widget.scope) {
      final controller = _controller;
      final token = _token;
      if (controller != null && token != null) {
        controller.updateScope(token, widget.scope);
      }
    }
  }

  @override
  void dispose() {
    _unregister();
    super.dispose();
  }

  void _syncRegistration({bool force = false}) {
    final controller = widget.controller ?? _inheritedController;
    final depth = _parentDepth + 1;

    if (!force &&
        controller == _controller &&
        depth == _depth &&
        _parentToken == _registeredParentToken &&
        _token != null) {
      return;
    }

    _unregister();
    _controller = controller;
    _depth = depth;
    _registeredParentToken = _parentToken;

    if (controller != null) {
      _token = controller.registerScope(
        widget.scope,
        depth: depth,
        parentToken: _parentToken,
      );
    }
  }

  void _unregister() {
    final controller = _controller;
    final token = _token;
    if (controller != null && token != null) {
      controller.unregisterScope(token);
    }
    _token = null;
  }

  @override
  Widget build(BuildContext context) {
    return _LdCommandScopeNode(
      controller: _controller,
      depth: _depth,
      token: _token,
      child: widget.child,
    );
  }
}

/// Carries the controller, registration token and current depth.
class _LdCommandScopeNode extends InheritedWidget {
  const _LdCommandScopeNode({
    required this.controller,
    required this.depth,
    required super.child,
    this.token,
  });

  final LdCommandPaletteController? controller;
  final int depth;
  final Object? token;

  static _LdCommandScopeNode? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<_LdCommandScopeNode>();
  }

  @override
  bool updateShouldNotify(_LdCommandScopeNode oldWidget) {
    return controller != oldWidget.controller || depth != oldWidget.depth || token != oldWidget.token;
  }
}
