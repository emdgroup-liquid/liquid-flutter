import 'package:material_ui/material_ui.dart';
import 'package:liquid/demos/task_demo/task.dart';
import 'package:liquid/demos/task_demo/task_detail.dart';
import 'package:liquid/experiments/command_palette_prototype/monkey_palette.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

class TaskDetailPage extends StatelessWidget {
  const TaskDetailPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MonkeyActionPaletteScope<Task, int>(
      id: "task-detail",
      label: "Task detail",
      searchHint: "task actions",
      icon: LucideIcons.fileText,
      locations: const [LdMonkeyActionLocation.detailAppBar, LdMonkeyActionLocation.detailSecondary],
      child: Provider.value(
        value: LdMonkeyDetailAppbarConfig(
          appbarConfig: LdAppBarConfig(debugName: 'Detail App Bar Task', title: const Text('Task')),
          additionalActions: [
            LdAppBarAction(
              tooltip: "Open the action palette (⌘K)",
              leading: const Icon(LucideIcons.command),
              onPressed: () => MonkeyPaletteOpenScope.openPaletteOf(context),
              child: const Text("Actions"),
            ),
          ],
        ),
        child: LdMonkeyScrollableDetailPage<Task, int>(
          builder: (context, items) => items.map((item) => TaskDetail(task: item)).toList(),
        ),
      ),
    );
  }
}
