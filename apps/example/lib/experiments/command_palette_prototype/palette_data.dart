// PROTOTYPE — throwaway code. See README.md in this folder.
//
// Sample command data for the command palette prototype. It is intentionally
// app-agnostic so the three variants can be judged on structure instead of on
// the surrounding product.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// A single action in the palette.
class PaletteCommand {
  final String id;
  final String label;
  final String subtitle;
  final String description;
  final IconData icon;

  /// Display-only keycaps, e.g. `["⌘", "⇧", "P"]` or `["G", "D"]`.
  final List<String> shortcut;

  /// When non-empty this command opens a sub-palette (a tier) instead of
  /// running immediately.
  final List<PaletteCommand> children;

  /// Extra search terms that are not shown in the UI.
  final List<String> keywords;

  /// Runs after the palette has closed and the command was activated.
  ///
  /// Static data commands leave this null; a bridge such as the monkey action
  /// mapping uses it to execute the real action.
  final FutureOr<void> Function()? onRun;

  /// Renders the row as destructive.
  final bool danger;

  const PaletteCommand({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.icon,
    this.description = "",
    this.shortcut = const [],
    this.children = const [],
    this.keywords = const [],
    this.onRun,
    this.danger = false,
  });
}

class PaletteGroup {
  final String id;
  final String label;
  final IconData icon;
  final List<PaletteCommand> commands;

  const PaletteGroup({required this.id, required this.label, required this.icon, required this.commands});
}

/// One context layer contributed to the palette by a subtree.
///
/// Layers are ordered by tree depth: the deepest mounted scope opens first and
/// Escape walks outward one layer at a time. [label] is the short name shown in
/// the scope strip; [subtitle] gives the surrounding UI its context.
class PaletteLayer {
  final String id;
  final String label;
  final String subtitle;
  final String searchHint;
  final IconData icon;
  final List<PaletteGroup> groups;

  const PaletteLayer({
    required this.id,
    required this.label,
    required this.icon,
    required this.groups,
    this.subtitle = "",
    this.searchHint = "commands",
  });
}

/// The root level of the palette.
const paletteGroups = <PaletteGroup>[
  PaletteGroup(
    id: "suggested",
    label: "Suggested",
    icon: LucideIcons.sparkles,
    commands: [
      PaletteCommand(
        id: "quick-switcher",
        label: "Quick switcher",
        subtitle: "Jump to a project, file or teammate",
        description: "Opens the universal switcher without leaving the keyboard.",
        icon: LucideIcons.search,
        shortcut: ["⌘", "P"],
        keywords: ["find", "search", "open"],
      ),
      PaletteCommand(
        id: "new-project",
        label: "New project",
        subtitle: "Create from scratch or a template",
        description: "Start a new workspace project. Pick a starting point in the next step.",
        icon: LucideIcons.folderPlus,
        shortcut: ["⌘", "N"],
        keywords: ["create", "add"],
        children: [
          PaletteCommand(
            id: "new-project-blank",
            label: "Blank project",
            subtitle: "Start with an empty workspace",
            description: "Creates an empty project and drops you into the editor.",
            icon: LucideIcons.fileText,
            shortcut: ["↵"],
          ),
          PaletteCommand(
            id: "new-project-template",
            label: "From template",
            subtitle: "Browse 24 starter templates",
            description: "Opens the template gallery: docs, kanban, CRM and more.",
            icon: LucideIcons.layoutGrid,
            keywords: ["starter", "gallery"],
          ),
          PaletteCommand(
            id: "new-project-import",
            label: "Import from GitHub",
            subtitle: "Connect an existing repository",
            description: "Clones a repository and sets up a review workflow.",
            icon: LucideIcons.terminal,
            keywords: ["repo", "git"],
          ),
        ],
      ),
      PaletteCommand(
        id: "invite",
        label: "Invite teammates",
        subtitle: "Share this workspace",
        description: "Give other people access to the current workspace.",
        icon: LucideIcons.users,
        shortcut: ["⌘", "I"],
        keywords: ["share", "people", "member"],
        children: [
          PaletteCommand(
            id: "invite-link",
            label: "Copy invite link",
            subtitle: "Anyone with the link can join",
            description: "Copies a link to the clipboard. Links expire after 7 days.",
            icon: LucideIcons.link,
            shortcut: ["⌘", "C"],
          ),
          PaletteCommand(
            id: "invite-email",
            label: "Send email invite",
            subtitle: "Invite one person at a time",
            description: "Opens a small form with an email field and a role picker.",
            icon: LucideIcons.fileText,
          ),
          PaletteCommand(
            id: "invite-access",
            label: "Manage access",
            subtitle: "Review current members and roles",
            description: "Shows everyone with access and lets you change their role.",
            icon: LucideIcons.shield,
          ),
        ],
      ),
    ],
  ),
  PaletteGroup(
    id: "navigate",
    label: "Navigate",
    icon: LucideIcons.house,
    commands: [
      PaletteCommand(
        id: "go-dashboard",
        label: "Go to Dashboard",
        subtitle: "Overview of your workspace",
        description: "Jumps to the dashboard tab.",
        icon: LucideIcons.house,
        shortcut: ["G", "D"],
      ),
      PaletteCommand(
        id: "go-projects",
        label: "Go to Projects",
        subtitle: "All active projects",
        description: "Jumps to the project overview.",
        icon: LucideIcons.layers,
        shortcut: ["G", "P"],
      ),
      PaletteCommand(
        id: "go-settings",
        label: "Open settings",
        subtitle: "Preferences and integrations",
        description: "Opens workspace settings.",
        icon: LucideIcons.settings,
        shortcut: ["⌘", ","],
        keywords: ["preferences", "config"],
      ),
      PaletteCommand(
        id: "go-docs",
        label: "Open documentation",
        subtitle: "Guides and API reference",
        description: "Opens the documentation in a new window.",
        icon: LucideIcons.fileText,
        shortcut: ["⌘", "/"],
        keywords: ["help", "docs"],
      ),
    ],
  ),
  PaletteGroup(
    id: "create",
    label: "Create",
    icon: LucideIcons.plus,
    commands: [
      PaletteCommand(
        id: "new-doc",
        label: "New document",
        subtitle: "Blank page in the current project",
        description: "Adds a blank document to the project you are viewing.",
        icon: LucideIcons.fileText,
        shortcut: ["⌘", "⇧", "N"],
        keywords: ["note", "page", "write"],
      ),
      PaletteCommand(
        id: "new-automation",
        label: "New automation",
        subtitle: "Schedule a recurring workflow",
        description: "Creates a workflow that runs on a schedule or on an event.",
        icon: LucideIcons.bolt,
        shortcut: ["⌥", "⌘", "A"],
        keywords: ["workflow", "cron", "schedule"],
      ),
      PaletteCommand(
        id: "new-team",
        label: "Create team space",
        subtitle: "For a new group of collaborators",
        description: "Creates a space with its own members and permissions.",
        icon: LucideIcons.users,
        keywords: ["workspace", "group"],
      ),
    ],
  ),
  PaletteGroup(
    id: "workspace",
    label: "Workspace",
    icon: LucideIcons.layers,
    commands: [
      PaletteCommand(
        id: "export",
        label: "Export workspace",
        subtitle: "Download or share everything",
        description: "Exports every project or a single project as a file.",
        icon: LucideIcons.download,
        shortcut: ["⇧", "⌘", "E"],
        keywords: ["backup", "save", "pdf"],
        children: [
          PaletteCommand(
            id: "export-pdf",
            label: "Export as PDF",
            subtitle: "Print-ready document",
            description: "Renders the current project as a PDF.",
            icon: LucideIcons.fileDown,
            shortcut: ["↵"],
          ),
          PaletteCommand(
            id: "export-markdown",
            label: "Export as Markdown",
            subtitle: "Plain text with front matter",
            description: "Bundles the project into a Markdown archive.",
            icon: LucideIcons.fileText,
          ),
          PaletteCommand(
            id: "export-link",
            label: "Copy share link",
            subtitle: "Read-only public link",
            description: "Copies a public read-only link to the clipboard.",
            icon: LucideIcons.link,
            shortcut: ["⌘", "C"],
          ),
        ],
      ),
      PaletteCommand(
        id: "theme",
        label: "Change theme",
        subtitle: "Switch light, dark or system",
        description: "Changes the appearance of the whole app.",
        icon: LucideIcons.palette,
        shortcut: ["⇧", "⌘", "T"],
        keywords: ["appearance", "dark", "light"],
        children: [
          PaletteCommand(
            id: "theme-light",
            label: "Light",
            subtitle: "Always use the light theme",
            description: "Uses the light palette regardless of the system setting.",
            icon: LucideIcons.sun,
          ),
          PaletteCommand(
            id: "theme-dark",
            label: "Dark",
            subtitle: "Always use the dark theme",
            description: "Uses the dark palette regardless of the system setting.",
            icon: LucideIcons.moon,
          ),
          PaletteCommand(
            id: "theme-system",
            label: "System",
            subtitle: "Follow the operating system",
            description: "Switches with the macOS appearance setting.",
            icon: LucideIcons.monitor,
          ),
        ],
      ),
      PaletteCommand(
        id: "archive",
        label: "Archive project",
        subtitle: "Hide without deleting",
        description: "Moves the project out of the active list. You can restore it later.",
        icon: LucideIcons.archive,
        shortcut: ["⌥", "⌘", "⌫"],
        keywords: ["hide", "close"],
      ),
      PaletteCommand(
        id: "delete",
        label: "Delete project",
        subtitle: "Permanently remove this project",
        description: "Deletes the project and all of its documents. This cannot be undone.",
        icon: LucideIcons.trash2,
        shortcut: ["⌘", "⌫"],
        keywords: ["remove", "destroy"],
        danger: true,
      ),
    ],
  ),
  PaletteGroup(
    id: "account",
    label: "Account",
    icon: LucideIcons.users,
    commands: [
      PaletteCommand(
        id: "profile",
        label: "Profile settings",
        subtitle: "Name, avatar and preferences",
        description: "Opens your personal profile settings.",
        icon: LucideIcons.pencil,
        shortcut: ["⇧", "⌘", "P"],
        keywords: ["avatar", "name"],
      ),
      PaletteCommand(
        id: "shortcuts",
        label: "Keyboard shortcuts",
        subtitle: "See every shortcut in the app",
        description: "Opens the keyboard shortcut reference sheet.",
        icon: LucideIcons.keyboard,
        shortcut: ["?"],
        keywords: ["keys", "hotkeys"],
      ),
    ],
  ),
];

/// Context layers used by the scope demo, ordered from broad to specific.
const paletteWorkspaceLayer = PaletteLayer(
  id: "workspace",
  label: "Workspace",
  subtitle: "Everything in Northstar",
  searchHint: "commands",
  icon: LucideIcons.layers,
  groups: paletteGroups,
);

const paletteFilesLayer = PaletteLayer(
  id: "files",
  label: "All files",
  subtitle: "12 documents in Northstar",
  searchHint: "files",
  icon: LucideIcons.files,
  groups: [
    PaletteGroup(
      id: "files-suggested",
      label: "Suggested",
      icon: LucideIcons.sparkles,
      commands: [
        PaletteCommand(
          id: "files-new",
          label: "New document",
          subtitle: "Blank page in Northstar",
          description: "Creates a document in the folder you are browsing.",
          icon: LucideIcons.filePlus2,
          shortcut: ["⌘", "N"],
          keywords: ["create", "page"],
        ),
        PaletteCommand(
          id: "files-search",
          label: "Search inside files",
          subtitle: "Full-text search across 12 documents",
          description: "Looks for the phrase in document bodies, not just titles.",
          icon: LucideIcons.search,
          shortcut: ["⌘", "⇧", "F"],
          keywords: ["grep", "content"],
        ),
      ],
    ),
    PaletteGroup(
      id: "files-list",
      label: "File list",
      icon: LucideIcons.folderOpen,
      commands: [
        PaletteCommand(
          id: "files-sort",
          label: "Sort files",
          subtitle: "Change the order of this list",
          description: "Reorders the file list without changing the files.",
          icon: LucideIcons.listFilter,
          keywords: ["order", "arrange"],
          children: [
            PaletteCommand(
              id: "files-sort-name",
              label: "Name",
              subtitle: "Alphabetical, A to Z",
              description: "Sorts by document title.",
              icon: LucideIcons.arrowDownAZ,
            ),
            PaletteCommand(
              id: "files-sort-updated",
              label: "Last updated",
              subtitle: "Most recent first",
              description: "Sorts by the last edit timestamp.",
              icon: LucideIcons.clock,
            ),
            PaletteCommand(
              id: "files-sort-created",
              label: "Date created",
              subtitle: "Newest first",
              description: "Sorts by the creation timestamp.",
              icon: LucideIcons.calendarPlus,
            ),
          ],
        ),
        PaletteCommand(
          id: "files-filter",
          label: "Filter files",
          subtitle: "By owner, tag or status",
          description: "Narrows the file list to a single facet.",
          icon: LucideIcons.filter,
          keywords: ["facet", "owner", "tag"],
        ),
      ],
    ),
  ],
);

const paletteFileLayer = PaletteLayer(
  id: "file",
  label: "Design system notes",
  subtitle: "File actions",
  searchHint: "this file",
  icon: LucideIcons.fileText,
  groups: [
    PaletteGroup(
      id: "file-suggested",
      label: "Suggested",
      icon: LucideIcons.sparkles,
      commands: [
        PaletteCommand(
          id: "file-comment",
          label: "Add comment",
          subtitle: "Start a thread in this file",
          description: "Places a comment at the current selection.",
          icon: LucideIcons.messageSquare,
          shortcut: ["⌘", "⌥", "M"],
          keywords: ["annotate", "discuss"],
        ),
        PaletteCommand(
          id: "file-share",
          label: "Share file",
          subtitle: "Invite people or copy a link",
          description: "Controls who can open this document.",
          icon: LucideIcons.share2,
          keywords: ["access", "link"],
          children: [
            PaletteCommand(
              id: "file-share-link",
              label: "Copy link",
              subtitle: "Read-only link to this file",
              description: "Copies a link that anyone in the workspace can open.",
              icon: LucideIcons.link2,
              shortcut: ["⌘", "C"],
            ),
            PaletteCommand(
              id: "file-share-invite",
              label: "Invite by email",
              subtitle: "Send access to one person",
              description: "Opens the invite form with this file attached.",
              icon: LucideIcons.send,
            ),
          ],
        ),
      ],
    ),
    PaletteGroup(
      id: "file-organize",
      label: "Organize",
      icon: LucideIcons.folderOpen,
      commands: [
        PaletteCommand(
          id: "file-rename",
          label: "Rename file",
          subtitle: "Change the title and slug",
          description: "Renames the document and updates its URL.",
          icon: LucideIcons.pencilLine,
          shortcut: ["F2"],
        ),
        PaletteCommand(
          id: "file-move",
          label: "Move to project",
          subtitle: "Northstar / Design system",
          description: "Moves the file under a different project.",
          icon: LucideIcons.move,
        ),
        PaletteCommand(
          id: "file-duplicate",
          label: "Duplicate file",
          subtitle: "Copy with its comments",
          description: "Creates an independent copy of this document.",
          icon: LucideIcons.copy,
        ),
      ],
    ),
    PaletteGroup(
      id: "file-danger",
      label: "Danger zone",
      icon: LucideIcons.trash2,
      commands: [
        PaletteCommand(
          id: "file-delete",
          label: "Delete file",
          subtitle: "Permanently remove this document",
          description: "Deletes the file and every comment in it. This cannot be undone.",
          icon: LucideIcons.trash2,
          shortcut: ["⌘", "⌫"],
          keywords: ["remove", "destroy"],
          danger: true,
        ),
      ],
    ),
  ],
);

const paletteCommentLayer = PaletteLayer(
  id: "comment",
  label: "Comment by Ana",
  subtitle: "Thursday, 14:32",
  searchHint: "this comment",
  icon: LucideIcons.messageSquare,
  groups: [
    PaletteGroup(
      id: "comment-suggested",
      label: "Suggested",
      icon: LucideIcons.sparkles,
      commands: [
        PaletteCommand(
          id: "comment-reply",
          label: "Reply to comment",
          subtitle: "Continue this thread",
          description: "Focuses the reply field on the comment.",
          icon: LucideIcons.reply,
          shortcut: ["R"],
          keywords: ["respond", "thread"],
        ),
        PaletteCommand(
          id: "comment-resolve",
          label: "Resolve comment",
          subtitle: "Mark the thread as done",
          description: "Collapses the thread and moves it to resolved comments.",
          icon: LucideIcons.circleCheck,
          shortcut: ["⌘", "⇧", "R"],
          keywords: ["done", "close", "complete"],
        ),
        PaletteCommand(
          id: "comment-link",
          label: "Copy link to comment",
          subtitle: "Deep link to this thread",
          description: "Copies a URL that scrolls straight to the comment.",
          icon: LucideIcons.link2,
          shortcut: ["⌘", "C"],
        ),
      ],
    ),
    PaletteGroup(
      id: "comment-actions",
      label: "This comment",
      icon: LucideIcons.messageSquare,
      commands: [
        PaletteCommand(
          id: "comment-edit",
          label: "Edit comment",
          subtitle: "Change the text",
          description: "Opens the comment in an inline editor.",
          icon: LucideIcons.pencilLine,
          shortcut: ["E"],
        ),
        PaletteCommand(
          id: "comment-delete",
          label: "Delete comment",
          subtitle: "Remove this thread",
          description: "Deletes the comment and its replies. This cannot be undone.",
          icon: LucideIcons.trash2,
          shortcut: ["⌘", "⌫"],
          danger: true,
        ),
      ],
    ),
  ],
);

bool paletteCommandMatches(PaletteCommand command, String query) {
  final haystack = [
    command.label,
    command.subtitle,
    command.description,
    ...command.keywords,
    ...command.children.map((child) => "${child.label} ${child.subtitle}"),
  ].join(" ").toLowerCase();
  return haystack.contains(query);
}

/// Filters commands by a lower-cased query. An empty query keeps everything.
List<PaletteCommand> filterPaletteCommands(List<PaletteCommand> commands, String query) {
  final normalized = query.trim().toLowerCase();
  if (normalized.isEmpty) return commands;
  return commands.where((command) => paletteCommandMatches(command, normalized)).toList();
}

List<PaletteGroup> filterPaletteGroups(List<PaletteGroup> groups, String query) {
  final normalized = query.trim().toLowerCase();
  if (normalized.isEmpty) return groups;
  return [
    for (final group in groups)
      if (filterPaletteCommands(group.commands, normalized).isNotEmpty)
        PaletteGroup(
          id: group.id,
          label: group.label,
          icon: group.icon,
          commands: filterPaletteCommands(group.commands, normalized),
        ),
  ];
}
