part of 'command_palette.dart';

/// The shared route content for Spotlight and dock.
///
/// Both presentations use exactly this widget; [presentation] only changes the
/// geometry around the same panel.
class LdCommandPaletteShell extends StatefulWidget {
  const LdCommandPaletteShell({
    super.key,
    required this.controller,
    required this.presentation,
  });

  final LdCommandPaletteController controller;
  final LdCommandPalettePresentation presentation;

  @override
  State<LdCommandPaletteShell> createState() => _LdCommandPaletteShellState();
}

/// Number of backing cards shown behind the front scope card.
const int _scopeStackMaxCollapsedDepth = 4;

const double _scopeCardGap = 8;
const double _scopeCardTrailingWidth = 30;
const double _scopeCollapsedDepthOffset = 6;
const double _scopeDismissOffset = 100;
const Duration _scopeDismissDuration = Duration(milliseconds: 420);
const double _scopeSpringMass = 1;
const double _scopeSpringConstant = 5;
const double _scopeSpringDamping = 4;

double _lerp(double a, double b, double t) => a + (b - a) * t;

double _scopeCardHeight(BuildContext context, LdTheme theme) {
  final titleHeight = MediaQuery.textScalerOf(context).scale(theme.labelSize(LdSize.s)) * 1.4;
  return math.max(21.0, titleHeight) + 18;
}

/// Layout shared by the palette and its scope stack.
///
/// Card offsets are relative to the bottom of the stack, which in turn sits
/// directly above the palette. Computing the offsets and the palette position
/// from the same spring states keeps every card inside the stack's clip.
class _ScopeStackLayout {
  const _ScopeStackLayout({
    required this.count,
    required this.cardHeight,
    required this.collapsedHeight,
    required this.expandedContentHeight,
    required this.extent,
    required this.visibleExtent,
    required this.localBottoms,
    required this.scales,
    required this.depths,
    required this.hidden,
    required this.progress,
  });

  final int count;
  final double cardHeight;
  final double collapsedHeight;
  final double expandedContentHeight;
  final double extent;
  final double visibleExtent;
  final List<double> localBottoms;
  final List<double> scales;
  final List<int> depths;
  final List<bool> hidden;

  /// Per-card expansion progress, clamped so spring overshoot cannot push a
  /// card outside the shared stack viewport.
  final List<double> progress;

  static _ScopeStackLayout compute({
    required int count,
    required int activeIndex,
    required double cardHeight,
    required double maxExpandedHeight,
    required List<LdSpringState> states,
  }) {
    if (count == 0) {
      return const _ScopeStackLayout(
        count: 0,
        cardHeight: 0,
        collapsedHeight: 0,
        expandedContentHeight: 0,
        extent: 0,
        visibleExtent: 0,
        localBottoms: [],
        scales: [],
        depths: [],
        hidden: [],
        progress: [],
      );
    }

    final localBottoms = <double>[];
    final scales = <double>[];
    final depths = <int>[];
    final hidden = <bool>[];
    final progress = <double>[];
    var extent = 0.0;

    for (var i = 0; i < count; i++) {
      final depth = activeIndex < 0 ? count - 1 - i : (i - activeIndex).abs();
      final visualDepth = math.min(depth, _scopeStackMaxCollapsedDepth + 1);
      final isHidden = depth > _scopeStackMaxCollapsedDepth;
      final t = (i < states.length ? states[i].position : 0.0).clamp(0.0, 1.0);
      final collapsedOffset = visualDepth * _scopeCollapsedDepthOffset;
      final expandedOffset = (count - 1 - i) * (cardHeight + _scopeCardGap);
      final localBottom = _lerp(collapsedOffset, expandedOffset, t);
      final collapsedScale = math.max(0.7, 1 - visualDepth * 0.04);
      final scale = _lerp(collapsedScale, 1, t);

      depths.add(depth);
      hidden.add(isHidden);
      progress.add(t);
      localBottoms.add(localBottom);
      scales.add(scale);
      extent = math.max(extent, localBottom + cardHeight * scale);
    }

    final collapsedHeight = cardHeight + math.min(count - 1, _scopeStackMaxCollapsedDepth) * _scopeCollapsedDepthOffset;
    final expandedContentHeight = count * cardHeight + (count - 1) * _scopeCardGap;
    final visibleExtent = math.min(
      extent,
      math.max(collapsedHeight, maxExpandedHeight),
    );

    return _ScopeStackLayout(
      count: count,
      cardHeight: cardHeight,
      collapsedHeight: collapsedHeight,
      expandedContentHeight: expandedContentHeight,
      extent: extent,
      visibleExtent: visibleExtent,
      localBottoms: localBottoms,
      scales: scales,
      depths: depths,
      hidden: hidden,
      progress: progress,
    );
  }
}

class _LdCommandPaletteShellState extends State<LdCommandPaletteShell> {
  late final TextEditingController _queryController;
  late final FocusNode _searchFocus;
  late final ScrollController _scrollController;
  late final ScrollController _consoleRailScrollController;
  late final ScrollController _consoleTabScrollController;
  final Map<String, GlobalKey> _rowKeys = {};
  final Map<String, GlobalKey> _consoleTabKeys = {};
  final OverlayPortalController _scopeOverlayController = OverlayPortalController(
    debugLabel: 'LdCommandPalette.scopeStack',
  );

  bool _closing = false;
  bool _selectionForward = true;
  int _lastSelectedIndex = 0;
  String _lastQuery = '';
  String _lastScopeKey = '';
  int _lastTierDepth = 0;
  bool _railFocused = false;
  bool _scopeStackExpanded = false;
  DateTime _lastKeyboardActivation = DateTime.fromMillisecondsSinceEpoch(0);

  LdCommandPaletteController get controller => widget.controller;

  bool get _isConsole => widget.presentation == LdCommandPalettePresentation.console;

  Duration get _consoleFocusDuration => _animationsEnabled(context) ? const Duration(milliseconds: 90) : Duration.zero;

  double _maxScopeStackHeight() {
    final height = MediaQuery.sizeOf(context).height;
    return math.max(0, math.min(height * 0.55, height - 220));
  }

  _ScopeStackLayout _scopeStackLayout(
    List<LdSpringState> states, {
    required double maxExpandedHeight,
  }) {
    final scopes = controller.mountedScopes;
    final theme = LdTheme.of(context);
    return _ScopeStackLayout.compute(
      count: scopes.length,
      activeIndex: scopes.indexWhere(
        (scope) => scope.id == controller.activeScopeId,
      ),
      cardHeight: _scopeCardHeight(context, theme),
      maxExpandedHeight: maxExpandedHeight,
      states: states,
    );
  }

  void _handleScopeStackExpanded(bool expanded) {
    if (_scopeStackExpanded == expanded) return;
    setState(() => _scopeStackExpanded = expanded);
  }

  void _activateScope(String scopeId) {
    controller.activateScope(scopeId);
    _ensureSearchFocus();
  }

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController(text: controller.query);
    _searchFocus = FocusNode(debugLabel: 'LdCommandPalette.search');
    _scrollController = ScrollController();
    _consoleRailScrollController = ScrollController();
    _consoleTabScrollController = ScrollController();
    _lastQuery = controller.query;
    _lastScopeKey = controller.activeScopes.map((scope) => scope.id).join('|');
    _lastTierDepth = controller.tiers.length;
    controller.addListener(_handleControllerChanged);
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    _scopeOverlayController.show();
    _ensureSearchFocus();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    controller.removeListener(_handleControllerChanged);
    _queryController.dispose();
    _searchFocus.dispose();
    _scrollController.dispose();
    _consoleRailScrollController.dispose();
    _consoleTabScrollController.dispose();
    super.dispose();
  }

  void _ensureSearchFocus() {
    void request() {
      if (mounted) _searchFocus.requestFocus();
    }

    request();
    WidgetsBinding.instance.addPostFrameCallback((_) => request());
  }

  void _handleControllerChanged() {
    if (!mounted) return;

    if (!controller.isOpen && !_closing) {
      _closing = true;
      Navigator.of(context).pop(controller.selection);
      return;
    }

    final scopeKey = controller.activeScopes.map((scope) => scope.id).join('|');
    final tierDepth = controller.tiers.length;
    final structureChanged = scopeKey != _lastScopeKey || tierDepth != _lastTierDepth;
    if (_isConsole && (controller.query != _lastQuery || structureChanged)) {
      _railFocused = false;
    }
    _lastQuery = controller.query;
    _lastScopeKey = scopeKey;
    _lastTierDepth = tierDepth;
    if (controller.mountedScopes.isEmpty && _scopeStackExpanded) {
      _scopeStackExpanded = false;
    }

    if (_queryController.text != controller.query) {
      _queryController.value = TextEditingValue(
        text: controller.query,
        selection: TextSelection.collapsed(offset: controller.query.length),
      );
    }

    final selected = controller.selectedIndex;
    if (selected >= 0) {
      _selectionForward = selected >= _lastSelectedIndex;
      _lastSelectedIndex = selected;
    }

    setState(() {});
    _revealSelection();
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    if (event.logicalKey != LogicalKeyboardKey.backspace) return false;
    if (controller.query.isNotEmpty || _queryController.text.isNotEmpty) {
      return false;
    }

    if (controller.canPopTier) {
      controller.popTier();
      _ensureSearchFocus();
      _revealSelection();
      return true;
    }

    if (controller.canPopScope) {
      controller.popScope();
      _ensureSearchFocus();
      _revealSelection();
      return true;
    }

    return false;
  }

  void _revealSelection() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final item = controller.selectedItem;
      if (item == null) return;
      final rowContext = _rowKeys[item.id]?.currentContext;
      if (rowContext == null) return;

      Scrollable.ensureVisible(
        rowContext,
        duration: _animationsEnabled(context) ? const Duration(milliseconds: 90) : Duration.zero,
        curve: Curves.easeOut,
        alignmentPolicy: _selectionForward
            ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
            : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    });
  }

  void _moveSelection(int delta) {
    controller.moveSelection(delta);
    _revealSelection();
  }

  void _jumpGroup(int delta) {
    controller.moveGroup(delta);
    _revealSelection();
  }

  List<LdCommandGroup> get _consoleRailGroups {
    final merged = <String, LdCommandGroup>{};
    final order = <String>[];

    for (final group in controller._queryGroups) {
      if (group.items.isEmpty) continue;
      final existing = merged[group.id];
      if (existing == null) {
        order.add(group.id);
        merged[group.id] = group;
      } else {
        merged[group.id] = existing._withItems([
          ...existing.items,
          ...group.items,
        ]);
      }
    }

    return [for (final id in order) merged[id]!];
  }

  List<_ConsoleRailItem> get _consoleRailItems {
    final groups = _consoleRailGroups;
    final total = groups.fold<int>(0, (sum, group) => sum + group.items.length);

    return [
      _ConsoleRailItem(
        id: null,
        title: 'All actions',
        icon: LucideIcons.layoutGrid,
        count: total,
        tabKey: _consoleTabKeys.putIfAbsent(
          '__all__',
          () => GlobalKey(debugLabel: 'LdCommandPalette.consoleTab.__all__'),
        ),
      ),
      for (final group in groups)
        _ConsoleRailItem(
          id: group.id,
          title: group.title,
          icon: group.icon,
          count: group.items.length,
          tabKey: _consoleTabKeys.putIfAbsent(
            group.id,
            () => GlobalKey(debugLabel: 'LdCommandPalette.consoleTab.${group.id}'),
          ),
        ),
    ];
  }

  String? get _activeConsoleGroupId {
    final id = controller.groupFilterId;
    if (id == null) return null;
    return _consoleRailGroups.any((group) => group.id == id) ? id : null;
  }

  void _scrollConsoleTabIntoView(String? groupId) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final tabContext = _consoleTabKeys[groupId ?? '__all__']?.currentContext;
      if (tabContext == null) return;
      Scrollable.ensureVisible(
        tabContext,
        duration: _animationsEnabled(context) ? const Duration(milliseconds: 120) : Duration.zero,
        curve: Curves.easeOut,
        alignment: 0.5,
      );
    });
  }

  void _focusConsoleList() {
    if (_railFocused) {
      setState(() => _railFocused = false);
    }
    _ensureSearchFocus();
    _revealSelection();
  }

  void _setConsoleGroup(String? groupId, {required bool focusList}) {
    if (focusList && _railFocused) {
      setState(() => _railFocused = false);
    }
    controller.setGroupFilter(groupId);
    if (focusList) {
      _ensureSearchFocus();
    }
    _revealSelection();
    _scrollConsoleTabIntoView(groupId);
  }

  void _moveConsoleGroup(int delta, {required bool focusList}) {
    final items = _consoleRailItems;
    if (items.isEmpty) return;

    final activeId = _activeConsoleGroupId;
    var current = items.indexWhere((item) => item.id == activeId);
    if (current < 0) current = 0;

    var next = (current + delta) % items.length;
    if (next < 0) next += items.length;

    _setConsoleGroup(items[next].id, focusList: focusList);
  }

  void _activateFromKeyboard() {
    final now = DateTime.now();
    if (now.difference(_lastKeyboardActivation) < const Duration(milliseconds: 120)) {
      return;
    }
    _lastKeyboardActivation = now;

    if (_scopeStackExpanded) {
      _handleScopeStackExpanded(false);
      _ensureSearchFocus();
      return;
    }
    if (_isConsole && _railFocused) {
      _focusConsoleList();
      return;
    }
    _activate();
  }

  Future<void> _activate([LdCommandItem? item]) async {
    final target = item ?? controller.selectedItem;
    if (target == null || target.disabled) return;

    if (_isConsole && _railFocused) {
      setState(() => _railFocused = false);
    }

    await controller.activate(target, context);
    if (!mounted) return;
    _ensureSearchFocus();
    _revealSelection();
  }

  void _goBack() {
    if (controller.canPopTier) {
      controller.popTier();
      _ensureSearchFocus();
      _revealSelection();
      return;
    }

    if (_isConsole) {
      if (_railFocused) {
        _dismiss();
        return;
      }
      setState(() => _railFocused = true);
      _ensureSearchFocus();
      _scrollConsoleTabIntoView(_activeConsoleGroupId);
      return;
    }

    _dismiss();
  }

  void _dismiss() {
    if (_closing) return;
    _closing = true;
    controller.close();
    Navigator.of(context).pop();
  }

  void _handleScrimTap() {
    // While the deck is open, the backdrop collapses it instead of
    // dismissing the palette.
    if (_scopeStackExpanded) {
      _handleScopeStackExpanded(false);
      return;
    }
    _dismiss();
  }

  String get _placeholder {
    final hint = controller.deepestScope?.searchHint;
    if (hint == null || hint.isEmpty) return 'Search commands…';

    // Scope hints may be a complete placeholder ("Search files…") or the
    // prototype-style subject ("files"). Support both without doubling the
    // verb when a caller already supplied one.
    final lower = hint.toLowerCase();
    if (lower.startsWith('search ') || hint.endsWith('…') || hint.endsWith('...')) {
      return hint;
    }
    return 'Search $hint…';
  }

  String get _escapeLabel {
    if (controller.canPopTier) return 'Back';
    if (_isConsole) return _railFocused ? 'Close' : 'Groups';
    return 'Close';
  }

  bool get _canClimb => controller.canPopTier || controller.canPopScope;

  Widget _buildKeyboardShortcuts({required Widget child}) {
    void moveVertically(int delta) {
      if (_isConsole && _railFocused) {
        _moveConsoleGroup(delta, focusList: false);
        return;
      }
      _moveSelection(delta);
    }

    void moveGroup(int delta) {
      if (_isConsole && !controller.canPopTier) {
        _moveConsoleGroup(delta, focusList: true);
        return;
      }
      _jumpGroup(delta);
    }

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => moveVertically(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => moveVertically(-1),
        const SingleActivator(LogicalKeyboardKey.tab): () => moveGroup(1),
        const SingleActivator(LogicalKeyboardKey.tab, shift: true): () => moveGroup(-1),
        const SingleActivator(LogicalKeyboardKey.enter): _activateFromKeyboard,
        const SingleActivator(LogicalKeyboardKey.numpadEnter): _activateFromKeyboard,
        const SingleActivator(LogicalKeyboardKey.escape): _goBack,
      },
      child: child,
    );
  }

  Widget _buildSearchBar(LdTheme theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
      child: Row(
        children: [
          Icon(LucideIcons.search, size: 19, color: theme.textMuted),
          const SizedBox(width: 8),
          Expanded(child: _buildSearchField(theme)),
          const SizedBox(width: 8),
          _buildCloseButton(),
        ],
      ),
    );
  }

  Widget _buildSearchField(LdTheme theme) {
    return TextField(
      key: LdCommandPalette.searchFieldKey,
      controller: _queryController,
      focusNode: _searchFocus,
      autofocus: true,
      cursorColor: theme.primaryColor,
      cursorWidth: 1.5,
      onChanged: controller.setQuery,
      onSubmitted: (_) => _activateFromKeyboard(),
      onTap: () {
        if (_isConsole && _railFocused) {
          setState(() => _railFocused = false);
        }
      },
      style: TextStyle(
        color: theme.text,
        fontSize: theme.paragraphSize(LdSize.m),
      ),
      decoration: InputDecoration(
        isDense: true,
        border: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(vertical: 6),
        hintText: _placeholder,
        hintStyle: TextStyle(
          color: theme.textMuted,
          fontSize: theme.paragraphSize(LdSize.m),
        ),
      ),
    );
  }

  Widget _buildCloseButton() {
    final closeLabel = LiquidLocalizations.of(context).close;
    return Tooltip(
      message: closeLabel,
      child: LdButton.ghost(
        key: LdCommandPalette.closeButtonKey,
        size: LdSize.s,
        noFocusOnTap: true,
        autoLoading: false,
        onPressed: _dismiss,
        child: Semantics(
          label: closeLabel,
          child: const Icon(LucideIcons.x),
        ),
      ),
    );
  }

  Widget _buildTierBar(LdTheme theme) {
    if (!controller.canPopTier) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Row(
        children: [
          LdButton.ghost(
            size: LdSize.s,
            noFocusOnTap: true,
            autoLoading: false,
            onPressed: _goBack,
            leading: const Icon(LucideIcons.arrowLeft),
            child: const Text('Back'),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: LdText.lxs(
              controller.tierTitle ?? '',
              color: theme.textMuted,
              fontWeight: FontWeight.w700,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(LdTheme theme, {bool console = false}) {
    final groups = controller.visibleGroups;

    if (groups.isEmpty) {
      return Padding(
        padding: theme.pad(size: LdSize.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.search, color: theme.textMuted, size: 20),
            SizedBox(height: theme.paddingSize(size: LdSize.s)),
            LdText.ps(
              controller.query.isEmpty ? 'No commands here' : 'No commands match “${controller.query}”',
              color: theme.textMuted,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    final showGroupHeaders =
        !controller.canPopTier && (!console || (_activeConsoleGroupId == null && groups.length > 1));

    return LdScrollEdgeFade(
      controller: _scrollController,
      fadeColor: theme.surface,
      topScrimExtent: 0,
      child: SingleChildScrollView(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _buildRows(groups, showGroupHeaders: showGroupHeaders),
        ),
      ),
    );
  }

  List<Widget> _buildRows(
    List<LdCommandGroup> groups, {
    required bool showGroupHeaders,
  }) {
    final rows = <Widget>[];
    var itemIndex = 0;

    for (var groupIndex = 0; groupIndex < groups.length; groupIndex++) {
      final group = groups[groupIndex];
      if (showGroupHeaders) {
        rows.add(_GroupHeader(group: group, isFirst: groupIndex == 0));
      }
      for (final item in group.items) {
        final index = itemIndex++;
        final key = _rowKeys.putIfAbsent(
          item.id,
          () => GlobalKey(debugLabel: 'LdCommandPalette.row.${item.id}'),
        );
        rows.add(
          KeyedSubtree(
            key: ValueKey<String>('LdCommandPalette.row.${item.id}'),
            child: LdCommandPaletteRow(
              key: key,
              paletteController: controller,
              item: item,
              selected: index == controller.selectedIndex,
              onTap: () => _activate(item),
              onHover: () => controller.selectIndex(index),
            ),
          ),
        );
      }
    }

    return rows;
  }

  Widget _buildFooter(LdTheme theme, {bool console = false}) {
    final count = controller.visibleItems.length;
    final countLabel = count == 1 ? '1 command' : '$count commands';

    final hints = <Widget>[
      if (console && _railFocused) ...[
        const _FooterHint(keys: ['↑', '↓'], label: 'Groups'),
        const _FooterHint(keys: ['↵'], label: 'List'),
        const _FooterHint(keys: ['Esc'], label: 'Close'),
      ] else ...[
        const _FooterHint(keys: ['↑', '↓'], label: 'Navigate'),
        if (console && !controller.canPopTier)
          const _FooterHint(keys: ['Tab'], label: 'Filter group')
        else
          const _FooterHint(keys: ['↵'], label: 'Open'),
        if (_canClimb) const _FooterHint(keys: ['⌫'], label: 'Up'),
        _FooterHint(keys: const ['Esc'], label: _escapeLabel),
      ],
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.maxWidth < 640;
        final countText = LdText.lxs(
          countLabel,
          key: LdCommandPalette.footerCountKey,
          color: theme.textMuted,
          fontWeight: FontWeight.w400,
          textAlign: TextAlign.center,
        );

        if (stacked) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: hints,
                ),
                const SizedBox(height: 6),
                Center(child: countText),
              ],
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              for (final hint in hints) ...[hint, const SizedBox(width: 14)],
              const Spacer(),
              countText,
            ],
          ),
        );
      },
    );
  }

  BoxDecoration _panelDecoration(LdTheme theme, {required bool inSheet}) {
    return BoxDecoration(
      color: theme.surface,
      borderRadius: inSheet ? null : theme.radius(LdSize.l),
      border: inSheet
          ? null
          : Border.all(
              color: theme.floatingBorder,
              width: theme.borderWidth,
            ),
      boxShadow: inSheet
          ? null
          : [
              BoxShadow(
                color: theme.palette.neutral.relative(true, 0).withValues(alpha: 0.28),
                blurRadius: 48,
                offset: const Offset(0, 18),
              ),
            ],
    );
  }

  Widget _buildPanel(
    LdTheme theme, {
    required bool inSheet,
    required List<LdSpringState> scopeStates,
  }) {
    return OverlayPortal.overlayChildLayoutBuilder(
      controller: _scopeOverlayController,
      overlayChildBuilder: (overlayContext, info) => _buildScopeOverlay(
        overlayContext,
        info,
        inSheet: inSheet,
        scopeStates: scopeStates,
      ),
      child: _buildPanelSurface(theme, inSheet: inSheet),
    );
  }

  /// The scope deck floats in the root overlay, centered above the palette.
  ///
  /// Keeping it out of the panel's layout lets the cards paint above the
  /// panel's bounds while the shell moves the palette down to reveal the full
  /// expanded stack.
  Widget _buildScopeOverlay(
    BuildContext context,
    OverlayChildLayoutInfo info, {
    required bool inSheet,
    required List<LdSpringState> scopeStates,
  }) {
    final topLeft = MatrixUtils.transformPoint(
      info.childPaintTransform,
      Offset.zero,
    );
    final availableHeight = math.max(0.0, topLeft.dy - 24);
    final maxExpandedHeight = inSheet ? availableHeight : _maxScopeStackHeight();
    final layout = _scopeStackLayout(
      scopeStates,
      maxExpandedHeight: maxExpandedHeight,
    );
    return Positioned(
      left: topLeft.dx,
      bottom: info.overlaySize.height - topLeft.dy + 8,
      width: math.max(0, info.childSize.width),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: _ScopeStack(
          scopes: controller.mountedScopes,
          activeScopeIds: [for (final scope in controller.activeScopes) scope.id],
          activeScopeId: controller.activeScopeId,
          expanded: _scopeStackExpanded,
          layout: layout,
          onActivate: _activateScope,
          onExpandedChanged: _handleScopeStackExpanded,
        ),
      ),
    );
  }

  Widget _buildPanelSurface(LdTheme theme, {required bool inSheet}) {
    if (widget.presentation == LdCommandPalettePresentation.console) {
      final compact = MediaQuery.sizeOf(context).width < 760;
      return _buildConsolePanel(theme, inSheet: inSheet, compact: compact);
    }

    final fillsHeight = widget.presentation == LdCommandPalettePresentation.dock;

    return Container(
      key: LdCommandPalette.panelKey,
      decoration: _panelDecoration(theme, inSheet: inSheet),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: fillsHeight ? MainAxisSize.max : MainAxisSize.min,
          children: [
            _buildSearchBar(theme),
            if (controller.canPopTier) _buildTierBar(theme),
            const LdDivider(),
            Flexible(fit: FlexFit.loose, child: _buildBody(theme)),
            const LdDivider(),
            _buildFooter(theme),
          ],
        ),
      ),
    );
  }

  String _consoleRailHint() {
    if (controller.canPopTier) return 'Esc goes back one tier';
    if (_railFocused) return '↵ opens the list · Esc closes';
    return 'Tab filters to the next group';
  }

  Widget _buildConsolePanel(
    LdTheme theme, {
    required bool inSheet,
    required bool compact,
  }) {
    final commandPane = _buildBody(theme, console: true);

    return Container(
      key: LdCommandPalette.panelKey,
      decoration: _panelDecoration(theme, inSheet: inSheet),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.max,
          children: [
            _buildSearchBar(theme),
            if (controller.canPopTier) _buildTierBar(theme),
            const LdDivider(),
            _buildConsoleBody(theme, commandPane, compact: compact),
            const LdDivider(),
            _ConsoleDetailStrip(
              item: controller.selectedItem,
              compact: compact,
            ),
            _buildFooter(theme, console: true),
          ],
        ),
      ),
    );
  }

  Widget _buildConsoleBody(
    LdTheme theme,
    Widget commandPane, {
    required bool compact,
  }) {
    if (compact) {
      return Expanded(
        child: Column(
          children: [
            _ConsoleGroupTabs(
              items: _consoleRailItems,
              activeId: _activeConsoleGroupId,
              focused: _railFocused,
              onSelected: (id) => _setConsoleGroup(id, focusList: true),
              scrollController: _consoleTabScrollController,
            ),
            const LdDivider(),
            Expanded(child: commandPane),
          ],
        ),
      );
    }

    return Expanded(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ConsoleGroupRail(
            items: _consoleRailItems,
            activeId: _activeConsoleGroupId,
            focused: _railFocused,
            hintText: _consoleRailHint(),
            onSelected: (id) => _setConsoleGroup(id, focusList: true),
            scrollController: _consoleRailScrollController,
          ),
          AnimatedContainer(
            key: LdCommandPalette.consoleFocusDividerKey,
            duration: _consoleFocusDuration,
            width: _railFocused ? 2 : theme.borderWidth,
            color: _railFocused ? theme.primaryColor : theme.border,
          ),
          Expanded(
            child: AnimatedOpacity(
              key: LdCommandPalette.consoleFocusOpacityKey,
              duration: _consoleFocusDuration,
              opacity: _railFocused ? 0.62 : 1,
              child: commandPane,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScrim() {
    final theme = LdTheme.of(context);
    return Positioned.fill(
      child: GestureDetector(
        key: LdCommandPalette.scrimKey,
        behavior: HitTestBehavior.opaque,
        onTap: _handleScrimTap,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: ColoredBox(
            color: theme.palette.neutral.relative(true, 0).withValues(alpha: 0.16),
          ),
        ),
      ),
    );
  }

  double _collapsedPanelTop(Size size) {
    final compact = size.width < 600;
    return switch (widget.presentation) {
      LdCommandPalettePresentation.dock => compact ? 104.0 : 112.0,
      LdCommandPalettePresentation.console => math.max(
          32.0,
          (size.height - math.min(600.0, size.height * 0.82)) / 2,
        ),
      LdCommandPalettePresentation.spotlight => math.max(
          size.height * (compact ? 0.07 : 0.13),
          104.0,
        ),
    };
  }

  Widget _buildFloatingPanel(
    BuildContext context,
    Widget panel,
    _ScopeStackLayout scopeLayout,
  ) {
    final size = MediaQuery.sizeOf(context);
    final baseTop = _collapsedPanelTop(size);
    // The overlay places the stack's bottom eight pixels above the panel. A
    // 24px offset therefore keeps the stack's top at least 16px on screen at
    // every point of the shared spring animation.
    final top = math.max(baseTop, scopeLayout.visibleExtent + 24);
    return _buildFloatingPanelAt(context, panel, top);
  }

  Widget _buildFloatingPanelAt(BuildContext context, Widget panel, double top) {
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < 600;
    final reduceMotion = !_animationsEnabled(context);

    final lifted = _PaletteLift(
      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 120),
      slideFrom: widget.presentation == LdCommandPalettePresentation.dock ? const Offset(18, 0) : const Offset(0, 10),
      child: panel,
    );

    if (widget.presentation == LdCommandPalettePresentation.dock) {
      return Padding(
        padding: EdgeInsets.fromLTRB(
          compact ? 8 : 24,
          top,
          compact ? 8 : 24,
          compact ? 8 : 24,
        ),
        child: Align(
          alignment: Alignment.centerRight,
          child: SizedBox(
            width: compact ? double.infinity : 420,
            height: double.infinity,
            child: lifted,
          ),
        ),
      );
    }

    if (widget.presentation == LdCommandPalettePresentation.console) {
      final consoleCompact = size.width < 760;
      final maxHeight = math.min(600.0, size.height * 0.82);
      return Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            consoleCompact ? 8 : 32,
            top,
            consoleCompact ? 8 : 32,
            consoleCompact ? 8 : 32,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 900,
              maxHeight: math.max(0.0, math.min(maxHeight, size.height - top - 32)),
            ),
            child: lifted,
          ),
        ),
      );
    }

    final maxHeight = size.height * (compact ? 0.78 : 0.68);
    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: EdgeInsets.only(
          top: top,
          left: compact ? 8 : 24,
          right: compact ? 8 : 24,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 620,
            maxHeight: math.max(0, math.min(maxHeight, size.height - top - 24)),
          ),
          child: lifted,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final size = MediaQuery.sizeOf(context);
    final inSheet = context.isInSheet;
    final scopeCount = controller.mountedScopes.length;
    final reduceMotion = !_animationsEnabled(context);

    // One chain drives both the palette's offset and the card offsets. The
    // overlay child is built from the same states, so a card can never be
    // clipped by a stack viewport that is animating on a different clock.
    return LdChainedSprings(
      count: scopeCount,
      initialPosition: _scopeStackExpanded ? 1.0 : 0.0,
      targetPosition: _scopeStackExpanded ? 1.0 : 0.0,
      overriden: reduceMotion,
      mass: _scopeSpringMass,
      springConstant: _scopeSpringConstant,
      dampingCoefficient: _scopeSpringDamping,
      builder: (context, scopeStates, _) {
        final panel = _buildPanel(
          theme,
          inSheet: inSheet,
          scopeStates: scopeStates,
        );

        final Widget content;
        if (inSheet) {
          final factor = switch (widget.presentation) {
            LdCommandPalettePresentation.dock => 0.8,
            LdCommandPalettePresentation.console => 0.82,
            LdCommandPalettePresentation.spotlight => 0.72,
          };
          content = SizedBox(height: size.height * factor, child: panel);
        } else {
          final scopeLayout = _scopeStackLayout(
            scopeStates,
            maxExpandedHeight: _maxScopeStackHeight(),
          );
          content = Stack(
            children: [
              _buildScrim(),
              _buildFloatingPanel(context, panel, scopeLayout),
            ],
          );
        }

        return _buildKeyboardShortcuts(child: content);
      },
    );
  }
}

class _PaletteLift extends StatelessWidget {
  const _PaletteLift({
    required this.child,
    required this.slideFrom,
    required this.duration,
  });

  final Widget child;
  final Offset slideFrom;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (duration == Duration.zero) {
      return KeyedSubtree(key: LdCommandPalette.panelLiftKey, child: child);
    }
    return KeyedSubtree(
      key: LdCommandPalette.panelLiftKey,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: duration,
        curve: Curves.easeOutCubic,
        child: child,
        builder: (context, value, child) {
          return Transform.translate(
            offset: Offset(
              slideFrom.dx * (1 - value),
              slideFrom.dy * (1 - value),
            ),
            child: child,
          );
        },
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.group, required this.isFirst});

  final LdCommandGroup group;
  final bool isFirst;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return LdListItem(
      padding: EdgeInsets.fromLTRB(8, isFirst ? 2 : 12, 8, 4),
      leading: group.icon == null ? null : Icon(group.icon, size: 12, color: theme.textMuted),
      title: Row(
        children: [
          Text(
            group.title.toUpperCase(),
            style: TextStyle(
              color: theme.textMuted,
              fontSize: theme.labelSize(LdSize.xs),
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Container(height: 1, color: theme.border)),
        ],
      ),
    );
  }
}

/// A deck of scope cards that fans out above the palette.
///
/// Collapsed, it behaves like the notification stack: the active scope is in
/// front and the other scopes peek out behind it. Tapping a collapsed deck
/// only fans the cards out; peeking cards cannot be activated until the deck
/// is open. Tapping an open card activates that scope and collapses the deck
/// while deeper and sibling scopes stay mounted but dimmed. The deck drops
/// downward as it closes.
class _ScopeStack extends StatefulWidget {
  const _ScopeStack({
    required this.scopes,
    required this.activeScopeIds,
    required this.activeScopeId,
    required this.expanded,
    required this.layout,
    required this.onActivate,
    required this.onExpandedChanged,
  });

  /// Every mounted scope, including scopes below the active one.
  final List<LdCommandScope> scopes;

  /// The active root-to-leaf path. Scopes outside this path are dimmed.
  final List<String> activeScopeIds;

  /// The scope currently driving the palette.
  final String? activeScopeId;

  /// Whether the deck is fanned out.
  final bool expanded;

  /// Shared layout computed from the same spring states as the palette.
  final _ScopeStackLayout layout;

  final ValueChanged<String> onActivate;
  final ValueChanged<bool> onExpandedChanged;

  @override
  State<_ScopeStack> createState() => _ScopeStackState();
}

class _ScopeStackState extends State<_ScopeStack> with SingleTickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  late final AnimationController _dismissController;

  @override
  void initState() {
    super.initState();
    _dismissController = AnimationController(
      vsync: this,
      duration: _scopeDismissDuration,
    );
  }

  @override
  void didUpdateWidget(covariant _ScopeStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.expanded == widget.expanded) return;

    if (widget.expanded || !_animationsEnabled(context)) {
      _dismissController
        ..stop()
        ..value = 0;
      return;
    }

    // Let the dismissed deck drop below the palette, then bring the collapsed
    // representation back from the same direction. The cards stay mounted so
    // their counters and element identity survive the transition.
    _dismissController.forward(from: 0);
  }

  @override
  void dispose() {
    _dismissController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  double get _dismissArc {
    final t = Curves.easeInOut.transform(_dismissController.value);
    return math.sin(t * math.pi);
  }

  void _toggle() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    widget.onExpandedChanged(!widget.expanded);
  }

  void _handleCardTap(LdCommandScope scope) {
    if (!widget.expanded) {
      _toggle();
      return;
    }
    if (scope.id == widget.activeScopeId) {
      _toggle();
      return;
    }
    widget.onActivate(scope.id);
    widget.onExpandedChanged(false);
  }

  @override
  Widget build(BuildContext context) {
    final layout = widget.layout;
    if (widget.scopes.isEmpty || layout.count == 0) {
      return const SizedBox.shrink();
    }

    final activePath = widget.activeScopeIds.toSet();
    final count = widget.scopes.length;

    int depthFor(int index) => layout.depths[index];

    // Paint the active card last so it sits in front of ancestors and dimmed
    // descendants while collapsed.
    final paintOrder = [for (var i = 0; i < count; i++) i]..sort((a, b) {
        final depth = depthFor(b).compareTo(depthFor(a));
        return depth != 0 ? depth : a.compareTo(b);
      });

    final children = <Widget>[];
    for (final i in paintOrder) {
      final scope = widget.scopes[i];
      final isActive = scope.id == widget.activeScopeId;
      final inActivePath = activePath.contains(scope.id);
      final depth = depthFor(i);
      final visualDepth = math.min(depth, _scopeStackMaxCollapsedDepth + 1);
      final hidden = layout.hidden[i];
      final t = layout.progress[i];

      var collapsedOpacity = hidden ? 0.0 : math.max(0.0, 1 - visualDepth * 0.18);
      if (!inActivePath) collapsedOpacity *= 0.35;
      final expandedOpacity = inActivePath ? 1.0 : 0.38;
      final opacity = _lerp(collapsedOpacity, expandedOpacity, t).clamp(0.0, 1.0);

      children.add(
        Positioned(
          key: ValueKey('scope-position-${scope.id}'),
          left: 0,
          right: 0,
          bottom: layout.localBottoms[i],
          height: layout.cardHeight,
          child: AnimatedBuilder(
            animation: _dismissController,
            builder: (context, child) {
              final arc = _dismissArc;
              return Transform.translate(
                offset: Offset(0, _scopeDismissOffset * arc),
                child: child,
              );
            },
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Transform.scale(
                scale: layout.scales[i],
                alignment: Alignment.bottomCenter,
                child: IgnorePointer(
                  ignoring: opacity <= 0.01,
                  child: Opacity(
                    opacity: opacity,
                    child: _ScopeStackCard(
                      key: ValueKey('scope-card-${scope.id}'),
                      scope: scope,
                      active: isActive,
                      height: layout.cardHeight,
                      badgeCount: count,
                      actionLabel: widget.expanded
                          ? isActive
                              ? 'Collapse scope ${scope.title}'
                              : 'Activate scope ${scope.title}'
                          : 'Expand scope ${scope.title}',
                      onTap: () => _handleCardTap(scope),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return KeyedSubtree(
      key: LdCommandPalette.scopeStackKey,
      child: SizedBox(
        height: layout.visibleExtent,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            ClipRect(
              child: SingleChildScrollView(
                controller: _scrollController,
                reverse: true,
                physics: widget.expanded && layout.expandedContentHeight > layout.visibleExtent + 0.5
                    ? const ClampingScrollPhysics()
                    : const NeverScrollableScrollPhysics(),
                child: SizedBox(
                  height: math.max(
                    layout.expandedContentHeight,
                    layout.visibleExtent,
                  ),
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: _toggle,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: children,
                    ),
                  ),
                ),
              ),
            ),
            // The state keys are markers, not wrappers. Keeping them outside
            // the card subtree means expanding never remounts cards or the
            // active card's counter. Filling the stack preserves the
            // geometry exposed by the old keyed wrapper.
            Positioned.fill(
              key: widget.expanded ? LdCommandPalette.scopeStackExpandedKey : LdCommandPalette.scopeStackCollapsedKey,
              child: const SizedBox.expand(),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScopeStackCard extends StatelessWidget {
  const _ScopeStackCard({
    super.key,
    required this.scope,
    required this.active,
    required this.height,
    required this.actionLabel,
    required this.onTap,
    required this.badgeCount,
  });

  final LdCommandScope scope;
  final bool active;
  final double height;
  final int badgeCount;
  final String actionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);

    final card = Material(
      type: MaterialType.transparency,
      child: Container(
        key: LdCommandPalette.scopeCardKey(scope.id),
        width: double.infinity,
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: theme.surface,
          borderRadius: theme.radius(LdSize.m),
          border: Border.all(
            color: active ? theme.primaryColor : theme.floatingBorder,
            width: active ? 1.5 : theme.borderWidth,
          ),
          boxShadow: [ldShadowSticky],
        ),
        child: Row(
          children: [
            if (scope.leading != null) ...[
              IconTheme.merge(
                data: IconThemeData(size: 16, color: theme.textMuted),
                child: scope.leading!,
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                scope.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: theme.text,
                  fontSize: theme.labelSize(LdSize.s),
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: _scopeCardTrailingWidth,
              height: 24,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: theme.primaryColor,
                    borderRadius: theme.radius(LdSize.xs),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: TextStyle(
                      color: theme.primaryColorText,
                      fontSize: theme.labelSize(LdSize.xs),
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Semantics(
      button: true,
      label: actionLabel,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: card,
        ),
      ),
    );
  }
}

class _FooterHint extends StatelessWidget {
  const _FooterHint({required this.keys, required this.label});

  final List<String> keys;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < keys.length; i++) ...[
          if (i > 0) const SizedBox(width: 2),
          _Keycap(label: keys[i]),
        ],
        SizedBox(width: theme.paddingSize(size: LdSize.xs)),
        LdText.lxs(
          label,
          color: theme.textMuted,
          fontWeight: FontWeight.w400,
        ),
      ],
    );
  }
}

class _Keycap extends StatelessWidget {
  const _Keycap({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: theme.neutralShade(2),
        borderRadius: theme.radius(LdSize.xs),
        border: Border.all(color: theme.border, width: theme.borderWidth),
      ),
      child: LdText.lxs(
        label,
        color: theme.textMuted,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}
