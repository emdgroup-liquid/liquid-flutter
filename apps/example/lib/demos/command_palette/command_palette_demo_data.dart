import 'dart:async';

import 'package:flutter/services.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Sample scopes for the command palette demo.
///
/// The data is intentionally app-agnostic so the three presentations can be
/// compared on their own. It also exercises tiers, keywords, shortcuts,
/// destructive colors and both submit dispositions.
List<LdCommandScope> buildCommandPaletteDemoScopes({required LdColor dangerColor}) {
  return [
    LdCommandScope(
      id: 'workspace',
      title: 'Workspace',
      leading: const Icon(LucideIcons.layers),
      searchHint: 'commands',
      groups: [
        _group('suggested', 'Suggested', LucideIcons.sparkles, [
          _command(
            id: 'quick-switcher',
            title: 'Quick switcher',
            subtitle: 'Jump to a project, file or teammate',
            description: 'Opens the universal switcher without leaving the keyboard.',
            icon: LucideIcons.search,
            shortcuts: _shortcut(LogicalKeyboardKey.keyP, meta: true),
            keywords: const ['find', 'search', 'open'],
          ),
          _command(
            id: 'new-project',
            title: 'New project',
            subtitle: 'Create from scratch or a template',
            description: 'Start a new workspace project. Pick a starting point in the next step.',
            icon: LucideIcons.folderPlus,
            shortcuts: _shortcut(LogicalKeyboardKey.keyN, meta: true),
            keywords: const ['create', 'add'],
            children: [
              _command(
                id: 'new-project-blank',
                title: 'Blank project',
                subtitle: 'Start with an empty workspace',
                description: 'Creates an empty project and drops you into the editor.',
                icon: LucideIcons.fileText,
                shortcuts: _shortcut(LogicalKeyboardKey.enter),
              ),
              _command(
                id: 'new-project-template',
                title: 'From template',
                subtitle: 'Browse 24 starter templates',
                description: 'Opens the template gallery: docs, kanban, CRM and more.',
                icon: LucideIcons.layoutGrid,
                keywords: const ['starter', 'gallery'],
              ),
              _command(
                id: 'new-project-import',
                title: 'Import from GitHub',
                subtitle: 'Connect an existing repository',
                description: 'Clones a repository and sets up a review workflow.',
                icon: LucideIcons.terminal,
                keywords: const ['repo', 'git'],
              ),
            ],
          ),
          _command(
            id: 'invite',
            title: 'Invite teammates',
            subtitle: 'Share this workspace',
            description: 'Give other people access to the current workspace.',
            icon: LucideIcons.users,
            shortcuts: _shortcut(LogicalKeyboardKey.keyI, meta: true),
            keywords: const ['share', 'people', 'member'],
            children: [
              _command(
                id: 'invite-link',
                title: 'Copy invite link',
                subtitle: 'Anyone with the link can join',
                description: 'Copies a link to the clipboard. Links expire after 7 days.',
                icon: LucideIcons.link,
                shortcuts: _shortcut(LogicalKeyboardKey.keyC, meta: true),
              ),
              _command(
                id: 'invite-email',
                title: 'Send email invite',
                subtitle: 'Invite one person at a time',
                description: 'Opens a small form with an email field and a role picker.',
                icon: LucideIcons.fileText,
              ),
              _command(
                id: 'invite-access',
                title: 'Manage access',
                subtitle: 'Review current members and roles',
                description: 'Shows everyone with access and lets you change their role.',
                icon: LucideIcons.shield,
              ),
            ],
          ),
          LdSubmitCommand<String>(
            id: 'sync-workspace',
            title: const Text('Sync workspace'),
            subtitle: const Text('Uploads local changes and refreshes the index'),
            leading: const Icon(LucideIcons.refreshCw),
            keywords: const ['sync', 'upload', 'refresh'],
            config: LdSubmitConfig<String, LdCommandInvocation>(
              loadingText: 'Syncing workspace…',
              allowCancel: true,
              action: (_) async {
                await Future<void>.delayed(const Duration(milliseconds: 900));
                return 'Synced 12 documents just now';
              },
            ),
            resultDisposition: LdCommandDisposition.stayOpen,
            resultBuilder: (context, result, controller) => Text(result),
          ),
        ]),
        _group('navigate', 'Navigate', LucideIcons.house, [
          _command(
            id: 'go-dashboard',
            title: 'Go to Dashboard',
            subtitle: 'Overview of your workspace',
            description: 'Jumps to the dashboard tab.',
            icon: LucideIcons.house,
          ),
          _command(
            id: 'go-projects',
            title: 'Go to Projects',
            subtitle: 'All active projects',
            description: 'Jumps to the project overview.',
            icon: LucideIcons.layers,
          ),
          _command(
            id: 'go-settings',
            title: 'Open settings',
            subtitle: 'Preferences and integrations',
            description: 'Opens workspace settings.',
            icon: LucideIcons.settings,
            shortcuts: _shortcut(LogicalKeyboardKey.comma, meta: true),
            keywords: const ['preferences', 'config'],
          ),
          _command(
            id: 'go-docs',
            title: 'Open documentation',
            subtitle: 'Guides and API reference',
            description: 'Opens the documentation in a new window.',
            icon: LucideIcons.fileText,
            shortcuts: _shortcut(LogicalKeyboardKey.slash, meta: true),
            keywords: const ['help', 'docs'],
          ),
        ]),
        _group('create', 'Create', LucideIcons.plus, [
          _command(
            id: 'new-doc',
            title: 'New document',
            subtitle: 'Blank page in the current project',
            description: 'Adds a blank document to the project you are viewing.',
            icon: LucideIcons.fileText,
            shortcuts: _shortcut(LogicalKeyboardKey.keyN, meta: true, shift: true),
            keywords: const ['note', 'page', 'write'],
          ),
          _command(
            id: 'new-automation',
            title: 'New automation',
            subtitle: 'Schedule a recurring workflow',
            description: 'Creates a workflow that runs on a schedule or on an event.',
            icon: LucideIcons.bolt,
            shortcuts: _shortcut(LogicalKeyboardKey.keyA, meta: true, alt: true),
            keywords: const ['workflow', 'cron', 'schedule'],
          ),
          _command(
            id: 'new-team',
            title: 'Create team space',
            subtitle: 'For a new group of collaborators',
            description: 'Creates a space with its own members and permissions.',
            icon: LucideIcons.users,
            keywords: const ['workspace', 'group'],
          ),
        ]),
        _group('workspace', 'Workspace', LucideIcons.layers, [
          _command(
            id: 'export',
            title: 'Export workspace',
            subtitle: 'Download or share everything',
            description: 'Exports every project or a single project as a file.',
            icon: LucideIcons.download,
            shortcuts: _shortcut(LogicalKeyboardKey.keyE, meta: true, shift: true),
            keywords: const ['backup', 'save', 'pdf'],
            children: [
              LdSubmitCommand<void>(
                id: 'export-pdf',
                title: const Text('Export as PDF'),
                subtitle: const Text('Print-ready document'),
                leading: const Icon(LucideIcons.fileDown),
                shortcuts: _shortcut(LogicalKeyboardKey.enter),
                config: LdSubmitConfig<void, LdCommandInvocation>(
                  loadingText: 'Rendering PDF…',
                  action: (_) async {
                    await Future<void>.delayed(const Duration(milliseconds: 700));
                  },
                ),
              ),
              _command(
                id: 'export-markdown',
                title: 'Export as Markdown',
                subtitle: 'Plain text with front matter',
                description: 'Bundles the project into a Markdown archive.',
                icon: LucideIcons.fileText,
              ),
              _command(
                id: 'export-link',
                title: 'Copy share link',
                subtitle: 'Read-only public link',
                description: 'Copies a public read-only link to the clipboard.',
                icon: LucideIcons.link,
                shortcuts: _shortcut(LogicalKeyboardKey.keyC, meta: true),
              ),
            ],
          ),
          _command(
            id: 'theme',
            title: 'Change theme',
            subtitle: 'Switch light, dark or system',
            description: 'Changes the appearance of the whole app.',
            icon: LucideIcons.palette,
            shortcuts: _shortcut(LogicalKeyboardKey.keyT, meta: true, shift: true),
            keywords: const ['appearance', 'dark', 'light'],
            children: [
              _command(
                id: 'theme-light',
                title: 'Light',
                subtitle: 'Always use the light theme',
                description: 'Uses the light palette regardless of the system setting.',
                icon: LucideIcons.sun,
              ),
              _command(
                id: 'theme-dark',
                title: 'Dark',
                subtitle: 'Always use the dark theme',
                description: 'Uses the dark palette regardless of the system setting.',
                icon: LucideIcons.moon,
              ),
              _command(
                id: 'theme-system',
                title: 'System',
                subtitle: 'Follow the operating system',
                description: 'Switches with the macOS appearance setting.',
                icon: LucideIcons.monitor,
              ),
            ],
          ),
          _command(
            id: 'archive',
            title: 'Archive project',
            subtitle: 'Hide without deleting',
            description: 'Moves the project out of the active list. You can restore it later.',
            icon: LucideIcons.archive,
            shortcuts: _shortcut(LogicalKeyboardKey.backspace, meta: true, alt: true),
            keywords: const ['hide', 'close'],
          ),
          _command(
            id: 'delete',
            title: 'Delete project',
            subtitle: 'Permanently remove this project',
            description: 'Deletes the project and all of its documents. This cannot be undone.',
            icon: LucideIcons.trash2,
            shortcuts: _shortcut(LogicalKeyboardKey.backspace, meta: true),
            keywords: const ['remove', 'destroy'],
            danger: true,
            dangerColor: dangerColor,
          ),
        ]),
        _group('account', 'Account', LucideIcons.users, [
          _command(
            id: 'profile',
            title: 'Profile settings',
            subtitle: 'Name, avatar and preferences',
            description: 'Opens your personal profile settings.',
            icon: LucideIcons.pencil,
            shortcuts: _shortcut(LogicalKeyboardKey.keyP, meta: true, shift: true),
            keywords: const ['avatar', 'name'],
          ),
          _command(
            id: 'shortcuts',
            title: 'Keyboard shortcuts',
            subtitle: 'See every shortcut in the app',
            description: 'Opens the keyboard shortcut reference sheet.',
            icon: LucideIcons.keyboard,
            keywords: const ['keys', 'hotkeys'],
          ),
        ]),
      ],
    ),
    LdCommandScope(
      id: 'files',
      title: 'All files',
      leading: const Icon(LucideIcons.files),
      searchHint: 'files',
      groups: [
        _group('files-suggested', 'Suggested', LucideIcons.sparkles, [
          _command(
            id: 'files-new',
            title: 'New document',
            subtitle: 'Blank page in Northstar',
            description: 'Creates a document in the folder you are browsing.',
            icon: LucideIcons.filePlus2,
            shortcuts: _shortcut(LogicalKeyboardKey.keyN, meta: true),
            keywords: const ['create', 'page'],
          ),
          _command(
            id: 'files-search',
            title: 'Search inside files',
            subtitle: 'Full-text search across 12 documents',
            description: 'Looks for the phrase in document bodies, not just titles.',
            icon: LucideIcons.search,
            shortcuts: _shortcut(LogicalKeyboardKey.keyF, meta: true, shift: true),
            keywords: const ['grep', 'content'],
          ),
        ]),
        _group('files-list', 'File list', LucideIcons.folderOpen, [
          _command(
            id: 'files-sort',
            title: 'Sort files',
            subtitle: 'Change the order of this list',
            description: 'Reorders the file list without changing the files.',
            icon: LucideIcons.listFilter,
            keywords: const ['order', 'arrange'],
            children: [
              _command(
                id: 'files-sort-name',
                title: 'Name',
                subtitle: 'Alphabetical, A to Z',
                description: 'Sorts by document title.',
                icon: LucideIcons.arrowDownAZ,
              ),
              _command(
                id: 'files-sort-updated',
                title: 'Last updated',
                subtitle: 'Most recent first',
                description: 'Sorts by the last edit timestamp.',
                icon: LucideIcons.clock,
              ),
              _command(
                id: 'files-sort-created',
                title: 'Date created',
                subtitle: 'Newest first',
                description: 'Sorts by the creation timestamp.',
                icon: LucideIcons.calendarPlus,
              ),
            ],
          ),
          _command(
            id: 'files-filter',
            title: 'Filter files',
            subtitle: 'By owner, tag or status',
            description: 'Narrows the file list to a single facet.',
            icon: LucideIcons.filter,
            keywords: const ['facet', 'owner', 'tag'],
          ),
        ]),
      ],
    ),
    LdCommandScope(
      id: 'file',
      title: 'Design system notes',
      leading: const Icon(LucideIcons.fileText),
      searchHint: 'this file',
      groups: [
        _group('file-suggested', 'Suggested', LucideIcons.sparkles, [
          _command(
            id: 'file-comment',
            title: 'Add comment',
            subtitle: 'Start a thread in this file',
            description: 'Places a comment at the current selection.',
            icon: LucideIcons.messageSquare,
            shortcuts: _shortcut(LogicalKeyboardKey.keyM, meta: true, alt: true),
            keywords: const ['annotate', 'discuss'],
          ),
          _command(
            id: 'file-share',
            title: 'Share file',
            subtitle: 'Invite people or copy a link',
            description: 'Controls who can open this document.',
            icon: LucideIcons.share2,
            keywords: const ['access', 'link'],
            children: [
              _command(
                id: 'file-share-link',
                title: 'Copy link',
                subtitle: 'Read-only link to this file',
                description: 'Copies a link that anyone in the workspace can open.',
                icon: LucideIcons.link2,
                shortcuts: _shortcut(LogicalKeyboardKey.keyC, meta: true),
              ),
              _command(
                id: 'file-share-invite',
                title: 'Invite by email',
                subtitle: 'Send access to one person',
                description: 'Opens the invite form with this file attached.',
                icon: LucideIcons.send,
              ),
            ],
          ),
        ]),
        _group('file-organize', 'Organize', LucideIcons.folderOpen, [
          _command(
            id: 'file-rename',
            title: 'Rename file',
            subtitle: 'Change the title and slug',
            description: 'Renames the document and updates its URL.',
            icon: LucideIcons.pencilLine,
            shortcuts: _shortcut(LogicalKeyboardKey.f2),
          ),
          _command(
            id: 'file-move',
            title: 'Move to project',
            subtitle: 'Northstar / Design system',
            description: 'Moves the file under a different project.',
            icon: LucideIcons.move,
          ),
          _command(
            id: 'file-duplicate',
            title: 'Duplicate file',
            subtitle: 'Copy with its comments',
            description: 'Creates an independent copy of this document.',
            icon: LucideIcons.copy,
          ),
        ]),
        _group('file-danger', 'Danger zone', LucideIcons.trash2, [
          _command(
            id: 'file-delete',
            title: 'Delete file',
            subtitle: 'Permanently remove this document',
            description: 'Deletes the file and every comment in it. This cannot be undone.',
            icon: LucideIcons.trash2,
            shortcuts: _shortcut(LogicalKeyboardKey.backspace, meta: true),
            keywords: const ['remove', 'destroy'],
            danger: true,
            dangerColor: dangerColor,
          ),
        ]),
      ],
    ),
    LdCommandScope(
      id: 'comment',
      title: 'Comment by Ana',
      leading: const Icon(LucideIcons.messageSquare),
      searchHint: 'this comment',
      groups: [
        _group('comment-suggested', 'Suggested', LucideIcons.sparkles, [
          _command(
            id: 'comment-reply',
            title: 'Reply to comment',
            subtitle: 'Continue this thread',
            description: 'Focuses the reply field on the comment.',
            icon: LucideIcons.reply,
            shortcuts: _shortcut(LogicalKeyboardKey.keyR),
            keywords: const ['respond', 'thread'],
          ),
          _command(
            id: 'comment-resolve',
            title: 'Resolve comment',
            subtitle: 'Mark the thread as done',
            description: 'Collapses the thread and moves it to resolved comments.',
            icon: LucideIcons.circleCheck,
            shortcuts: _shortcut(LogicalKeyboardKey.keyR, meta: true, shift: true),
            keywords: const ['done', 'close', 'complete'],
          ),
          _command(
            id: 'comment-link',
            title: 'Copy link to comment',
            subtitle: 'Deep link to this thread',
            description: 'Copies a URL that scrolls straight to the comment.',
            icon: LucideIcons.link2,
            shortcuts: _shortcut(LogicalKeyboardKey.keyC, meta: true),
          ),
        ]),
        _group('comment-actions', 'This comment', LucideIcons.messageSquare, [
          _command(
            id: 'comment-edit',
            title: 'Edit comment',
            subtitle: 'Change the text',
            description: 'Opens the comment in an inline editor.',
            icon: LucideIcons.pencilLine,
            shortcuts: _shortcut(LogicalKeyboardKey.keyE),
          ),
          _command(
            id: 'comment-delete',
            title: 'Delete comment',
            subtitle: 'Remove this thread',
            description: 'Deletes the comment and its replies. This cannot be undone.',
            icon: LucideIcons.trash2,
            shortcuts: _shortcut(LogicalKeyboardKey.backspace, meta: true),
            danger: true,
            dangerColor: dangerColor,
          ),
        ]),
      ],
    ),
  ];
}

Set<ShortcutActivator> _shortcut(
  LogicalKeyboardKey key, {
  bool meta = false,
  bool control = false,
  bool shift = false,
  bool alt = false,
}) {
  return {SingleActivator(key, meta: meta, control: control, shift: shift, alt: alt)};
}

LdCommandGroup _group(String id, String title, IconData icon, List<LdCommandItem> items) {
  return LdCommandGroup(id: id, title: title, icon: icon, items: items);
}

LdCommand _command({
  required String id,
  required String title,
  String? subtitle,
  String? description,
  IconData? icon,
  Set<ShortcutActivator> shortcuts = const {},
  List<String> keywords = const [],
  List<LdCommandItem> children = const [],
  bool disabled = false,
  bool danger = false,
  LdColor? dangerColor,
}) {
  assert(!danger || dangerColor != null, 'Danger commands need a color.');
  return LdCommand(
    id: id,
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle),
    leading: icon == null ? null : Icon(icon),
    color: danger ? dangerColor : null,
    keywords: [?description, ...keywords],
    shortcuts: shortcuts,
    disabled: disabled,
    children: children,
  );
}
