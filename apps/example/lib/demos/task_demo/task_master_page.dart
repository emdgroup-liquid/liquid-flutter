import 'package:material_ui/material_ui.dart';
import 'package:jiffy/jiffy.dart';
import 'package:liquid/demos/task_demo/task.dart';
import 'package:liquid/experiments/command_palette_prototype/monkey_palette.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

class TaskMasterPage extends StatelessWidget {
  const TaskMasterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MonkeyActionPaletteScope<Task, int>(
      id: "task-master",
      label: "Tasks",
      searchHint: "task actions",
      icon: LucideIcons.listChecks,
      locations: const [LdMonkeyActionLocation.masterAppBar, LdMonkeyActionLocation.masterSecondary],
      child: LdListConfigProvider<Task, int>(
        // Match the loader to the item shape (leading avatar + subtitle) so the
        // placeholder occupies the same height and the list doesn't jump.
        config: LdListConfig<Task, int>(
          loadingBuilder: (context, position, totalItems) =>
              const LdListItemLoading(hasLeading: true, hasSubtitle: true),
        ),
        child: Provider.value(
          value: LdMonkeyMasterAppbarConfig(
            appbarConfig: LdAppBarConfig(debugName: "Master App Bar Tasks", title: const Text("Tasks")),
            additionalActions: [
              LdAppBarAction(
                tooltip: "Open the action palette (⌘K)",
                leading: const Icon(LucideIcons.command),
                onPressed: () => MonkeyPaletteOpenScope.openPaletteOf(context),
                child: const Text("Actions"),
              ),
            ],
          ),
          child: LdMonkeyMasterPage<Task, int>(
            buildItem: (context, item) => LdListItem(
              title: Text(
                item.value!.task,
                style: TextStyle(decoration: item.value!.done ? TextDecoration.lineThrough : TextDecoration.none),
              ),
              subtitle: Text(
                "Due ${Jiffy.parseFromDateTime(item.value!.due).fromNow()}",
                style: TextStyle(
                  color: switch (item.value!.due.isBefore(DateTime.now())) {
                    true => LdTheme.of(context).errorColor,
                    _ => null,
                  },
                ),
              ),
              leading: LdAvatar(child: LdEmoji(item.value!.emoji)),
            ),
          ),
        ),
      ),
    );
  }
}
