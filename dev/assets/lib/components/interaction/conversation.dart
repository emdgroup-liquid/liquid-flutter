import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:liquid_feedback/liquid_feedback.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/liquid_flutter_ai.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

const _compactionSummaryText =
    'Compacted conversation — You asked for the 23.0.0 release notes. '
    'search_docs found 3 matching documents; read_file opened CHANGELOG.md with '
    'conversation UI and send-fly animation; run_subagent is still exploring '
    'CHANGELOG history; a pull request approval is pending.';

const _compactionTokenLabel = '12.4k › 2.1k tokens';

class ConversationDemo extends StatefulWidget {
  /// Optional host-owned feedback controller; when omitted the demo creates
  /// and disposes its own.
  final LdFeedbackController? feedbackController;

  const ConversationDemo({super.key, this.feedbackController});

  @override
  State<ConversationDemo> createState() => _ConversationDemoState();
}

enum _SimStreamKind { reasoning, reply }

class _ConversationDemoState extends State<ConversationDemo> {
  final _controller = LdReferenceEditingController();
  final _focusNode = FocusNode();
  final _random = Random();
  late final LdFeedbackController _feedbackController;
  late final bool _ownsFeedbackController;
  late final LdConversationController _conversationController;
  late final LdAgentTaskPanelController _taskController;
  late final LdComposeBarController _composeController;
  var _runToken = 0;

  var _messageSeq = 0;
  var _persistWhen = LdAttachmentPersistWhen.submit;
  final _replied = <String>{};
  final _pendingFly = <String>{};
  LdOutgoingScopeState? _outgoing;

  LdToolAllowRule? _seedAllowRule;

  var _compactionSeq = 0;
  var _compactionRunning = false;

  var _model = 'smart';
  var _effort = 'high';

  List<LdConversationItem> get _items => _conversationController.items;

  @override
  void initState() {
    super.initState();
    _ownsFeedbackController = widget.feedbackController == null;
    _feedbackController = widget.feedbackController ?? LdFeedbackController();
    _conversationController = LdConversationController(items: _seedItems());
    _taskController = LdAgentTaskPanelController();
    _composeController = LdComposeBarController(
      textController: _controller,
      focusNode: _focusNode,
      onStop: _stopRun,
    );
  }

  @override
  void dispose() {
    _composeController.dispose();
    _taskController.dispose();
    _conversationController.dispose();
    if (_ownsFeedbackController) {
      _feedbackController.dispose();
    }
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  List<LdConversationItem> _seedItems() {
    return [
      const LdSystemPromptItem(
        id: 'sys1',
        content:
            'You are a helpful release-notes assistant for Liquid Flutter. '
            'Prefer concise summaries, cite file paths when you used tools, '
            'and ask before opening pull requests.',
      ),
      const LdUserMessageItem(id: 'u1', text: 'Can you look up the release notes and summarize them?'),
      const LdReasoningItem(
        id: 'r1',
        content: 'I should search docs then open the latest release file.',
        duration: Duration(seconds: 4),
      ),
      const LdToolCallItem(
        id: 't1',
        name: 'search_docs',
        toolCallId: 'tc1',
        status: LdToolCallStatus.done,
        argsPreview: '{"query": "release notes"}',
        resultPreview: 'Found 3 matching documents.',
      ),
      const LdToolCallItem(
        id: 't2',
        name: 'read_file',
        toolCallId: 'tc2',
        status: LdToolCallStatus.done,
        argsPreview: '{"path": "CHANGELOG.md"}',
        resultPreview: '## 23.0.0\n- Conversation UI\n- Send fly animation',
      ),
      const LdToolCallItem(
        id: 't-sub',
        name: 'run_subagent',
        toolCallId: 'tc-sub',
        status: LdToolCallStatus.running,
        argsPreview: '{"title": "Explore CHANGELOG history"}',
      ),
      const LdReasoningItem(
        id: 'r2',
        content: 'Enough context to write a short summary.',
        duration: Duration(seconds: 2),
      ),
      const LdAgentMarkdownItem(
        id: 'a1',
        markdown:
            '### Summary\n\nVersion **23.0.0** adds conversation UI pieces and an opt-in send-fly animation.\n\nWant me to draft a changelog blurb?',
      ),
      const LdApprovalItem(
        id: 'ap1',
        title: 'Create pull request?',
        description: 'Open a PR titled “feat: liquid_flutter_ai conversation widgets”.',
        toolName: 'create_pull_request',
        arguments: '''
{
  "title": "feat: liquid_flutter_ai conversation widgets",
  "draft": true,
  "base": "main",
  "head": "feat/liquid-flutter-ai",
  "labels": ["ui", "ai"],
  "repo": {
    "owner": "mtrust",
    "name": "liquid-flutter",
    "visibility": "private"
  },
  "reviewers": {
    "users": ["alice", "bob"],
    "team": {
      "slug": "design-system",
      "required": true
    }
  },
  "options": {
    "squash": true,
    "delete_branch": false,
    "checks": {
      "ci": "required",
      "lint": "optional"
    }
  }
}
''',
        inputSchema: '''
{
  "type": "object",
  "required": ["title", "base", "head", "repo"],
  "properties": {
    "title": { "type": "string" },
    "body": { "type": "string" },
    "draft": { "type": "boolean" },
    "base": { "type": "string" },
    "head": { "type": "string" },
    "labels": { "type": "array", "items": { "type": "string" } },
    "assignees": { "type": "array", "items": { "type": "string" } },
    "repo": {
      "type": "object",
      "required": ["owner", "name"],
      "properties": {
        "owner": { "type": "string" },
        "name": { "type": "string" },
        "visibility": {
          "type": "string",
          "enum": ["public", "private", "internal"]
        }
      }
    },
    "reviewers": {
      "type": "object",
      "properties": {
        "users": { "type": "array", "items": { "type": "string" } },
        "team": {
          "type": "object",
          "properties": {
            "slug": { "type": "string" },
            "required": { "type": "boolean" }
          }
        }
      }
    },
    "options": {
      "type": "object",
      "properties": {
        "squash": { "type": "boolean" },
        "delete_branch": { "type": "boolean" },
        "checks": {
          "type": "object",
          "properties": {
            "ci": {
              "type": "string",
              "enum": ["required", "optional", "skip"]
            },
            "lint": {
              "type": "string",
              "enum": ["required", "optional", "skip"]
            }
          }
        }
      }
    }
  }
}
''',
        status: LdApprovalStatus.pending,
      ),
    ];
  }

  void _beginTasks(String prompt, {required int seq}) {
    final topic = prompt.trim().isEmpty ? 'your request' : prompt.trim();
    final short = topic.length > 42 ? '${topic.substring(0, 42)}…' : topic;
    _taskController.setTasks([
      LdAgentTask(id: 'task-$seq-understand', label: 'Understand “$short”', status: LdAgentTaskStatus.inProgress),
      LdAgentTask(id: 'task-$seq-draft', label: 'Draft reply', status: LdAgentTaskStatus.pending),
      LdAgentTask(id: 'task-$seq-check', label: 'Check draft', status: LdAgentTaskStatus.pending),
      LdAgentTask(id: 'task-$seq-deliver', label: 'Deliver response', status: LdAgentTaskStatus.pending),
    ]);
  }

  void _advanceTask(String fromId, {String? toId}) {
    if (!mounted) {
      return;
    }
    _taskController.setTasks([
      for (final task in _taskController.tasks)
        if (task.id == fromId)
          LdAgentTask(id: task.id, label: task.label, status: LdAgentTaskStatus.done)
        else if (toId != null && task.id == toId)
          LdAgentTask(id: task.id, label: task.label, status: LdAgentTaskStatus.inProgress)
        else
          task,
    ]);
  }

  void _finishTasks() {
    if (!mounted) {
      return;
    }
    _taskController.setTasks([
      for (final task in _taskController.tasks)
        LdAgentTask(id: task.id, label: task.label, status: LdAgentTaskStatus.done),
    ]);
  }

  void _upsertItem(LdUserMessageItem item) {
    final index = _items.indexWhere((existing) => existing.id == item.id);
    if (index < 0) {
      _conversationController.setItems([..._items, item]);
    } else {
      final next = [..._items];
      next[index] = item;
      _conversationController.setItems(next);
    }
  }

  void _onMessage(LdUserMessageItem item, LdSendFlyScopeState fly) {
    final exists = _items.any((existing) => existing.id == item.id);
    if (!exists && !_pendingFly.contains(item.id)) {
      _pendingFly.add(item.id);
      fly.dispatch(
        item,
        bubble: LdUserBubble(text: item.text, attachments: item.attachments, fill: true),
        onCommitted: () {
          _pendingFly.remove(item.id);
          if (!_items.any((existing) => existing.id == item.id)) {
            _upsertItem(item);
          }
        },
      );
    } else {
      _upsertItem(item);
    }

    if (item.delivery == LdMessageDelivery.sent && _replied.add(item.id)) {
      _composeController.setBusy(true);
      _conversationController.beginTurn();
      _simulateAgentReply(item.id, item.text.trim());
    }
  }

  void _stopRun() {
    _runToken++;
    if (!mounted) {
      return;
    }
    _composeController.setBusy(false);
    _conversationController.finishTurn(cancelled: true);
    _conversationController.setItems([
      for (final item in _items)
        if (item is LdReasoningItem && item.isStreaming)
          LdReasoningItem(id: item.id, content: item.content, duration: item.duration)
        else if (item is LdAgentMarkdownItem && item.isStreaming)
          LdAgentMarkdownItem(id: item.id, markdown: item.markdown)
        else
          item,
    ]);
  }

  void _upsertDraft(LdComposeAttachment attachment) {
    final attachments = _composeController.attachments;
    final index = attachments.indexWhere((existing) => existing.id == attachment.id);
    if (index < 0) {
      _composeController.setAttachments([...attachments, attachment]);
    } else {
      final next = [...attachments];
      next[index] = attachment;
      _composeController.setAttachments(next);
    }
  }

  Stream<LdPersistEvent> _persistAttachment(LdComposeAttachment attachment) async* {
    yield const LdPersistEvent.progress(0.25);
    await Future<void>.delayed(const Duration(milliseconds: 280));
    yield const LdPersistEvent.progress(0.7);
    await Future<void>.delayed(const Duration(milliseconds: 280));
    yield LdPersistEvent.done('remote-${attachment.id}');
  }

  Future<void> _sendMessage(LdOutgoingMessage message) async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
  }

  void _handleVoiceRecorded(LdVoiceRecording recording, LdOutgoingScopeState outgoing) {
    final seconds = (recording.length.inMilliseconds / 1000).toStringAsFixed(1);
    final attachment = LdComposeAttachment(
      id: 'voice-${++_messageSeq}',
      name: recording.file.name,
      mimeType: recording.file.mimeType ?? 'audio/mp4',
      file: recording.file,
      preview: const Icon(LucideIcons.mic),
    );
    unawaited(outgoing.submit(text: 'Voice message (${seconds}s)', attachments: [attachment]));
  }

  Future<void> _simulateAgentReply(String userMessageId, String trimmed) async {
    final runToken = ++_runToken;
    final seq = _messageSeq;
    final understandId = 'task-$seq-understand';
    final draftId = 'task-$seq-draft';
    final checkId = 'task-$seq-check';
    final deliverId = 'task-$seq-deliver';

    final fullReasoning =
        '''
Considering how to answer “$trimmed”.

First I should restate the ask in plain language so I do not drift.
Then check whether any tool output is required before drafting.
A short outline will keep the reply skimmable in this conversation UI.

I will stream this reasoning past five lines so the ticker can scroll,
keeping only the newest window visible with fades at both edges.

After that I will call draft_reply, wait for completion, collapse this
activity group into a summary header, and finally stream the markdown reply.
''';
    final fullMarkdown =
        '''
### Got it — working on “$trimmed”

Here is a longer draft so you can watch the stream reveal settle across real markdown blocks.

#### Plan
1. Capture the intent behind **“$trimmed”**
2. Pull the smallest useful context
3. Reply in short, skimmable sections

#### Findings
- The ask is clear enough to answer without more clarification.
- A compact outline beats a wall of prose for this UI demo.
- Streaming should keep older lines sharp while the leading edge fades.

#### Suggested reply

> Sure — I can help with **“$trimmed”**. Below is a first pass you can edit.

```dart
void greet(String topic) {
  print('Working on: \$topic');
}
```

| Step | Owner | Status |
| --- | --- | --- |
| Clarify scope | You | Done |
| Draft answer | Agent | In progress |
| Polish copy | You | Todo |

#### Next actions
- [ ] Confirm tone (casual vs formal)
- [ ] Decide whether to include code samples
- [ ] Ship the final blurb

Call out if you want this expanded into a full changelog entry, a PR description, or a customer-facing note.
''';

    await Future<void>.delayed(_jitter(520, 920));
    if (!_isRunActive(runToken)) {
      return;
    }

    _beginTasks(trimmed, seq: seq);

    await _streamText(
      fullReasoning,
      runToken: runToken,
      kind: _SimStreamKind.reasoning,
      initialDelay: _jitter(450, 1100),
      minChunkSize: 8,
      maxChunkSize: 12,
      minDelayMs: 48,
      maxDelayMs: 92,
    );
    if (!_isRunActive(runToken)) {
      return;
    }

    await _streamText(
      "I understand, let me work on it...",
      runToken: runToken,
      kind: _SimStreamKind.reply,
      initialDelay: _jitter(350, 1200),
      minChunkSize: 10,
      maxChunkSize: 28,
      minDelayMs: 24,
      maxDelayMs: 200,
    );
    if (!_isRunActive(runToken)) {
      return;
    }

    _advanceTask(understandId, toId: draftId);

    await Future<void>.delayed(_jitter(950, 1200));
    if (!_isRunActive(runToken)) {
      return;
    }

    await _simulateToolCall(
      runToken: runToken,
      name: 'draft_reply',
      toolCallId: 'tc-$userMessageId-draft',
      argsPreview: '{"prompt": "$trimmed"}',
      resultPreview: 'Draft ready.',
      duration: _jitter(900, 2800),
    );
    if (!_isRunActive(runToken)) {
      return;
    }

    _advanceTask(draftId, toId: checkId);

    await _streamText(
      "Draft succeeded.. let me check it",
      runToken: runToken,
      kind: _SimStreamKind.reasoning,
      initialDelay: _jitter(350, 1200),
      minChunkSize: 10,
      maxChunkSize: 28,
      minDelayMs: 24,
      maxDelayMs: 200,
    );
    if (!_isRunActive(runToken)) {
      return;
    }

    await _simulateToolCall(
      runToken: runToken,
      name: 'draft_check',
      toolCallId: 'tc-$userMessageId-check',
      argsPreview: '{"draft": "Draft ready."}',
      resultPreview: 'Draft checked.',
      duration: _jitter(900, 2800),
    );
    if (!_isRunActive(runToken)) {
      return;
    }

    _advanceTask(checkId, toId: deliverId);

    await Future<void>.delayed(_jitter(950, 1200));
    if (!_isRunActive(runToken)) {
      return;
    }

    await _streamText(
      "Left me present the final result to the user...",
      runToken: runToken,
      kind: _SimStreamKind.reasoning,
      initialDelay: _jitter(350, 1200),
      minChunkSize: 10,
      maxChunkSize: 28,
      minDelayMs: 24,
      maxDelayMs: 200,
    );
    if (!_isRunActive(runToken)) {
      return;
    }

    await Future<void>.delayed(_jitter(950, 1200));
    if (!_isRunActive(runToken)) {
      return;
    }

    await _streamText(
      fullMarkdown,
      runToken: runToken,
      kind: _SimStreamKind.reply,
      initialDelay: _jitter(350, 1200),
      minChunkSize: 10,
      maxChunkSize: 28,
      minDelayMs: 24,
      maxDelayMs: 200,
    );
    if (!_isRunActive(runToken)) {
      return;
    }

    _finishTasks();
    _composeController.setBusy(false);
    _conversationController.finishTurn();
    _releaseNextQueuedMessage();
  }

  /// Demo runtime: when a turn finishes, promote the oldest queued message to
  /// the next turn. The component exposes the same path for the force button.
  void _releaseNextQueuedMessage() {
    final outgoing = _outgoing;
    if (outgoing == null) {
      return;
    }
    for (final item in _items) {
      if (item is LdUserMessageItem &&
          item.delivery == LdMessageDelivery.queued) {
        unawaited(outgoing.sendQueuedNow(item.id));
        return;
      }
    }
  }

  bool _isRunActive(int runToken) => mounted && runToken == _runToken;

  Duration _jitter(int minMs, int maxMs) {
    return Duration(milliseconds: minMs + _random.nextInt(maxMs - minMs + 1));
  }

  String _nextId(String prefix) => '$prefix-${++_messageSeq}';

  /// Inserts a streaming [reasoning] or [reply] item, waits [initialDelay], then streams [full].
  Future<void> _streamText(
    String full, {
    required int runToken,
    required _SimStreamKind kind,
    Duration? initialDelay,
    int minChunkSize = 10,
    int maxChunkSize = 20,
    int minDelayMs = 30,
    int maxDelayMs = 70,
  }) async {
    if (!_isRunActive(runToken)) {
      return;
    }

    final id = _nextId(kind.name);
    _conversationController.setItems([
      ..._items,
      switch (kind) {
        _SimStreamKind.reasoning => LdReasoningItem(id: id, content: '', isStreaming: true),
        _SimStreamKind.reply => LdAgentMarkdownItem(id: id, markdown: '', isStreaming: true),
      },
    ]);

    if (initialDelay != null) {
      await Future<void>.delayed(initialDelay);
      if (!_isRunActive(runToken)) {
        return;
      }
    }

    var offset = 0;
    while (offset < full.length) {
      await Future<void>.delayed(_jitter(minDelayMs, maxDelayMs));
      if (!_isRunActive(runToken)) {
        return;
      }
      final chunkSize = minChunkSize + _random.nextInt(maxChunkSize - minChunkSize + 1);
      offset = (offset + chunkSize).clamp(0, full.length);
      final slice = full.substring(0, offset);
      final done = offset >= full.length;

      _conversationController.setItems([
        for (final item in _items)
          if (kind == _SimStreamKind.reasoning && item is LdReasoningItem && item.id == id)
            LdReasoningItem(
              id: item.id,
              content: slice,
              isStreaming: !done,
              duration: done ? Duration(milliseconds: 4200 + _random.nextInt(3200)) : null,
            )
          else if (kind == _SimStreamKind.reply && item is LdAgentMarkdownItem && item.id == id)
            LdAgentMarkdownItem(id: item.id, markdown: slice, isStreaming: !done)
          else
            item,
      ]);
    }
  }

  /// Inserts a running tool call, waits [duration], then marks it done.
  Future<void> _simulateToolCall({
    required int runToken,
    required String name,
    required String toolCallId,
    String? argsPreview,
    String resultPreview = 'Done.',
    Duration? duration,
  }) async {
    if (!_isRunActive(runToken)) {
      return;
    }

    final id = _nextId('tool');
    _conversationController.setItems([
      ..._items,
      LdToolCallItem(
        id: id,
        name: name,
        toolCallId: toolCallId,
        status: LdToolCallStatus.running,
        argsPreview: argsPreview,
      ),
    ]);

    await Future<void>.delayed(duration ?? _jitter(900, 2800));
    if (!_isRunActive(runToken)) {
      return;
    }

    _conversationController.setItems([
      for (final item in _items)
        if (item is LdToolCallItem && item.id == id)
          LdToolCallItem(
            id: item.id,
            name: item.name,
            toolCallId: item.toolCallId,
            status: LdToolCallStatus.done,
            argsPreview: item.argsPreview,
            resultPreview: resultPreview,
          )
        else
          item,
    ]);
  }

  void _setApproval(String id, LdApprovalStatus status) {
    _conversationController.setItems([
      for (final item in _items)
        if (item is LdApprovalItem && item.id == id)
          LdApprovalItem(
            id: item.id,
            title: item.title,
            description: item.description,
            toolCallId: item.toolCallId,
            toolName: item.toolName,
            arguments: item.arguments,
            inputSchema: item.inputSchema,
            status: status,
          )
        else
          item,
    ]);
  }

  LdConversationApprovalActions get _approvalActions => LdConversationApprovalActions(
    onApprove: (item) => _setApproval(item.id, LdApprovalStatus.approved),
    onDeny: (item) => _setApproval(item.id, LdApprovalStatus.denied),
    seedRuleFor: (item) {
      final seed = _seedAllowRule;
      if (seed == null || seed.toolName != item.toolName) {
        return null;
      }
      return seed;
    },
    onApproveWithRule: (item, result) {
      // Demo: rule would be persisted by the host app.
      debugPrint('Saved allow rule: ${result.savedRule}');
      if (result.savedRule != null) {
        _seedAllowRule = result.savedRule;
      }
      _setApproval(item.id, LdApprovalStatus.approved);
    },
  );

  Widget _buildItem(BuildContext context, LdConversationItem item, bool isSingleton) {
    return switch (item) {
      LdUserMessageItem() => LdSendFlyTarget(
        id: item.id,
        child: LdUserBubble(
          text: item.text,
          attachments: item.attachments,
          delivery: item.delivery,
          deliveryError: item.deliveryError,
          onRetry: () => LdOutgoingScope.maybeOf(context, listen: false)?.retry(item.id),
          onRetryAttachment: (attachmentId) =>
              LdOutgoingScope.maybeOf(context, listen: false)?.retryMessageAttachment(item.id, attachmentId),
          onSendNow: () => LdOutgoingScope.maybeOf(context, listen: false)?.sendQueuedNow(item.id),
        ),
      ),
      _ => LdConversation.defaultItemBuilder(
        context,
        item,
        isSingleton,
        approval: _approvalActions,
        onAddReference: _addTextReference,
      ),
    };
  }

  LdToolCallOverride? _toolCallOverride(LdToolCallItem item) {
    return switch (item.name) {
      'read_file' => LdToolCallOverride(
        builder: (context) => _RichFileResult(item: item),
      ),
      'run_subagent' => LdToolCallOverride(
        pinned: true,
        builder: (context) => _SubAgentRow(
          item: item,
          onTap: () {
            LdModalRoute(
              context: context,
              pageBuilder: (modalContext) => LdScaffold(
                body: LdAppBar.top(
                  title: LdText.h('Subagent'),
                  child: LdScaffoldBody(
                    addContainer: true,
                    children: [
                      LdText.p(
                        item.resultPreview ??
                            'Subagent is still running. This modal stands in for the nested conversation.',
                      ),
                    ],
                  ),
                ),
              ),
            ).show(context, useRootNavigator: true);
          },
        ),
      ),
      _ => null,
    };
  }

  Future<void> _compactHistory() async {
    if (_compactionRunning) return;
    final pieces = _items
        .where((item) => item is! LdCompactionSummaryItem)
        .toList();
    if (pieces.isEmpty) return;
    _compactionRunning = true;
    final seq = ++_compactionSeq;
    final summaryId = 'compaction-summary-$seq';
    final controller = StreamController<List<LdConversationItem>>.broadcast();
    final originalItems = List<LdConversationItem>.of(_items);
    final summary = LdCompactionSummaryItem(
      id: summaryId,
      content: '',
      complete: false,
      pieceCount: pieces.length,
      tokenLabel: _compactionTokenLabel,
    );
    _conversationController.setItems([...originalItems, summary]);
    final drive = _driveCompactionStream(seq, summaryId, controller);
    try {
      final completed = await showLdCompaction(
        context,
        controller.stream,
        items: pieces,
      );
      if (!mounted) return;
      if (!completed) {
        _compactionSeq++;
        _conversationController.setItems(originalItems);
        return;
      }
      await drive;
      if (!mounted || seq != _compactionSeq) return;
      LdCompactionSummaryItem? finalSummary;
      for (final item in _items) {
        if (item is LdCompactionSummaryItem && item.id == summaryId) {
          finalSummary = item;
        }
      }
      if (finalSummary != null) {
        _conversationController.setItems([finalSummary]);
      }
    } catch (error) {
      if (!mounted) return;
      _compactionSeq++;
      _conversationController.setItems(originalItems);
      _showCompactionError(error);
    } finally {
      if (!controller.isClosed) {
        await controller.close();
      }
      _compactionRunning = false;
    }
  }

  Future<void> _driveCompactionStream(
    int seq,
    String summaryId,
    StreamController<List<LdConversationItem>> controller,
  ) async {
    try {
      // Simulate the model streaming the summary in word-sized chunks while
      // the press animation runs (draining starts around 5.2s).
      await Future<void>.delayed(const Duration(milliseconds: 5200));
      final words = _compactionSummaryText.split(' ');
      const streamDurationMs = 4700;
      final step = Duration(milliseconds: (streamDurationMs / words.length).round());
      var text = '';
      for (var i = 0; i < words.length; i++) {
        if (!mounted || seq != _compactionSeq) return;
        text = text.isEmpty ? words[i] : '$text ${words[i]}';
        _updateCompactionSummary(controller, summaryId, content: text);
        if (i < words.length - 1) {
          await Future<void>.delayed(step);
        }
      }
      if (!mounted || seq != _compactionSeq) return;
      _updateCompactionSummary(controller, summaryId, complete: true);
    } finally {
      if (!controller.isClosed) {
        await controller.close();
      }
    }
  }

  void _showCompactionError(Object error) {
    final notifications = LdNotificationsController.maybeOf(context);
    if (notifications != null) {
      notifications.addNotification(
        LdNotification(
          message: 'Compaction failed: $error',
          type: LdNotificationType.error,
        ),
      );
      return;
    }
    debugPrint('Compaction failed: $error');
  }

  void _updateCompactionSummary(
    StreamController<List<LdConversationItem>> controller,
    String id, {
    String? content,
    bool? complete,
  }) {
    if (!mounted) return;
    final updated = [
      for (final item in _items)
        if (item is LdCompactionSummaryItem && item.id == id)
          item.copyWith(content: content, complete: complete)
        else
          item,
    ];
    _conversationController.setItems(updated);
    if (!controller.isClosed) {
      controller.add(List.of(updated));
    }
  }

  void _insertFileReference() {
    _controller.insertFileReference('lib/src/event.tl', line: 19);
    _composeController.requestFocus();
  }

  void _addTextReference(LdTextReference reference) {
    _controller.insertTextReference(reference);
    _composeController.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return LdFeedbackProvider(
      controller: _feedbackController,
      child: LdSendFlyScope(
        child: Builder(
          builder: (context) {
            final fly = LdSendFlyScope.of(context);
            final outgoing = LdOutgoingScope(
              persistWhen: _persistWhen,
              persistAttachment: _persistAttachment,
              send: _sendMessage,
              onMessage: (item) => _onMessage(item, fly),
              onDraftAttachment: _upsertDraft,
              onSubmitted: () {
                _composeController.clearText();
                _composeController.clearAttachments();
              },
              child: Builder(builder: (context) => _buildScaffold(context)),
            );
            return outgoing;
          },
        ),
      ),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    _outgoing = LdOutgoingScope.of(context, listen: false);
    final conversation = LdAgentTaskPanel(
      controller: _taskController,
      child: LdConversation(
        controller: _conversationController,
        approval: _approvalActions,
        itemBuilder: _buildItem,
        toolCallOverride: _toolCallOverride,
        onAddReference: _addTextReference,
      ),
    );
    final composeBar = LdComposeBar(
      controller: _composeController,
      options: [
        LdContextUsageIndicator(
          contextUsage: const LdContextUsage(estimatedTokens: 12400, contextLimit: 128000, lastPromptTokens: 9800),
          onTap: () {
            final pricing = ldModelPricingLookup(const [
              LdModelPricing(
                modelId: 'openai/gpt-4o-mini',
                displayName: 'GPT-4o Mini',
                promptPricePerToken: 0.00000015,
                completionPricePerToken: 0.0000006,
              ),
            ]);
            final totals = ldComputeUsage(
              pricingByModelId: pricing,
              records: const [
                LdTokenUsageRecord(
                  modelId: 'openai/gpt-4o-mini',
                  promptTokens: 2200,
                  totalTokens: 2200,
                  kind: LdUsageKind.user,
                ),
                LdTokenUsageRecord(
                  modelId: 'openai/gpt-4o-mini',
                  promptTokens: 1200,
                  totalTokens: 1200,
                  kind: LdUsageKind.tools,
                  toolName: 'bash',
                ),
                LdTokenUsageRecord(
                  modelId: 'openai/gpt-4o-mini',
                  promptTokens: 450,
                  totalTokens: 450,
                  kind: LdUsageKind.tools,
                  toolName: 'read_file',
                ),
                LdTokenUsageRecord(
                  modelId: 'openai/gpt-4o-mini',
                  promptTokens: 150,
                  totalTokens: 150,
                  kind: LdUsageKind.tools,
                  toolName: 'grep',
                ),
                LdTokenUsageRecord(
                  modelId: 'openai/gpt-4o-mini',
                  promptTokens: 4800,
                  completionTokens: 900,
                  totalTokens: 5700,
                  kind: LdUsageKind.agent,
                ),
                LdTokenUsageRecord(
                  modelId: 'openai/gpt-4o-mini',
                  promptTokens: 1000,
                  completionTokens: 300,
                  totalTokens: 1300,
                  kind: LdUsageKind.reasoning,
                ),
              ],
            );
            LdModalRoute(
              context: context,
              pageBuilder: (modalContext) => LdUsageCostModal(
                totals: totals,
                contextUsage: const LdContextUsage(
                  estimatedTokens: 12400,
                  contextLimit: 128000,
                  lastPromptTokens: 9800,
                ),
              ),
            ).show(context, useRootNavigator: true);
          },
        ),
        LdChoose.fromSelectItems<String>(
          label: 'Model',
          value: {_model},
          items: const [
            LdSelectItem(value: 'smart', child: Text('Model Super Smart plus')),
            LdSelectItem(value: 'fast', child: Text('Model Fast and Furious')),
          ],
          onChanged: (selection) {
            if (selection.isEmpty) return;
            setState(() => _model = selection.first);
          },
          triggerBuilder: (context, config) => LdChooseOptionTrigger<LdSelectItem<String>, String>(
            config: config,
            leading: const Icon(LucideIcons.cpu),
            maxWidth: 180,
          ),
        ),
        LdComposeMenuOption<String>(
          value: _effort,
          leading: const Icon(LucideIcons.brain),
          items: const [
            LdSelectItem(value: 'high', child: Text('Extra high')),
            LdSelectItem(value: 'normal', child: Text('Normal')),
            LdSelectItem(value: 'low', child: Text('Low')),
          ],
          onChanged: (value) => setState(() => _effort = value),
        ),
      ],
      attachmentsExtra: LdAutoSpace(
        children: [
          LdSelect<LdAttachmentPersistWhen>(
            label: 'Persist',
            value: _persistWhen,
            items: const [
              LdSelectItem(value: LdAttachmentPersistWhen.submit, child: Text('On send')),
              LdSelectItem(value: LdAttachmentPersistWhen.pick, child: Text('On pick')),
            ],
            onChanged: (value) => setState(() => _persistWhen = value),
          ),
        ],
      ),
      onAttachmentsPicked: (picked) {
        _composeController.setAttachments([
          ..._composeController.attachments,
          ...picked.map(LdComposeAttachment.fromPicked),
        ]);
      },
      onCustomPaste: () async {
        // Intercept paste to handle image data from clipboard.
        // Use a platform-specific clipboard reader (e.g. super_clipboard)
        // to read image bytes, then create an LdComposeAttachment with
        // a thumbnail preview and return true.
        // Returning false falls back to default text paste.
        return false;
      },
      onVoiceRecorded: (recording) => _handleVoiceRecorded(recording, LdOutgoingScope.of(context)),
      child: conversation,
    );

    return LdScaffold(
      body: LdAppBar.top(
        title: LdText.h('Conversation'),
        actions: [
          LdToggle(
            key: const ValueKey('conversation-sounds-toggle'),
            label: 'Sounds',
            checked: _feedbackController.soundsEnabled,
            size: LdSize.s,
            onChanged: (value) => setState(() => _feedbackController.soundsEnabled = value),
          ),
          LdToggle(
            key: const ValueKey('conversation-haptics-toggle'),
            label: 'Haptics',
            checked: _feedbackController.hapticsEnabled,
            size: LdSize.s,
            onChanged: (value) => setState(() => _feedbackController.hapticsEnabled = value),
          ),
          Tooltip(
            message: 'Reference a file',
            child: LdButton.ghost(
              key: const ValueKey('conversation-reference-file'),
              size: LdSize.s,
              onPressed: _insertFileReference,
              child: const Text('Reference file'),
            ),
          ),
          LdButton.ghost(size: LdSize.s, onPressed: _compactHistory, child: const Text('Compact')),
        ],
        child: composeBar,
      ),
    );
  }
}

class _RichFileResult extends StatelessWidget {
  final LdToolCallItem item;

  const _RichFileResult({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context);
    final preview = item.resultPreview ?? '';

    return LdCard(
      child: LdAutoSpace(
        children: [
          Row(
            children: [
              Icon(LucideIcons.fileText, color: theme.primaryColor),
              ldHSpacerS,
              Expanded(child: LdText.l(item.argsPreview ?? item.name)),
            ],
          ),
          if (preview.isNotEmpty)
            Container(
              width: double.infinity,
              padding: theme.pad(size: LdSize.s),
              decoration: BoxDecoration(color: theme.surface, borderRadius: theme.radius(LdSize.s)),
              child: LdText.p(preview),
            ),
        ],
      ),
    ).insetBottom(size: LdSize.s);
  }
}

class _SubAgentRow extends StatelessWidget {
  final LdToolCallItem item;
  final VoidCallback onTap;

  const _SubAgentRow({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context);
    final title = _titleFromArgs(item) ?? 'Subagent';
    final isRunning = item.status == LdToolCallStatus.pending || item.status == LdToolCallStatus.running;
    final statusLabel = switch (item.status) {
      LdToolCallStatus.pending || LdToolCallStatus.running => 'Running',
      LdToolCallStatus.done => 'Completed',
      LdToolCallStatus.error => 'Failed',
    };

    return LdCard(
      padding: EdgeInsets.zero,
      child: LdListItem.trailingForward(
        onPressed: onTap,
        leading: LdAvatar(child: isRunning ? const LdLoader(size: 16) : const Icon(LucideIcons.bot)),
        title: Text(title),
        subtitle: Text(statusLabel),
        borderRadius: theme.radius(LdSize.s),
      ),
    ).insetBottom(size: LdSize.s);
  }

  String? _titleFromArgs(LdToolCallItem item) {
    final args = item.argsPreview;
    if (args == null) {
      return null;
    }
    final match = RegExp(r'"title"\s*:\s*"([^"]+)"').firstMatch(args);
    return match?.group(1);
  }
}
