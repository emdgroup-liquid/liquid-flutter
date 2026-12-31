part of 'command_palette.dart';

/// The result of activating a command, returned by [LdCommandPalette.show].
///
/// This is the immutable *output* of an activation: the command, its tier path,
/// the scopes that were active and an optional value. It is deliberately
/// separate from [LdCommandInvocation], which is the mutable *input* context
/// passed to a command's `invoke` callback while it runs.
class LdCommandSelection {
  const LdCommandSelection({
    required this.command,
    required this.path,
    required this.scopes,
    this.value,
  });

  /// The activated command.
  final LdCommandItem command;

  /// Tier path ending in [command].
  final List<LdCommandItem> path;

  /// Scopes that were active when the command was activated.
  final List<LdCommandScope> scopes;

  /// Value supplied by the command, or its id for pure-data commands.
  final Object? value;

  /// Convenience view of [scopes] as ids.
  List<String> get scopeIds => [for (final scope in scopes) scope.id];
}

/// Context passed to a command's `invoke` callback.
class LdCommandInvocation {
  LdCommandInvocation._({
    required LdCommandPaletteController controller,
    required BuildContext? context,
    required this.query,
    required this.selectedIds,
    required this.command,
    required this.path,
    required this.scopes,
  })  : _controller = controller,
        _context = context;

  final LdCommandPaletteController _controller;
  final BuildContext? _context;

  /// The app context captured when the palette was opened.
  ///
  /// Throws if the controller was used without a context and the command tries
  /// to access it.
  BuildContext get context => _context!;

  /// Query at the moment of activation.
  final String query;

  /// Ids supplied by a bridge for the current app selection.
  final Set<String> selectedIds;

  /// The command being invoked.
  final LdCommandItem command;

  /// Tier path ending in [command].
  final List<LdCommandItem> path;

  /// Scopes that were active at activation time.
  final List<LdCommandScope> scopes;

  bool _closeRequested = false;

  /// Pushes [item] as a tier.
  void pushTier(LdCommandItem item) => _controller.pushTier(item);

  /// Pops the current tier.
  void popTier() => _controller.popTier();

  /// Closes the palette and completes its selection with [value].
  void close([Object? value]) {
    if (_closeRequested) return;
    _closeRequested = true;
    _controller._closeFromInvocation(this, value);
  }
}

class _LdScopeEntry {
  const _LdScopeEntry({
    required this.token,
    required this.depth,
    required this.sequence,
    required this.scope,
    this.parentToken,
  });

  final Object token;
  final int depth;
  final int sequence;
  final LdCommandScope scope;

  /// Token of the enclosing scope, when registered through a scope provider.
  final Object? parentToken;
}

/// One scope's contribution after applying composition modes.
class _LdScopeComposition {
  const _LdScopeComposition({
    required this.depth,
    required this.sequence,
    required this.groups,
  });

  final int depth;
  final int sequence;
  final List<LdCommandGroup> groups;
}

/// The activation that should produce a palette disposition when its submit
/// command reaches a result.
class _LdSubmitActivation {
  const _LdSubmitActivation({
    required this.command,
    required this.path,
    required this.scopes,
  });

  final LdSubmitCommand<dynamic> command;
  final List<LdCommandItem> path;
  final List<LdCommandScope> scopes;
}

/// A submit controller owned or observed by the palette, keyed by command id.
class _LdSubmitEntry {
  _LdSubmitEntry({
    required this.commandId,
    required this.controller,
    required this.owned,
    required this.listener,
  });

  final String commandId;
  final LdSubmitController<dynamic, dynamic> controller;

  /// Whether the palette created [controller] and must dispose it.
  final bool owned;

  final VoidCallback listener;

  /// Set while a palette-triggered attempt is in flight or awaiting retry.
  _LdSubmitActivation? activation;
}

/// Owns command scope registration and composition.
///
/// The controller is deliberately independent from the palette UI so it can be
/// exercised without pumping widgets.
class LdCommandPaletteController extends ChangeNotifier {
  final List<_LdScopeEntry> _entries = [];
  int _sequence = 0;
  final Set<String> _dismissedScopeIds = {};
  String? _activeScopeId;

  bool _disposed = false;
  bool _notificationScheduled = false;
  String _query = '';
  final List<LdCommandItem> _tiers = [];
  int _selectedIndex = 0;
  String? _groupFilterId;
  bool _isOpen = false;
  LdScopeMode? _modeOverride;
  LdCommandSelection? _selection;
  Set<String> _selectedIds = const {};
  BuildContext? _context;

  /// Submit controllers observed by the palette, keyed by command id.
  final Map<String, _LdSubmitEntry> _submitEntries = {};

  /// Returns the submit controller for [command], creating a palette-owned one
  /// lazily when the command supplies a [LdSubmitCommand.config].
  ///
  /// Supplied controllers are observed and triggered but never disposed by the
  /// palette. Their owners remain responsible for setting the argument.
  LdSubmitController<dynamic, dynamic> submitControllerFor<Result>(
    LdSubmitCommand<Result> command,
  ) {
    return _ensureSubmitEntry(command).controller;
  }

  /// Returns an already-created submit controller for [commandId], if any.
  ///
  /// Unlike [submitControllerFor], this never creates a controller.
  LdSubmitController<dynamic, dynamic>? submitControllerForId(String commandId) {
    return _submitEntries[commandId]?.controller;
  }

  _LdSubmitEntry _ensureSubmitEntry<Result>(LdSubmitCommand<Result> command) {
    final existing = _submitEntries[command.id];
    final supplied = command.controller;

    if (existing != null) {
      if (supplied != null) {
        if (identical(existing.controller, supplied)) {
          return existing;
        }
        // The command now points at a different externally owned controller.
        _detachSubmitEntry(existing, disposeOwned: true);
      } else if (existing.owned) {
        // A config-owned controller is created once per command id.
        return existing;
      } else {
        // The command switched from a supplied controller to a config.
        _detachSubmitEntry(existing, disposeOwned: false);
      }
    }

    final controller = supplied ?? command._createOwnedController();
    final owned = supplied == null;

    final entry = _LdSubmitEntry(
      commandId: command.id,
      controller: controller,
      owned: owned,
      listener: () => _handleSubmitChanged(command.id),
    );
    _submitEntries[command.id] = entry;

    if (!controller.disposed) {
      controller.addListener(entry.listener);
    }
    if (owned) {
      // Initialize exactly once, when the controller is created.
      controller.init();
    }
    return entry;
  }

  void _detachSubmitEntry(
    _LdSubmitEntry entry, {
    required bool disposeOwned,
  }) {
    if (_submitEntries[entry.commandId] == entry) {
      _submitEntries.remove(entry.commandId);
    }
    entry.controller.removeListener(entry.listener);
    if (disposeOwned && entry.owned) {
      entry.controller.dispose();
    }
  }

  /// Applies the palette disposition when a palette-triggered submit reaches a
  /// result. Retries reuse the same pending activation, so a recovered command
  /// still dismisses (or stays open) exactly once.
  void _handleSubmitChanged(String commandId) {
    final entry = _submitEntries[commandId];
    if (entry == null || _disposed) return;

    final state = entry.controller.state;
    if (state.type == LdSubmitStateType.idle) {
      entry.activation = null;
    } else if (state.type == LdSubmitStateType.result) {
      final activation = entry.activation;
      entry.activation = null;
      if (activation != null && activation.command.resultDisposition == LdCommandDisposition.dismiss) {
        _selection = LdCommandSelection(
          command: activation.command,
          path: activation.path,
          scopes: activation.scopes,
          value: state.result,
        );
        _isOpen = false;
      }
    }

    _notifySafely();
  }

  /// Registers [scope] at [depth] and returns a token for updates/removal.
  ///
  /// [parentToken] links the contribution to its enclosing scope. The scope
  /// provider supplies it automatically; direct controller users may omit it,
  /// in which case registration order is used to infer nested subtrees.
  Object registerScope(
    LdCommandScope scope, {
    required int depth,
    Object? parentToken,
  }) {
    final token = Object();
    if (_disposed) return token;
    _entries.add(
      _LdScopeEntry(
        token: token,
        depth: depth,
        sequence: _sequence++,
        scope: scope,
        parentToken: parentToken,
      ),
    );
    _normalizeSelection();
    _notifySafely();
    return token;
  }

  /// Whether the palette is currently open.
  bool get isOpen => _isOpen;

  /// Opens the palette, resetting transient query, tier, scope-dismissal and
  /// scope-activation state so each opening reflects the currently mounted
  /// scopes.
  ///
  /// [mode] overrides every scope's composition mode for this opening.
  void open({
    LdScopeMode? mode,
    Set<String>? selectedIds,
    BuildContext? context,
  }) {
    if (_disposed) return;
    _isOpen = true;
    _modeOverride = mode;
    _query = '';
    _tiers.clear();
    _dismissedScopeIds.clear();
    _activeScopeId = null;
    _selectedIndex = 0;
    _selection = null;
    _groupFilterId = null;
    if (selectedIds != null) {
      _selectedIds = Set.of(selectedIds);
    }
    if (context != null) {
      _context = context;
    }
    _normalizeSelection();
    _notifySafely();
  }

  /// The selection produced by the last activation, if any.
  LdCommandSelection? get selection => _selection;

  /// Alias for [selection], matching the palette's result terminology.
  LdCommandSelection? get result => _selection;

  /// Ids supplied by a bridge for the current app selection.
  Set<String> get selectedIds => Set.unmodifiable(_selectedIds);

  set selectedIds(Set<String> value) {
    if (_disposed) return;
    _selectedIds = Set.of(value);
    _notifySafely();
  }

  /// Closes the palette without producing a command selection.
  void close() {
    if (_disposed) return;
    _isOpen = false;
    _notifySafely();
  }

  /// Replaces the scope previously registered under [token].
  void updateScope(Object token, LdCommandScope scope) {
    if (_disposed) return;
    final index = _entries.indexWhere((entry) => entry.token == token);
    if (index < 0) return;
    final entry = _entries[index];
    _entries[index] = _LdScopeEntry(
      token: entry.token,
      depth: entry.depth,
      sequence: entry.sequence,
      scope: scope,
      parentToken: entry.parentToken,
    );
    _normalizeSelection();
    _notifySafely();
  }

  /// Removes the registration associated with [token].
  void unregisterScope(Object token) {
    if (_disposed) return;
    final length = _entries.length;
    _entries.removeWhere((entry) => entry.token == token);
    if (_entries.length != length) {
      _normalizeSelection();
      _notifySafely();
    }
  }

  /// Every mounted scope that can participate in the palette, ordered root to
  /// leaf. Scopes below the active scope stay mounted but do not contribute
  /// commands until activated.
  List<LdCommandScope> get mountedScopes {
    return [for (final entry in _visibleEntries()) entry.scope];
  }

  /// The scopes contributing commands, ordered root to leaf.
  ///
  /// Until a scope is explicitly activated, every mounted scope contributes.
  /// After activation, only the active scope's ancestor path contributes;
  /// descendants and sibling subtrees remain in [mountedScopes] but are
  /// inactive until selected.
  List<LdCommandScope> get activeScopes {
    return [for (final entry in _activeEntries()) entry.scope];
  }

  /// The id of the scope currently driving the palette.
  String? get activeScopeId {
    final visible = _visibleEntries();
    if (visible.isEmpty) return null;
    return _resolveActiveEntry(visible).scope.id;
  }

  /// Whether [popScope] can move to a parent scope.
  ///
  /// A parentless root is always a no-op, even when several root-level scopes
  /// are mounted together.
  bool get canPopScope {
    final visible = _visibleEntries();
    if (visible.isEmpty) return false;
    final active = _resolveActiveEntry(visible);
    return _scopeParentTokens(visible)[active.token] != null;
  }

  /// Makes [scopeId] the active scope without removing any mounted scopes.
  ///
  /// The active path becomes the ancestors of [scopeId]. Deeper scopes and
  /// sibling branches stay mounted but become inactive.
  void activateScope(String scopeId) {
    if (_disposed) return;
    final visible = _visibleEntries();
    if (!visible.any((entry) => entry.scope.id == scopeId)) return;
    _activeScopeId = scopeId;
    _tiers.clear();
    _query = '';
    _groupFilterId = null;
    _selectedIndex = 0;
    _normalizeSelection();
    _notifySafely();
  }

  /// Moves activation to the parent of the active scope.
  ///
  /// The root scope is the last stop; it cannot be popped into an empty
  /// palette.
  void popScope() {
    final visible = _visibleEntries();
    if (visible.isEmpty) return;

    final active = _resolveActiveEntry(visible);
    final parentToken = _scopeParentTokens(visible)[active.token];
    if (parentToken == null) return;

    for (final entry in visible) {
      if (entry.token == parentToken) {
        activateScope(entry.scope.id);
        return;
      }
    }
  }

  /// The composed group list after applying scope modes and deduplication.
  ///
  /// Composition is root-to-leaf. Display ordering is derived separately so
  /// the deepest scope can lead without changing the composition contract.
  List<LdCommandGroup> get composedGroups {
    return [
      for (final block in _dedupeBlocks(_composeScopeBlocks())) ...block.groups,
    ];
  }

  /// Scopes in composition order, with [LdScopeMode.replace] applied.
  List<_LdScopeComposition> _composeScopeBlocks() {
    final blocks = <_LdScopeComposition>[];
    for (final entry in _activeEntries()) {
      if ((_modeOverride ?? entry.scope.mode) == LdScopeMode.replace) {
        blocks.clear();
      }
      blocks.add(
        _LdScopeComposition(
          depth: entry.depth,
          sequence: entry.sequence,
          groups: entry.scope.groups,
        ),
      );
    }
    return blocks;
  }

  /// Orders blocks for display: deepest scope first, then tree order for
  /// sibling scopes, while preserving the group order within each scope.
  List<_LdScopeComposition> _displayOrder(
    List<_LdScopeComposition> blocks,
  ) {
    final indexed = [...blocks];
    indexed.sort((a, b) {
      final depth = b.depth.compareTo(a.depth);
      if (depth != 0) return depth;
      return a.sequence.compareTo(b.sequence);
    });
    return indexed;
  }

  /// Deduplicates commands by id with the deeper scope winning.
  ///
  /// Winners are rendered at their deepest occurrence so the most specific
  /// scope's contributions lead the display. Declared groups are kept even
  /// when all their commands moved to a deeper scope.
  List<_LdScopeComposition> _dedupeBlocks(
    List<_LdScopeComposition> blocks,
  ) {
    final winners = <String, LdCommandItem>{};
    final lastOccurrence = <String, (int, int, int)>{};

    for (var b = 0; b < blocks.length; b++) {
      final groups = blocks[b].groups;
      for (var g = 0; g < groups.length; g++) {
        final items = groups[g].items;
        for (var i = 0; i < items.length; i++) {
          final item = items[i];
          winners[item.id] = item;
          lastOccurrence[item.id] = (b, g, i);
        }
      }
    }

    return [
      for (var b = 0; b < blocks.length; b++)
        _LdScopeComposition(
          depth: blocks[b].depth,
          sequence: blocks[b].sequence,
          groups: [
            for (var g = 0; g < blocks[b].groups.length; g++)
              blocks[b].groups[g]._withItems([
                for (var i = 0; i < blocks[b].groups[g].items.length; i++)
                  if (lastOccurrence[blocks[b].groups[g].items[i].id] == (b, g, i))
                    winners[blocks[b].groups[g].items[i].id]!,
              ]),
          ],
        ),
    ];
  }

  /// Current search query.
  String get query => _query;

  set query(String value) => setQuery(value);

  /// The group currently selected in the console rail, or null for all groups.
  ///
  /// The filter only applies at the root level. Tiers always show their own
  /// children. A filter whose group is not visible falls back to all groups
  /// without clearing the id.
  String? get groupFilterId => _groupFilterId;

  /// Narrows the root command list to [groupId], or clears it with null.
  void setGroupFilter(String? groupId) {
    if (_disposed) return;
    _groupFilterId = groupId;
    _selectedIndex = 0;
    _normalizeSelection();
    _notifySafely();
  }

  /// Updates the query and filters the visible items.
  void setQuery(String value) {
    if (_disposed || value == _query) return;
    _query = value;
    _groupFilterId = null;
    _selectedIndex = 0;
    _normalizeSelection();
    _notifySafely();
  }

  /// The active tier stack. The last entry is the tier currently shown.
  List<LdCommandItem> get tiers => List.unmodifiable(_tiers);

  /// The command whose children are currently shown, if any.
  LdCommandItem? get currentTier => _tiers.isEmpty ? null : _tiers.last;

  /// Searchable title of [currentTier].
  String? get tierTitle => currentTier?.titleText;

  /// Whether [popTier] would leave a tier.
  bool get canPopTier => _tiers.isNotEmpty;

  /// Pushes [item] as a tier and shows its children.
  void pushTier(LdCommandItem item) {
    if (_disposed) return;
    _tiers.add(item);
    if (_query.isNotEmpty) {
      _groupFilterId = null;
    }
    _query = '';
    _selectedIndex = 0;
    _normalizeSelection();
    _notifySafely();
  }

  /// Leaves the current tier and returns to the previous level.
  void popTier() {
    if (_disposed || _tiers.isEmpty) return;
    _tiers.removeLast();
    if (_query.isNotEmpty) {
      _groupFilterId = null;
    }
    _query = '';
    _selectedIndex = 0;
    _normalizeSelection();
    _notifySafely();
  }

  bool _canActivate(LdCommandItem item) {
    if (item.disabled) return false;
    // A tier is always reachable, even when the command's submit is busy.
    if (item.children.isNotEmpty) return true;
    if (item is LdSubmitCommand) {
      final submit = item.controller ?? submitControllerForId(item.id);
      if (submit != null) {
        if (submit.state.type == LdSubmitStateType.loading) return false;
        if (!submit.canTrigger) return false;
      }
    }
    return true;
  }

  /// Activates [item], or the current selection when omitted.
  ///
  /// Commands with children push a tier instead of invoking. A command with a
  /// null `invoke` callback is pure data: it closes the palette and selects its
  /// id. Otherwise the callback's disposition decides whether the palette
  /// closes.
  Future<void> activate([
    LdCommandItem? item,
    BuildContext? context,
  ]) async {
    if (_disposed) return;
    final target = item ?? selectedItem;
    if (target == null || target.disabled) return;
    if (context != null) {
      _context = context;
    }

    // Tier navigation takes precedence over submit state and invocation.
    if (target.children.isNotEmpty) {
      pushTier(target);
      return;
    }

    if (!_canActivate(target)) return;

    final path = List<LdCommandItem>.unmodifiable([..._tiers, target]);
    final scopes = List<LdCommandScope>.unmodifiable(activeScopes);

    if (target is LdSubmitCommand<dynamic>) {
      await _activateSubmit(target, path, scopes);
      return;
    }

    final invoke = target is LdCommand ? target.invoke : null;

    if (invoke == null) {
      _selection = LdCommandSelection(
        command: target,
        path: path,
        scopes: scopes,
        value: target.id,
      );
      _isOpen = false;
      _notifySafely();
      return;
    }

    final invocation = LdCommandInvocation._(
      controller: this,
      context: _context,
      query: _query,
      selectedIds: Set.unmodifiable(_selectedIds),
      command: target,
      path: path,
      scopes: scopes,
    );

    final result = invoke(invocation);
    if (result is Future<LdCommandDisposition>) {
      final disposition = await result;
      _applyDisposition(invocation, disposition);
    } else {
      _applyDisposition(invocation, result);
    }
  }

  Future<void> _activateSubmit(
    LdSubmitCommand<dynamic> command,
    List<LdCommandItem> path,
    List<LdCommandScope> scopes,
  ) async {
    final entry = _ensureSubmitEntry(command);
    final submit = entry.controller;
    if (!submit.canTrigger) return;

    final invocation = LdCommandInvocation._(
      controller: this,
      context: _context,
      query: _query,
      selectedIds: Set.unmodifiable(_selectedIds),
      command: command,
      path: path,
      scopes: scopes,
    );

    entry.activation = _LdSubmitActivation(command: command, path: path, scopes: scopes);

    // Only palette-owned controllers expose a palette-managed argument.
    if (entry.owned) {
      submit.arg?.value = invocation;
    }

    // Let the row pick up a lazily created controller and render loading.
    _notifySafely();
    await submit.trigger();
  }

  void _applyDisposition(
    LdCommandInvocation invocation,
    LdCommandDisposition disposition,
  ) {
    if (invocation._closeRequested) return;
    if (disposition == LdCommandDisposition.dismiss) {
      _selection = LdCommandSelection(
        command: invocation.command,
        path: invocation.path,
        scopes: invocation.scopes,
      );
      _isOpen = false;
    }
    _notifySafely();
  }

  void _closeFromInvocation(LdCommandInvocation invocation, Object? value) {
    if (_disposed) return;
    _selection = LdCommandSelection(
      command: invocation.command,
      path: invocation.path,
      scopes: invocation.scopes,
      value: value,
    );
    _isOpen = false;
    _notifySafely();
  }

  /// Root groups after scope composition and query filtering, in display
  /// order (deepest scope first).
  ///
  /// This intentionally ignores tiers and the console group filter so the
  /// console can build its rail from the same query result.
  List<LdCommandGroup> get _queryGroups {
    final blocks = _dedupeBlocks(_composeScopeBlocks());
    final normalized = _normalizedQuery;

    final displayBlocks = <_LdScopeComposition>[];
    for (final block in blocks) {
      final groups = <LdCommandGroup>[];
      for (final group in block.groups) {
        final items = normalized.isEmpty ? group.items : _filterItems(group.items, normalized);
        if (normalized.isEmpty || items.isNotEmpty) {
          groups.add(group._withItems(items));
        }
      }
      if (groups.isNotEmpty) {
        displayBlocks.add(
          _LdScopeComposition(
            depth: block.depth,
            sequence: block.sequence,
            groups: groups,
          ),
        );
      }
    }

    return [
      for (final block in _displayOrder(displayBlocks)) ...block.groups,
    ];
  }

  /// Groups after applying the query at the current root or tier level.
  List<LdCommandGroup> get visibleGroups {
    final normalized = _normalizedQuery;

    if (_tiers.isNotEmpty) {
      final tier = _tiers.last;
      final items = normalized.isEmpty ? tier.children : _filterItems(tier.children, normalized);
      if (items.isEmpty) return const [];
      return [
        LdCommandGroup(
          id: '__tier__',
          title: tier.titleText,
          items: items,
        ),
      ];
    }

    final groups = _queryGroups;
    final filter = _groupFilterId;
    if (filter == null) return groups;

    final matches = [
      for (final group in groups)
        if (group.id == filter) group,
    ];
    return matches.isEmpty ? groups : matches;
  }

  /// Flat items visible at the current root or tier level.
  List<LdCommandItem> get visibleItems => [
        for (final group in visibleGroups) ...group.items,
      ];

  /// Index of the selected item in [visibleItems], or -1 when there is none.
  int get selectedIndex {
    final items = visibleItems;
    if (items.isEmpty) return -1;
    return _selectedIndex.clamp(0, items.length - 1);
  }

  /// The selected item, or null when the visible list is empty.
  LdCommandItem? get selectedItem {
    final index = selectedIndex;
    if (index < 0) return null;
    return visibleItems[index];
  }

  /// Selects [index] in [visibleItems], clamped to the available range.
  void selectIndex(int index) {
    if (_disposed) return;
    final items = visibleItems;
    if (items.isEmpty) {
      _selectedIndex = 0;
    } else {
      _selectedIndex = index.clamp(0, items.length - 1);
    }
    _notifySafely();
  }

  /// Moves the selection by [delta] enabled items, wrapping at both ends.
  void moveSelection(int delta) {
    if (_disposed || delta == 0) return;
    final items = visibleItems;
    if (items.isEmpty) return;

    final enabledIndices = [
      for (var i = 0; i < items.length; i++)
        if (!items[i].disabled) i,
    ];
    if (enabledIndices.isEmpty) return;

    final current = selectedIndex;
    final currentPosition = enabledIndices.indexOf(current);

    int nextPosition;
    if (currentPosition < 0) {
      nextPosition = delta > 0 ? 0 : enabledIndices.length - 1;
    } else {
      nextPosition = (currentPosition + delta) % enabledIndices.length;
      if (nextPosition < 0) nextPosition += enabledIndices.length;
    }

    _selectedIndex = enabledIndices[nextPosition];
    _notifySafely();
  }

  /// The scope currently driving the palette, or null when no scope is mounted.
  LdCommandScope? get deepestScope {
    final scopes = activeScopes;
    return scopes.isEmpty ? null : scopes.last;
  }

  /// Moves the selection to the first enabled item of the next/previous group.
  void moveGroup(int delta) {
    if (_disposed || delta == 0) return;
    final groups = visibleGroups;
    if (groups.isEmpty) return;

    final items = visibleItems;
    final current = selectedIndex;

    var groupIndex = groups.length - 1;
    var offset = 0;
    for (var i = 0; i < groups.length; i++) {
      offset += groups[i].items.length;
      if (current < offset) {
        groupIndex = i;
        break;
      }
    }

    final nextGroup = (groupIndex + delta).clamp(0, groups.length - 1);
    var target = 0;
    for (var i = 0; i < nextGroup; i++) {
      target += groups[i].items.length;
    }
    if (target >= items.length) return;

    _selectedIndex = target;
    _normalizeSelection();
    _notifySafely();
  }

  void _normalizeSelection() {
    final items = visibleItems;
    if (items.isEmpty) {
      _selectedIndex = 0;
      return;
    }

    if (_selectedIndex >= items.length) {
      _selectedIndex = items.length - 1;
    } else if (_selectedIndex < 0) {
      _selectedIndex = 0;
    }

    if (!items[_selectedIndex].disabled) return;

    for (var i = _selectedIndex + 1; i < items.length; i++) {
      if (!items[i].disabled) {
        _selectedIndex = i;
        return;
      }
    }
    for (var i = _selectedIndex - 1; i >= 0; i--) {
      if (!items[i].disabled) {
        _selectedIndex = i;
        return;
      }
    }
  }

  String get _normalizedQuery => _query.trim().toLowerCase();

  List<LdCommandItem> _filterItems(List<LdCommandItem> items, String query) {
    return [
      for (final item in items)
        if (_matches(item, query)) item,
    ];
  }

  bool _matches(LdCommandItem item, String query) {
    if (item.titleText.toLowerCase().contains(query)) return true;
    if (item.subtitleText.toLowerCase().contains(query)) return true;
    if (item.keywords.any((keyword) => keyword.toLowerCase().contains(query))) {
      return true;
    }
    return item.children.any((child) => _matches(child, query));
  }

  /// Dismisses [scopeId] and every scope nested below it.
  void dismissScope(String scopeId) {
    if (_disposed) return;
    if (_dismissedScopeIds.contains(scopeId)) return;
    if (!_entries.any((entry) => entry.scope.id == scopeId)) return;
    _dismissedScopeIds.add(scopeId);
    _tiers.clear();
    _query = '';
    _groupFilterId = null;
    _selectedIndex = 0;
    _normalizeSelection();
    _notifySafely();
  }

  List<_LdScopeEntry> _visibleEntries() {
    final sorted = [..._entries]..sort((a, b) {
        final depth = a.depth.compareTo(b.depth);
        return depth != 0 ? depth : a.sequence.compareTo(b.sequence);
      });

    final hidden = _hiddenTokens();
    return [
      for (final entry in sorted)
        if (!hidden.contains(entry.token)) entry,
    ];
  }

  _LdScopeEntry _resolveActiveEntry(List<_LdScopeEntry> visible) {
    final activeId = _activeScopeId;
    if (activeId != null) {
      for (final entry in visible) {
        if (entry.scope.id == activeId) return entry;
      }
    }
    return visible.last;
  }

  /// Builds parent links for the visible scope tree.
  ///
  /// Provider registrations carry explicit parent tokens. Manual
  /// registrations fall back to mount order, matching [_hiddenTokens].
  Map<Object, Object?> _scopeParentTokens(List<_LdScopeEntry> visible) {
    final byToken = {for (final entry in visible) entry.token: entry};
    final parents = <Object, Object?>{};

    for (final entry in visible) {
      final parentToken = entry.parentToken;
      if (parentToken != null && byToken.containsKey(parentToken)) {
        parents[entry.token] = parentToken;
      }
    }

    final manual = [
      for (final entry in visible)
        if (entry.parentToken == null) entry,
    ]..sort((a, b) => a.sequence.compareTo(b.sequence));

    for (var i = 0; i < manual.length; i++) {
      final entry = manual[i];
      for (var j = i - 1; j >= 0; j--) {
        if (manual[j].depth < entry.depth) {
          parents[entry.token] = manual[j].token;
          break;
        }
      }

      // Registration order does not always match tree order (tests and some
      // direct controller users register children first). Fall back to the
      // closest shallower scope so explicit activation still has an ancestor
      // path.
      if (parents.containsKey(entry.token)) continue;
      _LdScopeEntry? fallback;
      for (final candidate in manual) {
        if (candidate.token == entry.token || candidate.depth >= entry.depth) {
          continue;
        }
        if (fallback == null ||
            candidate.depth > fallback.depth ||
            (candidate.depth == fallback.depth &&
                (candidate.sequence - entry.sequence).abs() < (fallback.sequence - entry.sequence).abs())) {
          fallback = candidate;
        }
      }
      if (fallback != null) {
        parents[entry.token] = fallback.token;
      }
    }

    return parents;
  }

  List<_LdScopeEntry> _activeEntries() {
    final visible = _visibleEntries();
    if (visible.isEmpty) return const [];
    if (_activeScopeId == null) return visible;

    final byToken = {for (final entry in visible) entry.token: entry};
    final parents = _scopeParentTokens(visible);
    final path = <_LdScopeEntry>[];
    final seen = <Object>{};

    var current = _resolveActiveEntry(visible);
    while (seen.add(current.token)) {
      path.add(current);
      final parentToken = parents[current.token];
      if (parentToken == null) break;
      final parent = byToken[parentToken];
      if (parent == null) break;
      current = parent;
    }

    return path.reversed.toList();
  }

  /// Collects the tokens hidden by [dismissScope].
  ///
  /// Provider registrations carry an explicit parent token, so their subtrees
  /// are exact even when sibling scopes are interleaved by depth. Manual
  /// registrations fall back to mount order, where descendants follow their
  /// ancestor until the next entry at the same or a shallower depth.
  Set<Object> _hiddenTokens() {
    final hidden = <Object>{};
    final children = <Object, List<_LdScopeEntry>>{};

    for (final entry in _entries) {
      final parentToken = entry.parentToken;
      if (parentToken != null) {
        children.putIfAbsent(parentToken, () => []).add(entry);
      }
    }

    void hideTree(Object token) {
      if (!hidden.add(token)) return;
      for (final child in children[token] ?? const <_LdScopeEntry>[]) {
        hideTree(child.token);
      }
    }

    final manual = [
      for (final entry in _entries)
        if (entry.parentToken == null) entry,
    ]..sort((a, b) => a.sequence.compareTo(b.sequence));

    for (var i = 0; i < manual.length; i++) {
      final entry = manual[i];
      if (!_dismissedScopeIds.contains(entry.scope.id)) continue;

      hideTree(entry.token);
      for (var j = i + 1; j < manual.length; j++) {
        final descendant = manual[j];
        if (descendant.depth <= entry.depth) break;
        hideTree(descendant.token);
      }
    }

    for (final entry in _entries) {
      if (_dismissedScopeIds.contains(entry.scope.id)) {
        hideTree(entry.token);
      }
    }

    return hidden;
  }

  void _notifySafely() {
    if (_disposed) return;

    // Pure Dart tests do not initialize a binding. In that case notifying is
    // always safe because there is no build phase to avoid.
    SchedulerBinding? scheduler;
    try {
      scheduler = SchedulerBinding.instance;
    } catch (_) {
      scheduler = null;
    }

    if (scheduler == null) {
      notifyListeners();
      return;
    }

    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      if (_notificationScheduled) return;
      _notificationScheduled = true;
      scheduler.addPostFrameCallback((_) {
        _notificationScheduled = false;
        if (!_disposed) notifyListeners();
      });
      return;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final entry in _submitEntries.values) {
      entry.controller.removeListener(entry.listener);
      if (entry.owned) {
        entry.controller.dispose();
      }
    }
    _submitEntries.clear();
    super.dispose();
  }
}
