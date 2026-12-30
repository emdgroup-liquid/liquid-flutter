import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/src/models/agent_task.dart';
import 'package:liquid_flutter_ai/src/tasks/agent_task_panel_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

/// How long the list stays fully open after tasks are added or removed.
const _kTaskPeekHold = Duration(milliseconds: 1100);

/// Task panel (wraps [child] via [AppBarFrame] at the bottom).
///
/// Pair with [LdComposeBar] (bottom) so both sit in the app-bar frame stack.
///
/// Collapsed by default: one task row is visible (the in-progress task, or the
/// last non-terminal task) with edge fades. An outline button expands the list.
/// When tasks are added or removed, the list briefly peeks open then collapses.
class LdAgentTaskPanel extends StatefulWidget {
  final Widget child;

  /// Host-owned task state. The widget listens for state changes and bridges
  /// [TaskAdded] / [TaskCompleted] events to generic feedback cues.
  final LdAgentTaskPanelController controller;

  const LdAgentTaskPanel({
    super.key,
    required this.child,
    required this.controller,
  });

  @override
  State<LdAgentTaskPanel> createState() => _LdAgentTaskPanelState();
}

class _LdAgentTaskPanelState extends State<LdAgentTaskPanel> {
  var _userExpanded = false;
  var _peeking = false;
  Timer? _peekTimer;
  final _scrollController = ScrollController();
  final _rowKeys = <String, GlobalKey>{};
  StreamSubscription<LdAgentTaskPanelEvent>? _controllerEventsSub;
  List<String> _lastTaskIds = const [];

  bool get _expanded => _userExpanded || _peeking;

  List<LdAgentTask> get _tasks => widget.controller.tasks;

  @override
  void initState() {
    super.initState();
    _lastTaskIds = _tasks.map((task) => task.id).toList();
    _attachController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (_tasks.length > 1) {
        _startPeek();
      } else {
        _scrollToFocus();
      }
    });
  }

  @override
  void dispose() {
    _detachController();
    _peekTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant LdAgentTaskPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _detachController(oldWidget.controller);
      _lastTaskIds = _tasks.map((task) => task.id).toList();
      _attachController();
      _pruneKeys();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        if (_tasks.length > 1) {
          _startPeek();
        } else {
          _scrollToFocus();
        }
      });
    }
  }

  void _attachController() {
    widget.controller.addListener(_handleControllerChanged);
    _controllerEventsSub = widget.controller.events.listen(
      _handleControllerEvent,
    );
  }

  void _detachController([LdAgentTaskPanelController? controller]) {
    final target = controller ?? widget.controller;
    target.removeListener(_handleControllerChanged);
    unawaited(_controllerEventsSub?.cancel());
    _controllerEventsSub = null;
  }

  void _handleControllerEvent(LdAgentTaskPanelEvent event) {
    if (!mounted) {
      return;
    }
    switch (event) {
      case TaskAdded():
      case TaskCompleted():
        unawaited(LdFeedback.emit(context, LdFeedbackEvent.tap));
    }
  }

  void _handleControllerChanged() {
    if (!mounted) {
      return;
    }
    final oldIds = _lastTaskIds.join('|');
    final newTaskIds = _tasks.map((task) => task.id).toList();
    final newIds = newTaskIds.join('|');
    _lastTaskIds = newTaskIds;
    if (oldIds == newIds) {
      // Status may have moved the focus target — keep scroll in sync even while
      // peeking (sticky user expand leaves offset alone).
      if (!_userExpanded) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToFocus());
      }
      setState(() {});
      return;
    }

    _pruneKeys();
    if (_userExpanded) {
      setState(() {});
      return;
    }
    if (_tasks.length > 1) {
      _startPeek();
    } else {
      _cancelPeek();
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToFocus());
    }
    setState(() {});
  }

  void _pruneKeys() {
    final ids = _tasks.map((t) => t.id).toSet();
    _rowKeys.removeWhere((id, _) => !ids.contains(id));
  }

  GlobalKey _keyFor(String id) => _rowKeys.putIfAbsent(id, GlobalKey.new);

  void _startPeek() {
    if (_userExpanded || ldDisableAnimations) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToFocus());
      return;
    }

    _peekTimer?.cancel();
    if (!_peeking) {
      setState(() => _peeking = true);
    }
    _peekTimer = Timer(_kTaskPeekHold, _endPeek);
    // Re-evaluate focus so the peek (and the collapse after) land on the
    // current in-progress / last non-terminal task.
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToFocus());
  }

  void _endPeek() {
    _peekTimer = null;
    if (!mounted || _userExpanded || !_peeking) {
      return;
    }
    setState(() => _peeking = false);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToFocus());
  }

  void _cancelPeek() {
    _peekTimer?.cancel();
    _peekTimer = null;
    _peeking = false;
  }

  void _toggleExpanded() {
    final willCollapse = _expanded;
    _peekTimer?.cancel();
    _peekTimer = null;
    setState(() {
      _peeking = false;
      _userExpanded = !willCollapse;
    });
    if (willCollapse) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToFocus());
    }
  }

  void _scrollToFocus() async {
    // Sticky user expand: leave their scroll alone. Peeking still updates so
    // membership / status changes retarget before collapse.
    if (!mounted || _userExpanded || _tasks.isEmpty) {
      return;
    }
    if (!_scrollController.hasClients) {
      return;
    }
    final index = ldAgentTaskFocusIndex(_tasks);
    if (index < 0) {
      return;
    }
    final rowContext = _keyFor(_tasks[index].id).currentContext;
    if (rowContext == null) {
      return;
    }

    if (ldDisableAnimations) {
      if (!rowContext.mounted) {
        return;
      }
      Scrollable.ensureVisible(
        rowContext,
        alignment: 0.5,
        duration: Duration.zero,
      );
      return;
    }

    await Future.delayed(Duration(milliseconds: 500));

    if (!rowContext.mounted) {
      return;
    }

    Scrollable.ensureVisible(
      rowContext,
      alignment: 0.5,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<LdAgentTaskPanelController>.value(
      value: widget.controller,
      child: Builder(builder: _buildPanel),
    );
  }

  Widget _buildPanel(BuildContext context) {
    if (_tasks.isEmpty) {
      return widget.child;
    }

    final theme = LdTheme.of(context, listen: true);

    return LdRawAppBar(
      addContainer: true,

      positionMode: LdAppBarPositionMode.bottom,

      attached: true,
      scrollBehavior: LdAppBarScrollBehavior.static,
      outsideDecoration: BoxDecoration(
        color: theme.surface,
        border: Border(top: BorderSide(color: theme.border)),
      ),
      content: Builder(
        builder: (context) {
          return _buildBody(context);
        },
      ),
      child: widget.child,
    );
  }

  Widget _buildBody(BuildContext context) {
    final theme = LdTheme.of(context);
    final canExpand = _tasks.length > 1;
    final rowHeight = _taskRowHeight(theme);
    final gap = theme.paddingSize(size: LdSize.s);
    final animate = !ldDisableAnimations;
    final taskCount = _tasks.length;
    final contentHeight =
        rowHeight * taskCount + gap * (taskCount > 1 ? taskCount - 1 : 0);

    final list = LdScrollEdgeFade(
      fadeColor: theme.surface,
      controller: _scrollController,
      topScrimExtent: 0,
      bottomScrimExtent: 0,
      fadeExtent: rowHeight * 0.2,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: SingleChildScrollView(
          padding: EdgeInsets.zero,
          controller: _scrollController,
          physics: _expanded
              ? const ClampingScrollPhysics()
              : const NeverScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: gap,
            children: [
              for (final task in _tasks)
                KeyedSubtree(
                  key: _keyFor(task.id),
                  child: _TaskRow(task: task),
                ),
            ],
          ),
        ),
      ),
    );

    return Row(
      crossAxisAlignment: _expanded
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Expanded(
          child: AnimatedContainer(
            duration: animate
                ? const Duration(milliseconds: 220)
                : Duration.zero,
            curve: Curves.easeOutCubic,
            height: _expanded
                ? contentHeight
                : rowHeight + 2 * (rowHeight * 0.2),
            width: double.infinity,
            child: ClipRect(child: list),
          ),
        ),
        if (canExpand) ...[
          ldHSpacerS,
          LdButton.outline(
            size: LdSize.s,
            onPressed: _toggleExpanded,
            leading: Icon(
              _expanded ? LucideIcons.chevronDown : LucideIcons.chevronUp,
            ),
            child: Text("${_tasks.length} Tasks"),
          ),
        ],
      ],
    ).padM();
  }
}

/// Index of the task that should stay visible while the panel is collapsed.
///
/// Prefers the in-progress task; otherwise the last task that is not done or
/// failed; otherwise the last task.
@visibleForTesting
int ldAgentTaskFocusIndex(List<LdAgentTask> tasks) {
  final inProgress = tasks.indexWhere(
    (task) => task.status == LdAgentTaskStatus.inProgress,
  );
  if (inProgress >= 0) {
    return inProgress;
  }
  for (var i = tasks.length - 1; i >= 0; i--) {
    final status = tasks[i].status;
    if (status != LdAgentTaskStatus.done &&
        status != LdAgentTaskStatus.failed) {
      return i;
    }
  }
  return tasks.isEmpty ? -1 : tasks.length - 1;
}

double _taskRowHeight(LdTheme theme) {
  // LdIndicator paints at customSize * 1.6 (see indicators.dart).
  final indicatorHeight = theme.labelSize(LdSize.s) * 1.6;
  final labelHeight =
      theme.labelSize(LdSize.s) *
      ldLineHeight(LdTextType.label, size: LdSize.s);
  return indicatorHeight > labelHeight ? indicatorHeight : labelHeight;
}

class _TaskRow extends StatelessWidget {
  final LdAgentTask task;

  const _TaskRow({required this.task});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        LdIndicator(
          customSize: theme.labelSize(LdSize.s),
          type: switch (task.status) {
            LdAgentTaskStatus.pending => LdIndicatorType.pending,
            LdAgentTaskStatus.inProgress => LdIndicatorType.loading,
            LdAgentTaskStatus.done => LdIndicatorType.success,
            LdAgentTaskStatus.failed => LdIndicatorType.error,
          },
        ),
        Expanded(
          child: LdText.ls(
            task.label,
            color: task.status == LdAgentTaskStatus.done
                ? theme.textMuted
                : null,
          ),
        ),
      ],
    ).spaceS();
  }
}
