import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/src/compose/compose_option.dart';
import 'package:liquid_flutter_ai/src/models/agent_task.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

const _taskOptionSize = LdSize.m;
const _taskLabelMaxWidth = 170.0;
const _taskMenuVisibleRows = 3;

/// Compact task list option for the `LdComposeBar.options` row.
///
/// Shows the focused task (the in-progress task, or the last non-terminal
/// task) with its status indicator and the done/total count. The label lives
/// in a one-line clipped viewport that smoothly scrolls to the focused task
/// whenever the plan advances. Tapping opens a popover with the full plan,
/// edge fades, and an animated scroll to the focused row. Renders nothing when
/// [tasks] is empty.
class LdAgentTaskOption extends StatefulWidget {
  final List<LdAgentTask> tasks;

  const LdAgentTaskOption({super.key, required this.tasks});

  @override
  State<LdAgentTaskOption> createState() => _LdAgentTaskOptionState();
}

class _LdAgentTaskOptionState extends State<LdAgentTaskOption> {
  final _labelScrollController = ScrollController();
  var _scrollScheduled = false;

  @override
  void initState() {
    super.initState();
    _scheduleLabelScroll(animate: false);
  }

  @override
  void didUpdateWidget(covariant LdAgentTaskOption oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldIndex = _focusIndex(oldWidget.tasks);
    final newIndex = _focusIndex(widget.tasks);
    final oldFocusId = oldIndex >= 0 ? oldWidget.tasks[oldIndex].id : null;
    final newFocusId = newIndex >= 0 ? widget.tasks[newIndex].id : null;
    if (oldFocusId != newFocusId) {
      _scheduleLabelScroll(animate: true);
    }
  }

  void _scheduleLabelScroll({required bool animate}) {
    if (_scrollScheduled) return;
    _scrollScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollScheduled = false;
      if (mounted) {
        _scrollLabelToFocus(animate: animate);
      }
    });
  }

  @override
  void dispose() {
    _labelScrollController.dispose();
    super.dispose();
  }

  double _labelLineHeight(BuildContext context) {
    final theme = LdTheme.of(context);
    return theme.labelSize(_taskOptionSize) *
        ldLineHeight(LdTextType.label, size: _taskOptionSize);
  }

  double _labelWidth(BuildContext context, String text) {
    final theme = LdTheme.of(context);
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: ldBuildTextStyle(theme, LdTextType.label, _taskOptionSize),
      ),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout();
    try {
      return painter.width.ceilToDouble().clamp(0.0, _taskLabelMaxWidth) + 1;
    } finally {
      painter.dispose();
    }
  }

  void _scrollLabelToFocus({required bool animate}) {
    if (!mounted || !_labelScrollController.hasClients) {
      return;
    }
    final index = _focusIndex(widget.tasks);
    if (index < 0) {
      return;
    }
    final maxExtent = _labelScrollController.position.maxScrollExtent;
    final target = (index * _labelLineHeight(context)).clamp(0.0, maxExtent);
    if (!animate || ldDisableAnimations) {
      _labelScrollController.jumpTo(target);
      return;
    }
    unawaited(
      _labelScrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tasks = widget.tasks;
    if (tasks.isEmpty) {
      return const SizedBox.shrink();
    }

    final theme = LdTheme.of(context, listen: true);
    final focusIndex = _focusIndex(tasks);
    final focusTask = tasks[focusIndex];
    final doneCount = tasks
        .where((task) => task.status == LdAgentTaskStatus.done)
        .length;
    final lineHeight = _labelLineHeight(context);
    final labelWidth = _labelWidth(context, focusTask.label);

    return LdContextMenu(
      placeAboveTrigger: true,
      positionMode: LdContextPositionMode.relativeTrigger,
      zoomMode: LdContextZoomMode.never,
      scaleFromTrigger: false,
      menuBuilder: (menuContext) =>
          _TaskMenu(tasks: tasks, focusIndex: focusIndex),
      builder: (context, isShuttle, trigger, isOpen, child) {
        return LdComposeOption(
          leading: _taskIndicator(
            theme,
            focusTask,
            size: theme.labelSize(_taskOptionSize) * 0.8,
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$doneCount/${tasks.length}'),
              ldSpacerXS,
              Icon(isOpen ? LucideIcons.chevronUp : LucideIcons.chevronDown),
            ],
          ),
          maxWidth: _taskLabelMaxWidth,
          active: isOpen,
          onPressed: trigger,
          child: SizedBox(
            width: labelWidth,
            height: lineHeight,
            child: ClipRect(
              child: SingleChildScrollView(
                controller: _labelScrollController,
                physics: const NeverScrollableScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final task in tasks)
                      SizedBox(
                        height: lineHeight,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            task.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TaskMenu extends StatefulWidget {
  final List<LdAgentTask> tasks;
  final int focusIndex;

  const _TaskMenu({required this.tasks, required this.focusIndex});

  @override
  State<_TaskMenu> createState() => _TaskMenuState();
}

class _TaskMenuState extends State<_TaskMenu> {
  static const _menuKey = ValueKey('ld-agent-task-menu');
  static const _dividerHeight = 1.0;

  final _scrollController = ScrollController();
  final _rowKeys = <String, GlobalKey>{};
  var _scrollGeneration = 0;

  @override
  void initState() {
    super.initState();
    _scheduleScrollToFocus(animate: true);
  }

  @override
  void didUpdateWidget(covariant _TaskMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    final taskIds = widget.tasks.map((task) => task.id).toSet();
    _rowKeys.removeWhere((id, _) => !taskIds.contains(id));
    final oldFocusId = oldWidget.focusIndex < oldWidget.tasks.length
        ? oldWidget.tasks[oldWidget.focusIndex].id
        : null;
    final newFocusId = widget.focusIndex < widget.tasks.length
        ? widget.tasks[widget.focusIndex].id
        : null;
    if (oldFocusId != newFocusId) {
      _scheduleScrollToFocus(animate: true);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  GlobalKey _keyFor(String id) => _rowKeys.putIfAbsent(id, GlobalKey.new);

  void _scheduleScrollToFocus({required bool animate}) {
    final generation = ++_scrollGeneration;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || widget.focusIndex < 0 || generation != _scrollGeneration) {
        return;
      }
      if (animate && !ldDisableAnimations) {
        await Future<void>.delayed(const Duration(milliseconds: 160));
        if (!mounted || generation != _scrollGeneration) {
          return;
        }
      }
      final task = widget.tasks[widget.focusIndex];
      final rowContext = _keyFor(task.id).currentContext;
      if (rowContext == null || !rowContext.mounted) {
        return;
      }
      await Scrollable.ensureVisible(
        rowContext,
        alignment: 0.5,
        duration: animate && !ldDisableAnimations
            ? const Duration(milliseconds: 240)
            : Duration.zero,
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    final rowHeight = _taskRowHeight(theme);
    final padding = theme.paddingSize(size: LdSize.s);
    final rowExtent = rowHeight + padding * 2;
    final count = widget.tasks.length;
    final dividerCount = math.max(0, count - 1) * _dividerHeight;
    final contentHeight = rowExtent * count + dividerCount;
    final maxHeight = rowExtent * _taskMenuVisibleRows +
        (_taskMenuVisibleRows - 1) * _dividerHeight;
    final viewportHeight = math.min(contentHeight, maxHeight);

    return ConstrainedBox(
      key: _menuKey,
      constraints: const BoxConstraints(maxWidth: 360),
      child: SizedBox(
        height: viewportHeight,
        width: double.infinity,
        child: LdScrollEdgeFade(
          fadeColor: theme.surface,
          controller: _scrollController,
          topScrimExtent: 0,
          bottomScrimExtent: 0,
          fadeExtent: rowExtent * 0.25,
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(
              context,
            ).copyWith(scrollbars: false),
            child: SingleChildScrollView(
              controller: _scrollController,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < widget.tasks.length; i++) ...[
                    if (i > 0) const LdDivider(height: _dividerHeight),
                    KeyedSubtree(
                      key: _keyFor(widget.tasks[i].id),
                      child: SizedBox(
                        height: rowExtent,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: padding),
                          child: _TaskRow(task: widget.tasks[i]),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

double _taskRowHeight(LdTheme theme) {
  // LdIndicator paints at customSize * 1.6 (see indicators.dart).
  final indicatorHeight = theme.labelSize(LdSize.s) * 1.6;
  final labelHeight =
      theme.labelSize(LdSize.s) *
      ldLineHeight(LdTextType.label, size: LdSize.s);
  return indicatorHeight > labelHeight ? indicatorHeight : labelHeight;
}


/// Index of the task that should stay visible while collapsed.
///
/// Prefers the in-progress task; otherwise the last task that is not done or
/// failed; otherwise the last task.
int _focusIndex(List<LdAgentTask> tasks) {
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

LdIndicatorType _indicatorType(LdAgentTaskStatus status) {
  return switch (status) {
    LdAgentTaskStatus.pending => LdIndicatorType.pending,
    LdAgentTaskStatus.inProgress => LdIndicatorType.loading,
    LdAgentTaskStatus.done => LdIndicatorType.success,
    LdAgentTaskStatus.failed => LdIndicatorType.error,
  };
}

LdIndicator _taskIndicator(LdTheme theme, LdAgentTask task, {double? size}) {
  return LdIndicator(
    customSize: size ?? theme.labelSize(LdSize.s),
    type: _indicatorType(task.status),
  );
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
        _taskIndicator(theme, task),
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
