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

class _LdCommandPaletteShellState extends State<LdCommandPaletteShell> {
  late final TextEditingController _queryController;
  late final FocusNode _searchFocus;
  late final ScrollController _scrollController;
  late final ScrollController _consoleRailScrollController;
  late final ScrollController _consoleTabScrollController;
  final Map<String, GlobalKey> _rowKeys = {};
  final Map<String, GlobalKey> _consoleTabKeys = {};
  final GlobalKey _searchInputMeasureKey = GlobalKey(
    debugLabel: 'LdCommandPalette.searchInputMeasure',
  );
  final GlobalKey _scopeChipsMeasureKey = GlobalKey(
    debugLabel: 'LdCommandPalette.scopeChipsMeasure',
  );

  bool _closing = false;
  bool _selectionForward = true;
  int _lastSelectedIndex = 0;
  String _lastQuery = '';
  String _lastScopeKey = '';
  int _lastTierDepth = 0;
  bool _railFocused = false;
  double? _searchInputWidth;
  double _chipsWidth = 0;
  DateTime _lastKeyboardActivation = DateTime.fromMillisecondsSinceEpoch(0);

  LdCommandPaletteController get controller => widget.controller;

  bool get _isConsole => widget.presentation == LdCommandPalettePresentation.console;

  Duration get _consoleFocusDuration => _animationsEnabled(context) ? const Duration(milliseconds: 90) : Duration.zero;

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

    final scopes = controller.activeScopes;
    if (scopes.isNotEmpty) {
      controller.dismissScope(scopes.last.id);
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

  bool get _canClimb => controller.canPopTier || controller.activeScopes.isNotEmpty;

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

  void _scheduleSearchBarMeasure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final inputWidth = _searchInputMeasureKey.currentContext?.size?.width;
      if (inputWidth == null || inputWidth <= 0) return;
      final chipsWidth = _scopeChipsMeasureKey.currentContext?.size?.width ?? 0;
      if (_searchInputWidth == inputWidth && (_chipsWidth - chipsWidth).abs() <= 0.5) {
        return;
      }
      setState(() {
        _searchInputWidth = inputWidth;
        _chipsWidth = chipsWidth;
      });
    });
  }

  /// Caps chips at 30% of the actual search input, not the whole bar.
  ///
  /// The input is the text field after the chips and chrome. Solving
  /// `chip = 0.3 * (input)` for the available area keeps the cap honest even
  /// though the chips themselves reduce the input width.
  double _chipMaxWidth(double totalWidth) {
    final inputWidth = _searchInputWidth;
    if (inputWidth == null) {
      // First layout: reserve the leading icon, gaps, close button and
      // padding before taking 30%.
      const estimatedChrome = 16 + 12 + 19 + 8 + 8 + 40 + 8;
      final inputArea = math.max(0.0, totalWidth - estimatedChrome);
      return inputArea * 0.3 / 1.3;
    }

    final hasChips = _chipsWidth > 0;
    final inputArea = inputWidth + (hasChips ? _chipsWidth + 8 : 0);
    return math.max(0.0, (inputArea - 8) * 0.3 / 1.3);
  }

  Widget _buildSearchBar(LdTheme theme) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _scheduleSearchBarMeasure();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
          child: Row(
            children: [
              ..._buildScopeChips(theme, constraints.maxWidth),
              Icon(LucideIcons.search, size: 19, color: theme.textMuted),
              const SizedBox(width: 8),
              Expanded(child: _buildSearchField(theme)),
              const SizedBox(width: 8),
              _buildCloseButton(),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildScopeChips(LdTheme theme, double totalWidth) {
    final chips = <Widget>[
      for (final scope in controller.activeScopes)
        _ScopeChip(
          scope: scope,
          active: scope == controller.activeScopes.last,
          onDismiss: () => controller.dismissScope(scope.id),
        ),
    ];
    if (chips.isEmpty) return const [];

    return [
      KeyedSubtree(
        key: _scopeChipsMeasureKey,
        child: ConstrainedBox(
          key: LdCommandPalette.scopeChipsKey,
          constraints: BoxConstraints(maxWidth: _chipMaxWidth(totalWidth)),
          child: LdHorizontalScroll(
            layout: LdHorizontalScrollLayout.scroll,
            hint: LdHorizontalScrollHint.edgeFade,
            initialPeek: false,
            reverse: true,
            spacing: LdSize.xs,
            fadeColor: theme.surface,
            children: chips,
          ),
        ),
      ),
      const SizedBox(width: 8),
    ];
  }

  Widget _buildSearchField(LdTheme theme) {
    return KeyedSubtree(
      key: _searchInputMeasureKey,
      child: TextField(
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

  Widget _buildPanel(LdTheme theme, {required bool inSheet}) {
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
        onTap: _dismiss,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: ColoredBox(
            color: theme.palette.neutral.relative(true, 0).withValues(alpha: 0.16),
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingPanel(BuildContext context, Widget panel) {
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
        padding: EdgeInsets.all(compact ? 8 : 24),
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
      return Center(
        child: Padding(
          padding: EdgeInsets.all(consoleCompact ? 8 : 32),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 900,
              maxHeight: math.min(600, size.height * 0.82),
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
          top: size.height * (compact ? 0.07 : 0.13),
          left: compact ? 8 : 24,
          right: compact ? 8 : 24,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 620, maxHeight: maxHeight),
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
    final panel = _buildPanel(theme, inSheet: inSheet);

    if (inSheet) {
      final factor = switch (widget.presentation) {
        LdCommandPalettePresentation.dock => 0.8,
        LdCommandPalettePresentation.console => 0.82,
        LdCommandPalettePresentation.spotlight => 0.72,
      };
      return _buildKeyboardShortcuts(
        child: SizedBox(height: size.height * factor, child: panel),
      );
    }

    return _buildKeyboardShortcuts(
      child: Stack(
        children: [
          _buildScrim(),
          _buildFloatingPanel(context, panel),
        ],
      ),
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

class _ScopeChip extends StatelessWidget {
  const _ScopeChip({
    required this.scope,
    required this.active,
    required this.onDismiss,
  });

  final LdCommandScope scope;
  final bool active;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return LdTag(
      color: active ? theme.primary : theme.palette.neutral,
      size: LdSize.xs,
      onDismiss: onDismiss,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (scope.leading != null) ...[scope.leading!, const SizedBox(width: 4)],
          Text(scope.title),
        ],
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
