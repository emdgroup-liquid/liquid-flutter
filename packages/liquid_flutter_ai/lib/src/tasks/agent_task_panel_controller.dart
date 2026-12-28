import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:liquid_flutter_ai/src/models/agent_task.dart';

/// Events emitted by [LdAgentTaskPanelController] as tasks change.
sealed class LdAgentTaskPanelEvent {
  const LdAgentTaskPanelEvent();
}

/// A task with a previously unseen id was added.
final class TaskAdded extends LdAgentTaskPanelEvent {
  final LdAgentTask task;

  const TaskAdded(this.task);
}

/// An existing task transitioned to [LdAgentTaskStatus.done].
final class TaskCompleted extends LdAgentTaskPanelEvent {
  final LdAgentTask task;

  const TaskCompleted(this.task);
}

/// Host-owned state for [LdAgentTaskPanel].
///
/// Initial tasks are seeded silently. Subsequent [setTasks] calls diff the
/// previous state and emit [TaskAdded] / [TaskCompleted] events for the
/// transitions that warrant feedback.
class LdAgentTaskPanelController extends ChangeNotifier {
  LdAgentTaskPanelController({List<LdAgentTask> tasks = const []})
    : _tasks = List.unmodifiable(tasks);

  List<LdAgentTask> _tasks;

  final StreamController<LdAgentTaskPanelEvent> _events =
      StreamController<LdAgentTaskPanelEvent>.broadcast(sync: true);

  bool _disposed = false;

  /// Broadcast event stream.
  Stream<LdAgentTaskPanelEvent> get events => _events.stream;

  /// Current tasks.
  List<LdAgentTask> get tasks => _tasks;

  /// Replaces the task list and emits events for new/completed tasks.
  void setTasks(List<LdAgentTask> tasks) {
    if (_disposed) {
      return;
    }
    final next = List<LdAgentTask>.unmodifiable(tasks);
    if (_sameList(_tasks, next)) {
      return;
    }

    final previousById = <String, LdAgentTask>{
      for (final task in _tasks) task.id: task,
    };
    final events = <LdAgentTaskPanelEvent>[];
    for (final task in next) {
      final previous = previousById[task.id];
      if (previous == null) {
        events.add(TaskAdded(task));
      } else if (previous.status != LdAgentTaskStatus.done &&
          task.status == LdAgentTaskStatus.done) {
        events.add(TaskCompleted(task));
      }
    }

    _tasks = next;
    for (final event in events) {
      _events.add(event);
    }
    notifyListeners();
  }

  static bool _sameList(List<LdAgentTask> a, List<LdAgentTask> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) {
        return false;
      }
    }
    return true;
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    unawaited(_events.close());
    super.dispose();
  }
}
