## 0.0.1-13
Released on: 12/30/2026, changelog automatically generated.


### Bug Fixes

- **liquid_flutter_ai:** let tool-call overrides declare activity grouping ([fe12026](commit/fe12026))

### API Changes

#### 💣 Breaking changes

**`class` LdConversation** ([lib/src/conversation/conversation.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-12..liquid_flutter_ai/v0.0.1-13#diff-e5a35ca4d3d4595a399c2a4d1b948c8533ba246752c3f50870a39ebc58a19ed6))
- 🔄 Param type changed in default constructor: `grouper` (`List<LdConversationVisualGroup> Function(List<LdConversationItem>)?` → `List<LdConversationVisualGroup> Function(List<LdConversationItem>, bool Function(LdToolCallItem))?`), `toolCallOverride` (`Widget Function(BuildContext)? Function(LdToolCallItem)?` → `LdToolCallOverride? Function(LdToolCallItem)?`)
- 🔄 Properties type changed: `grouper`, `toolCallOverride`
- 🔄 Param type changed in method `defaultItemBuilder`: `toolCallOverride` (`Widget Function(BuildContext)? Function(LdToolCallItem)?` → `LdToolCallOverride? Function(LdToolCallItem)?`)

**`typedef` LdToolCallOverride** ([lib/src/conversation/conversation.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-12..liquid_flutter_ai/v0.0.1-13#diff-e5a35ca4d3d4595a399c2a4d1b948c8533ba246752c3f50870a39ebc58a19ed6))
- 🔄 Typedef type changed: LdToolCallOverride

**`typedef` LdToolCallOverrideResolver** ([lib/src/conversation/conversation.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-12..liquid_flutter_ai/v0.0.1-13#diff-e5a35ca4d3d4595a399c2a4d1b948c8533ba246752c3f50870a39ebc58a19ed6))
- 🔄 Typedef type changed: LdToolCallOverrideResolver

#### ✨ Minor changes

**`typedef` LdConversationGrouper** ([lib/src/conversation/conversation.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-12..liquid_flutter_ai/v0.0.1-13#diff-e5a35ca4d3d4595a399c2a4d1b948c8533ba246752c3f50870a39ebc58a19ed6))
- ❇️ Typedef added: `LdConversationGrouper`

**`typedef` LdToolCallOverride** ([lib/src/conversation/conversation.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-12..liquid_flutter_ai/v0.0.1-13#diff-e5a35ca4d3d4595a399c2a4d1b948c8533ba246752c3f50870a39ebc58a19ed6))
- ❇️ Constructor added: `new`
- ❇️ Properties added: `builder`, `pinned`

**`typedef` LdToolCallRowBuilder** ([lib/src/conversation/conversation.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-12..liquid_flutter_ai/v0.0.1-13#diff-e5a35ca4d3d4595a399c2a4d1b948c8533ba246752c3f50870a39ebc58a19ed6))
- ❇️ Typedef added: `LdToolCallRowBuilder`

## 0.0.1-12
Released on: 12/30/2026, changelog automatically generated.

### API Changes

#### 💣 Breaking changes

**`class` LdAgentTaskPanel** ([lib/src/tasks/agent_task_panel.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-d29234af1c10eaeccd4276026f44447b1e7322c3565f0438fe3d77cb20daba0a))
- ❌ Param removed in default constructor: `tasks` (named, required)
- ❇️ Param added in default constructor: `controller` (named, required)
- ❌ Property removed: `tasks`

**`class` LdComposeBar** ([lib/src/compose/compose_bar.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-d04104682d6247ded49e232303bb5e9ed61a8e52d7545c7c140134d40f87781a))
- 🔄 Param type changed in default constructor: `controller` (`TextEditingController?` → `LdComposeBarController`)
- ⚠️ Param became required in default constructor: `controller` (named, optional)
- 🔄 Property type changed: `controller`
- ❌ Properties removed: `focusNode`, `attachments`, `onSend`, `onStop`, `isBusy`

**`class` LdConversation** ([lib/src/conversation/conversation.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-e5a35ca4d3d4595a399c2a4d1b948c8533ba246752c3f50870a39ebc58a19ed6))
- ❌ Param removed in default constructor: `items` (named, required)
- ❇️ Param added in default constructor: `controller` (named, required)
- ❌ Property removed: `items`

**`class` LdSystemPromptCard** ([lib/src/bubbles/system_prompt.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-43035594631b3fb78c305d29d36a5d0f463e79285afd6a82a12b687845cf38c3))
- 🔄 Superclass changed: `StatefulWidget` → `StatelessWidget`
- ❌ Method removed: `createState`

#### ✨ Minor changes

**`class` LdAgentTaskOption** ([lib/src/tasks/agent_task_option.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-0fd626dd1071583a74b2197741ef3c22ac9fda8dd2516742c8855c6848f07dcb))
- ❇️ Class added: `LdAgentTaskOption`

**`class` LdAgentTaskPanel** ([lib/src/tasks/agent_task_panel.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-d29234af1c10eaeccd4276026f44447b1e7322c3565f0438fe3d77cb20daba0a))
- ❇️ Property added: `controller`

**`class` LdAgentTaskPanelController** ([lib/src/tasks/agent_task_panel_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-a574ef6bf9f7015ce4730eb9da4d66dab3192312fb01b55e7bf59c62493544c9))
- ❇️ Class added: `LdAgentTaskPanelController`

**`class` LdAgentTaskPanelEvent** ([lib/src/tasks/agent_task_panel_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-a574ef6bf9f7015ce4730eb9da4d66dab3192312fb01b55e7bf59c62493544c9))
- ❇️ Class added: `LdAgentTaskPanelEvent`

**`class` LdChooseOptionTrigger<T extends Identifiable<IdType>, IdType>** ([lib/src/compose/compose_option.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-6118562e9ae54632ef364bfb207d630283afbb4c9db5911df5bea06632f4794a))
- ❇️ Class added: `LdChooseOptionTrigger`

**`class` LdCollapsibleSection** ([lib/src/bubbles/collapsible_section.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-b347e3739bc7990101726bb908442e10036e4b8cfdb2deb8a2d6e4d292c3397c))
- ❇️ Class added: `LdCollapsibleSection`

**`class` LdCompactionSummaryItem** ([lib/src/models/conversation_item.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-b6311485a1e7737cc9fca3fa6f467f70801e0140ebf9cea2035232ae77afbdfe))
- ❇️ Class added: `LdCompactionSummaryItem`

**`class` LdCompactionSummaryRow** ([lib/src/compaction/compaction_hint.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-c628415ad49b46c9f55fa8cbd55b53e818e75ac32f2d1c1e26f6009d513b7fca))
- ❇️ Class added: `LdCompactionSummaryRow`

**`class` LdCompactionView** ([lib/src/compaction/compaction_view.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-c6d4b56d6c6cbe3657428b39478fc92acb38a73a12876b80d9cb5880a17957b2))
- ❇️ Class added: `LdCompactionView`

**`class` LdComposeBar** ([lib/src/compose/compose_bar.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-d04104682d6247ded49e232303bb5e9ed61a8e52d7545c7c140134d40f87781a))
- ❌ Params removed in default constructor: `focusNode` (named, optional), `attachments` (named, optional, default: const []), `onSend` (named, optional), `onStop` (named, optional), `isBusy` (named, optional, default: false)
- ❇️ Param added in default constructor: `options` (named, optional, default: const [])
- ❇️ Property added: `options`

**`class` LdComposeBarController** ([lib/src/compose/compose_bar_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-d25c74ed319dab44f64b4ff866e54e85f3e502df795740aedc5f0d35ca954323))
- ❇️ Class added: `LdComposeBarController`

**`class` LdComposeBarEvent** ([lib/src/compose/compose_bar_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-d25c74ed319dab44f64b4ff866e54e85f3e502df795740aedc5f0d35ca954323))
- ❇️ Class added: `LdComposeBarEvent`

**`class` LdComposeMenuOption<T>** ([lib/src/compose/compose_option.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-6118562e9ae54632ef364bfb207d630283afbb4c9db5911df5bea06632f4794a))
- ❇️ Class added: `LdComposeMenuOption`

**`class` LdComposeOption** ([lib/src/compose/compose_option.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-6118562e9ae54632ef364bfb207d630283afbb4c9db5911df5bea06632f4794a))
- ❇️ Class added: `LdComposeOption`

**`class` LdConversation** ([lib/src/conversation/conversation.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-e5a35ca4d3d4595a399c2a4d1b948c8533ba246752c3f50870a39ebc58a19ed6))
- ❇️ Property added: `controller`

**`class` LdConversationController** ([lib/src/conversation/conversation_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-5d919feac18c94cd4b2ed904df2feacb48902cf290262292e8d5674c34ec1942))
- ❇️ Class added: `LdConversationController`

**`class` LdConversationEvent** ([lib/src/conversation/conversation_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-5d919feac18c94cd4b2ed904df2feacb48902cf290262292e8d5674c34ec1942))
- ❇️ Class added: `LdConversationEvent`

**`class` LdPieceAppended** ([lib/src/conversation/conversation_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-5d919feac18c94cd4b2ed904df2feacb48902cf290262292e8d5674c34ec1942))
- ❇️ Class added: `LdPieceAppended`

**`class` LdSystemPromptCard** ([lib/src/bubbles/system_prompt.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-43035594631b3fb78c305d29d36a5d0f463e79285afd6a82a12b687845cf38c3))
- ❇️ Method added: `build`

**`class` LdTurnFinished** ([lib/src/conversation/conversation_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-5d919feac18c94cd4b2ed904df2feacb48902cf290262292e8d5674c34ec1942))
- ❇️ Class added: `LdTurnFinished`

**`class` SendRequested** ([lib/src/compose/compose_bar_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-d25c74ed319dab44f64b4ff866e54e85f3e502df795740aedc5f0d35ca954323))
- ❇️ Class added: `SendRequested`

**`class` StopRequested** ([lib/src/compose/compose_bar_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-d25c74ed319dab44f64b4ff866e54e85f3e502df795740aedc5f0d35ca954323))
- ❇️ Class added: `StopRequested`

**`class` TaskAdded** ([lib/src/tasks/agent_task_panel_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-a574ef6bf9f7015ce4730eb9da4d66dab3192312fb01b55e7bf59c62493544c9))
- ❇️ Class added: `TaskAdded`

**`class` TaskCompleted** ([lib/src/tasks/agent_task_panel_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-a574ef6bf9f7015ce4730eb9da4d66dab3192312fb01b55e7bf59c62493544c9))
- ❇️ Class added: `TaskCompleted`

**`function` showLdCompaction** ([lib/src/compaction/compaction_modal.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-3f9aab1d16276807950924a60fd71c2cadd53ec749918deff7c0c9c340cba835))
- ❇️ Function added: `showLdCompaction`

#### 👀 Patch changes

**`class` _LdAgentTaskOptionState** ([lib/src/tasks/agent_task_option.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-0fd626dd1071583a74b2197741ef3c22ac9fda8dd2516742c8855c6848f07dcb))
- ❇️ Class added: `_LdAgentTaskOptionState`

**`class` _LdAgentTaskPanelState** ([lib/src/tasks/agent_task_panel.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-d29234af1c10eaeccd4276026f44447b1e7322c3565f0438fe3d77cb20daba0a))
- ❇️ Properties added: `_controllerEventsSub`, `_lastTaskIds`, `_tasks`
- ❇️ Methods added: `_attachController`, `_detachController`, `_handleControllerEvent`, `_handleControllerChanged`, `_buildPanel`

**`class` _LdCollapsibleSectionState** ([lib/src/bubbles/collapsible_section.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-b347e3739bc7990101726bb908442e10036e4b8cfdb2deb8a2d6e4d292c3397c))
- ❇️ Class added: `_LdCollapsibleSectionState`

**`class` _LdCompactionViewState** ([lib/src/compaction/compaction_view.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-c6d4b56d6c6cbe3657428b39478fc92acb38a73a12876b80d9cb5880a17957b2))
- ❇️ Class added: `_LdCompactionViewState`

**`class` _LdComposeBarState** ([lib/src/compose/compose_bar.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-d04104682d6247ded49e232303bb5e9ed61a8e52d7545c7c140134d40f87781a))
- ❌ Properties removed: `_ownedController`, `_ownedFocusNode`
- 🔄 Property type changed: `_controller`
- ❇️ Properties added: `_controllerEventsSub`, `_textController`
- ❌ Methods removed: `_handleTextChanged`, `_handleSendNow`
- ❇️ Methods added: `_attachController`, `_detachController`, `_handleControllerChanged`, `_handleControllerEvent`, `_buildOptionsRow`

**`class` _LdConversationState** ([lib/src/conversation/conversation.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-e5a35ca4d3d4595a399c2a4d1b948c8533ba246752c3f50870a39ebc58a19ed6))
- ❇️ Properties added: `_trackedItems`, `_controllerEventsSub`, `_items`
- ❌ Param removed in method `_trackNewItems`: `oldWidget` (positional, required)
- ❇️ Params added in method `_trackNewItems`: `oldItems` (positional, required), `newItems` (positional, required)
- ❇️ Methods added: `_attachController`, `_detachController`, `_handleControllerChanged`, `_handleControllerEvent`

**`class` _LdSystemPromptCardState** ([lib/src/bubbles/system_prompt.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-43035594631b3fb78c305d29d36a5d0f463e79285afd6a82a12b687845cf38c3))
- ❌ Class removed: `_LdSystemPromptCardState`

**`class` _TaskMenu** ([lib/src/tasks/agent_task_option.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-0fd626dd1071583a74b2197741ef3c22ac9fda8dd2516742c8855c6848f07dcb))
- ❇️ Class added: `_TaskMenu`

**`class` _TaskMenuState** ([lib/src/tasks/agent_task_option.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-0fd626dd1071583a74b2197741ef3c22ac9fda8dd2516742c8855c6848f07dcb))
- ❇️ Class added: `_TaskMenuState`

**`meta` pubspec.yaml** ([pubspec.yaml](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-8b7e9df87668ffa6a04b32e1769a33434999e54ae081c52e5d943c541d4c0d25))
- 📦 `liquid_flutter` version changed: from `^23.0.0-23` to `^23.0.0-30`

**`function` _focusIndex** ([lib/src/tasks/agent_task_option.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-0fd626dd1071583a74b2197741ef3c22ac9fda8dd2516742c8855c6848f07dcb))
- ❇️ Function added: `_focusIndex`

**`function` _indicatorType** ([lib/src/tasks/agent_task_option.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-0fd626dd1071583a74b2197741ef3c22ac9fda8dd2516742c8855c6848f07dcb))
- ❇️ Function added: `_indicatorType`

**`function` _taskIndicator** ([lib/src/tasks/agent_task_option.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-11..liquid_flutter_ai/v0.0.1-12#diff-0fd626dd1071583a74b2197741ef3c22ac9fda8dd2516742c8855c6848f07dcb))
- ❇️ Function added: `_taskIndicator`

## 0.0.1-11
Released on: 12/26/2026, changelog automatically generated.

### API Changes

#### ✨ Minor changes

**`class` LdAgentMarkdownReply** ([lib/src/bubbles/agent_markdown.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-10..liquid_flutter_ai/v0.0.1-11#diff-ad2929379b12ae71f91e697b38ebf598d159a36b445b8b2b8cf90d9c8c4de552))
- ❇️ Params added in default constructor: `referenceBuilder` (named, optional), `onReferenceTap` (named, optional), `onAddReference` (named, optional), `messageId` (named, optional)
- ❇️ Properties added: `referenceBuilder`, `onReferenceTap`, `onAddReference`, `messageId`

**`class` LdConversation** ([lib/src/conversation/conversation.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-10..liquid_flutter_ai/v0.0.1-11#diff-e5a35ca4d3d4595a399c2a4d1b948c8533ba246752c3f50870a39ebc58a19ed6))
- ❇️ Params added in default constructor: `referenceBuilder` (named, optional), `onReferenceTap` (named, optional), `onAddReference` (named, optional)
- ❇️ Properties added: `referenceBuilder`, `onReferenceTap`, `onAddReference`
- ❇️ Params added in method `defaultItemBuilder`: `referenceBuilder` (named, optional), `onReferenceTap` (named, optional), `onAddReference` (named, optional)

**`class` LdReferenceCapture** ([lib/src/references/ld_reference_capture.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-10..liquid_flutter_ai/v0.0.1-11#diff-8ca7ca7d5553ae0e496ce4109074edf8924941a4dc69acdf0f03fedcfb653291))
- ❇️ Class added: `LdReferenceCapture`

**`class` LdReferenceChip** ([lib/src/references/ld_reference_chip.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-10..liquid_flutter_ai/v0.0.1-11#diff-3fbc29ea117831411b9971aa034fe0a4b26d1c14a211824c9ceea78f45c553e4))
- ❇️ Class added: `LdReferenceChip`

**`class` LdReferenceEditingController** ([lib/src/references/ld_reference_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-10..liquid_flutter_ai/v0.0.1-11#diff-7bf678638fe3028dc067c5b6ec1a2f9f9b5f5f0491b952c7458234af918ab101))
- ❇️ Class added: `LdReferenceEditingController`

**`class` LdUserBubble** ([lib/src/bubbles/user_bubble.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-10..liquid_flutter_ai/v0.0.1-11#diff-71d988565bbff9775ee880b42a6c650f781e298b75c7ced6736b75da406c0c70))
- ❇️ Params added in default constructor: `referenceBuilder` (named, optional), `onReferenceTap` (named, optional)
- ❇️ Properties added: `referenceBuilder`, `onReferenceTap`

#### 👀 Patch changes

**`class` _LdReferenceCaptureState** ([lib/src/references/ld_reference_capture.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-10..liquid_flutter_ai/v0.0.1-11#diff-8ca7ca7d5553ae0e496ce4109074edf8924941a4dc69acdf0f03fedcfb653291))
- ❇️ Class added: `_LdReferenceCaptureState`

**`meta` pubspec.yaml** ([pubspec.yaml](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-10..liquid_flutter_ai/v0.0.1-11#diff-8b7e9df87668ffa6a04b32e1769a33434999e54ae081c52e5d943c541d4c0d25))
- 📦 `liquid_flutter_md` version changed: from `^0.0.1-9` to `^0.0.1-10`

**`function` _fileLabel** ([lib/src/references/ld_reference_chip.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-10..liquid_flutter_ai/v0.0.1-11#diff-3fbc29ea117831411b9971aa034fe0a4b26d1c14a211824c9ceea78f45c553e4))
- ❇️ Function added: `_fileLabel`

## Unreleased

### Features

- Add `LdReferenceCapture` to turn a text selection into a quoted-text
  reference: it owns the `SelectionArea`, snapshots the selected text, appends
  an "Add reference" item to the selection context menu, and binds a
  configurable shortcut (default `Cmd/Ctrl+L`) above the selection region.
  `LdAgentMarkdownReply` gains `onAddReference` and optional `messageId` to use
  it instead of its own `SelectionArea`, and `LdConversation.onAddReference`
  forwards through `defaultItemBuilder` with each agent item's id.
- Render reference chips in the transcript: `LdAgentMarkdownReply` and
  `LdUserBubble` now parse references via `LdMarkdown(parseReferences: true)`,
  default to `LdReferenceChip`, and accept optional `referenceBuilder` and
  `onReferenceTap` hooks. `LdConversation.referenceBuilder` and
  `LdConversation.onReferenceTap` forward both through `defaultItemBuilder`.
  User bubbles now render markdown through `SelectionArea`, while keeping
  their text style, end alignment, attachments, delivery/error chrome and
  `fill` layout.
- Add `LdReferenceEditingController` for composing prompts with inline
  reference chips: renders parsed references as `LdReferenceChip` spans with a
  flat-text invariant, inserts file and quoted-text references with separator
  and parse validation, removes whole tokens atomically on Backspace/Delete and
  overlapping edits, supports chip dismissal, and exposes a cached,
  deduplicated `references` list.
- Add `LdReferenceChip` for rendering parsed prompt references inline: file
  references show the basename with line or line range and keep the full path
  in a tooltip; quoted-text references show a quote icon and excerpt. The chip
  is single-line with ellipsis, constrained to `min(240, availableWidth * 0.7)`,
  keeps file paths LTR in RTL layouts, exposes full-token semantics, and gives
  the dismiss affordance a 32 dp hit target.
- Re-export `LdReference`, `LdFileReference` and `LdTextReference` from
  `liquid_flutter_md` so hosts do not need a direct markdown dependency.

## 0.0.1-10
Released on: 12/26/2026, changelog automatically generated.

### API Changes

#### 👀 Patch changes

**`meta` pubspec.yaml** ([pubspec.yaml](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-9..liquid_flutter_ai/v0.0.1-10#diff-8b7e9df87668ffa6a04b32e1769a33434999e54ae081c52e5d943c541d4c0d25))
- 📦 `liquid_flutter_md` version changed: from `^0.0.1-6` to `^0.0.1-9`

## 0.0.1-9
Released on: 12/18/2026, changelog automatically generated.

### API Changes

#### ✨ Minor changes

**`class` LdConversation** ([lib/src/conversation/conversation.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-8..liquid_flutter_ai/v0.0.1-9#diff-e5a35ca4d3d4595a399c2a4d1b948c8533ba246752c3f50870a39ebc58a19ed6))
- ❇️ Params added in default constructor: `showNewMessagesIndicator` (named, optional, default: true), `newMessagesBuilder` (named, optional)
- ❇️ Properties added: `showNewMessagesIndicator`, `newMessagesBuilder`

**`typedef` LdConversationNewMessagesBuilder** ([lib/src/conversation/new_messages_indicator.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-8..liquid_flutter_ai/v0.0.1-9#diff-6076e5cdc423a9e344385d1c7899af8881239883ddb1e3fccd76263da967833f))
- ❇️ Typedef added: `LdConversationNewMessagesBuilder`

**`class` LdConversationNewMessagesController** ([lib/src/conversation/new_messages_indicator.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-8..liquid_flutter_ai/v0.0.1-9#diff-6076e5cdc423a9e344385d1c7899af8881239883ddb1e3fccd76263da967833f))
- ❇️ Class added: `LdConversationNewMessagesController`

**`class` LdConversationNewMessagesIndicator** ([lib/src/conversation/new_messages_indicator.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-8..liquid_flutter_ai/v0.0.1-9#diff-6076e5cdc423a9e344385d1c7899af8881239883ddb1e3fccd76263da967833f))
- ❇️ Class added: `LdConversationNewMessagesIndicator`

#### 👀 Patch changes

**`class` _LdConversationState** ([lib/src/conversation/conversation.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-8..liquid_flutter_ai/v0.0.1-9#diff-e5a35ca4d3d4595a399c2a4d1b948c8533ba246752c3f50870a39ebc58a19ed6))
- ❇️ Property added: `_newMessages`
- ❇️ Methods added: `_attachedScrollPosition`, `_markAtBottom`

**`meta` pubspec.yaml** ([pubspec.yaml](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-8..liquid_flutter_ai/v0.0.1-9#diff-8b7e9df87668ffa6a04b32e1769a33434999e54ae081c52e5d943c541d4c0d25))
- 📦 `liquid_flutter` version changed: from `^23.0.0-22` to `^23.0.0-23`

## 0.0.1-8
Released on: 12/16/2026, changelog automatically generated.

### API Changes

#### 👀 Patch changes

**`meta` pubspec.yaml** ([pubspec.yaml](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-7..liquid_flutter_ai/v0.0.1-8#diff-8b7e9df87668ffa6a04b32e1769a33434999e54ae081c52e5d943c541d4c0d25))
- 📦 `liquid_flutter` version changed: from `^23.0.0-18` to `^23.0.0-22`

## 0.0.1-7
Released on: 12/9/2026, changelog automatically generated.

### API Changes

#### ✨ Minor changes

**`class` LdAgentMarkdownReply** ([lib/src/bubbles/agent_markdown.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-6..liquid_flutter_ai/v0.0.1-7#diff-ad2929379b12ae71f91e697b38ebf598d159a36b445b8b2b8cf90d9c8c4de552))
- ❇️ Param added in default constructor: `animateAppear` (named, optional, default: true)
- ❇️ Property added: `animateAppear`

**`class` LdApprovalCard** ([lib/src/bubbles/approval.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-6..liquid_flutter_ai/v0.0.1-7#diff-9d4423e73b2197bb06c50b3e0b39cdcc27332d1f6f7f32d5a5afb47cc6a2d449))
- ❇️ Param added in default constructor: `animateAppear` (named, optional, default: true)
- ❇️ Property added: `animateAppear`

**`class` LdConversationEntrance** ([lib/src/conversation/appear.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-6..liquid_flutter_ai/v0.0.1-7#diff-2eb9b52d7434a6aa8b298876a40241946ef003462b7bfe4331b142f439df7f89))
- ❇️ Class added: `LdConversationEntrance`

**`enum` LdMessageDelivery** ([lib/src/models/outgoing.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-6..liquid_flutter_ai/v0.0.1-7#diff-748e619b29a2beaa11ebcabc0c5182a976836a66558dd19ecef2316abbd0cf8f))
- ❇️ Property added: `queued`

**`class` LdOutgoingMessage** ([lib/src/models/outgoing.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-6..liquid_flutter_ai/v0.0.1-7#diff-748e619b29a2beaa11ebcabc0c5182a976836a66558dd19ecef2316abbd0cf8f))
- ❇️ Param added in default constructor: `intent` (named, optional, default: LdSendIntent.steer)
- ❇️ Property added: `intent`

**`class` LdOutgoingScope** ([lib/src/send/outgoing_scope.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-6..liquid_flutter_ai/v0.0.1-7#diff-be161b18dfb059256b1c0c2e92a3e4c9b7dcd9d6fa1e29099a295fc6dd6691cb))
- ❇️ Param added in default constructor: `sendNow` (named, optional)
- ❇️ Property added: `sendNow`

**`class` LdOutgoingScopeState** ([lib/src/send/outgoing_scope.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-6..liquid_flutter_ai/v0.0.1-7#diff-be161b18dfb059256b1c0c2e92a3e4c9b7dcd9d6fa1e29099a295fc6dd6691cb))
- ❇️ Param added in default constructor: `sendNow` (named, optional)
- ❇️ Param added in method `updateHost`: `sendNow` (named, optional)
- ❇️ Params added in method `submit`: `intent` (named, optional, default: LdSendIntent.steer), `queue` (named, optional, default: false)
- ❇️ Method added: `sendQueuedNow`

**`enum` LdSendIntent** ([lib/src/models/outgoing.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-6..liquid_flutter_ai/v0.0.1-7#diff-748e619b29a2beaa11ebcabc0c5182a976836a66558dd19ecef2316abbd0cf8f))
- ❇️ Enum added: `LdSendIntent`

**`class` LdSystemPromptCard** ([lib/src/bubbles/system_prompt.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-6..liquid_flutter_ai/v0.0.1-7#diff-43035594631b3fb78c305d29d36a5d0f463e79285afd6a82a12b687845cf38c3))
- ❇️ Param added in default constructor: `animateAppear` (named, optional, default: true)
- ❇️ Property added: `animateAppear`

**`class` LdUserBubble** ([lib/src/bubbles/user_bubble.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-6..liquid_flutter_ai/v0.0.1-7#diff-71d988565bbff9775ee880b42a6c650f781e298b75c7ced6736b75da406c0c70))
- ❇️ Param added in default constructor: `onSendNow` (named, optional)
- ❇️ Property added: `onSendNow`

#### 👀 Patch changes

**`class` LdOutgoingScopeState** ([lib/src/send/outgoing_scope.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-6..liquid_flutter_ai/v0.0.1-7#diff-be161b18dfb059256b1c0c2e92a3e4c9b7dcd9d6fa1e29099a295fc6dd6691cb))
- ❇️ Properties added: `_sendNow`, `_intents`, `_queued`
- ❇️ Method added: `_outgoingMessage`

**`class` LdUserBubble** ([lib/src/bubbles/user_bubble.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-6..liquid_flutter_ai/v0.0.1-7#diff-71d988565bbff9775ee880b42a6c650f781e298b75c7ced6736b75da406c0c70))
- ❇️ Method added: `_buildQueued`

**`class` _LdComposeBarState** ([lib/src/compose/compose_bar.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-6..liquid_flutter_ai/v0.0.1-7#diff-d04104682d6247ded49e232303bb5e9ed61a8e52d7545c7c140134d40f87781a))
- ❇️ Param added in method `_handleSend`: `intent` (named, optional, default: LdSendIntent.steer)
- ❇️ Methods added: `_handleSendNow`, `_buildSendControl`

**`class` _LdConversationState** ([lib/src/conversation/conversation.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-6..liquid_flutter_ai/v0.0.1-7#diff-e5a35ca4d3d4595a399c2a4d1b948c8533ba246752c3f50870a39ebc58a19ed6))
- ❇️ Properties added: `_newItemIds`, `_itemsSeeded`
- ➖ Methods annotation removed: `initState` (@protected), `initState` (@mustCallSuper)
- ➕ Method annotation added: `initState` (@override)
- ❇️ Method added: `_trackNewItems`

**`meta` pubspec.yaml** ([pubspec.yaml](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-6..liquid_flutter_ai/v0.0.1-7#diff-8b7e9df87668ffa6a04b32e1769a33434999e54ae081c52e5d943c541d4c0d25))
- 📦 `liquid_flutter` version changed: from `^23.0.0-8` to `^23.0.0-18`

## 0.0.1-6
Released on: 11/25/2026, changelog automatically generated.

### API Changes

#### 💣 Breaking changes

**`meta` pubspec.yaml** ([pubspec.yaml](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-5..liquid_flutter_ai/v0.0.1-6#diff-8b7e9df87668ffa6a04b32e1769a33434999e54ae081c52e5d943c541d4c0d25))
- 🎯 Minimum Flutter SDK version increased: from `>=1.17.0` to `>=3.47.0`

#### 👀 Patch changes

**`class` _BottomAnchoredScrollController** ([lib/src/conversation/conversation.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-5..liquid_flutter_ai/v0.0.1-6#diff-e5a35ca4d3d4595a399c2a4d1b948c8533ba246752c3f50870a39ebc58a19ed6))
- ➕ Method annotation added: `animateTo` (@awaitNotRequired)

**`class` _BottomAnchoredScrollPosition** ([lib/src/conversation/conversation.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-5..liquid_flutter_ai/v0.0.1-6#diff-e5a35ca4d3d4595a399c2a4d1b948c8533ba246752c3f50870a39ebc58a19ed6))
- ➕ Methods annotation added: `animateTo` (@awaitNotRequired), `ensureVisible` (@awaitNotRequired), `moveTo` (@awaitNotRequired)

**`meta` pubspec.yaml** ([pubspec.yaml](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-5..liquid_flutter_ai/v0.0.1-6#diff-8b7e9df87668ffa6a04b32e1769a33434999e54ae081c52e5d943c541d4c0d25))
- 📦 `liquid_flutter_md` version changed: from `^0.0.1-5` to `^0.0.1-6`
- 📦 `file_picker` version changed: from `^11.0.3` to `^13.0.0`
- 📦 Added `material_ui`: with version `^1.11.0`

## 0.0.1-5
Released on: 11/12/2026, changelog automatically generated.

### API Changes

#### 👀 Patch changes

**`meta` pubspec.yaml** ([pubspec.yaml](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-4..liquid_flutter_ai/v0.0.1-5#diff-8b7e9df87668ffa6a04b32e1769a33434999e54ae081c52e5d943c541d4c0d25))
- 📦 `liquid_flutter_md` version changed: from `^0.0.1-4` to `^0.0.1-5`

## 0.0.1-4
Released on: 11/12/2026, changelog automatically generated.

### API Changes

#### 👀 Patch changes

**`meta` pubspec.yaml** ([pubspec.yaml](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-3..liquid_flutter_ai/v0.0.1-4#diff-8b7e9df87668ffa6a04b32e1769a33434999e54ae081c52e5d943c541d4c0d25))
- 📦 `liquid_flutter_md` version changed: from `^0.0.1-3` to `^0.0.1-4`

## 0.0.1-3
Released on: 11/12/2026, changelog automatically generated.

### API Changes

#### ✨ Minor changes

**`class` LdAttachmentActionTile** ([lib/src/attachments/widgets/action_tile.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-ab690356e33c1533f9ced022111f0d00aa907ca42f26443e780bb98eb0b0c88e))
- ❇️ Class added: `LdAttachmentActionTile`

**`class` LdAttachmentCustomController** ([lib/src/attachments/attachment_custom.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-d433f72b03082c5d96bf9c911d9fa936d2a369975b3852e92f8a64643455b3a7))
- ❇️ Class added: `LdAttachmentCustomController`

**`typedef` LdAttachmentCustomPageBuilder** ([lib/src/attachments/attachment_custom.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-d433f72b03082c5d96bf9c911d9fa936d2a369975b3852e92f8a64643455b3a7))
- ❇️ Typedef added: `LdAttachmentCustomPageBuilder`

**`class` LdAttachmentCustomTab** ([lib/src/attachments/attachment_custom.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-d433f72b03082c5d96bf9c911d9fa936d2a369975b3852e92f8a64643455b3a7))
- ❇️ Class added: `LdAttachmentCustomTab`

**`class` LdAttachmentEmptyState** ([lib/src/attachments/widgets/empty_state.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-684665d40a2cb584960929f684811c5309b36f5797357e0d7e1b8954b788dc00))
- ❇️ Class added: `LdAttachmentEmptyState`

**`enum` LdAttachmentKind** ([lib/src/attachments/attachment_models.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-4bc5e9a15fa911b85bf1d1dae243711882c2406b16ab22e4eba55b5f3422fc71))
- ❇️ Enum added: `LdAttachmentKind`

**`class` LdAttachmentMediaTile** ([lib/src/attachments/widgets/media_tile.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-3c797fe044bb0e7550b5a391b995bb8962a2f193bf9e3dfb4b40b86e72e268aa))
- ❇️ Class added: `LdAttachmentMediaTile`

**`class` LdAttachmentPermissionPrompt** ([lib/src/attachments/widgets/permission_prompt.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-ba98316b20c533d80a48a45cd3ced72ec863af2f5e56e2d89d3ca029e46a47b5))
- ❇️ Class added: `LdAttachmentPermissionPrompt`

**`enum` LdAttachmentPersistWhen** ([lib/src/models/outgoing.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-748e619b29a2beaa11ebcabc0c5182a976836a66558dd19ecef2316abbd0cf8f))
- ❇️ Enum added: `LdAttachmentPersistWhen`

**`typedef` LdAttachmentPersister** ([lib/src/models/outgoing.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-748e619b29a2beaa11ebcabc0c5182a976836a66558dd19ecef2316abbd0cf8f))
- ❇️ Typedef added: `LdAttachmentPersister`

**`class` LdAttachmentPicker** ([lib/src/attachments/attachment_picker.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-046d43ee5de0e6d3ea94b9e6448eaf52e973014ba0c8ad011622600553ffb2d8))
- ❇️ Class added: `LdAttachmentPicker`

**`class` LdAttachmentPickerConfig** ([lib/src/attachments/attachment_config.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-07992cd5cc09bb547da7637804fc5ce2a287841de181e92333a1b3355cb39cf2))
- ❇️ Class added: `LdAttachmentPickerConfig`

**`class` LdAttachmentPickerController** ([lib/src/attachments/attachment_picker_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-0b8f95dd4c36a34551ab43013cd7fbc076f003032cf2ea87d678e92e4f3d7040))
- ❇️ Class added: `LdAttachmentPickerController`

**`class` LdAttachmentPickerLabels** ([lib/src/attachments/attachment_labels.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-410946486745587141859e9354904b9c45b3b291a0654dab7ffc3009a18d9e2a))
- ❇️ Class added: `LdAttachmentPickerLabels`

**`class` LdAttachmentSectionHeader** ([lib/src/attachments/widgets/section_header.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-b57aef5e3ff8bb99d23ea1014f6dd2e82c7697b144e14d33a8c9befe20fe04cc))
- ❇️ Class added: `LdAttachmentSectionHeader`

**`class` LdAttachmentSelectionBadge** ([lib/src/attachments/widgets/selection_badge.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-c15c4ca88e311dcc0adb535ad2efb1580ef3bf3d60cee53b028e80b9ad194ba0))
- ❇️ Class added: `LdAttachmentSelectionBadge`

**`class` LdAttachmentServices** ([lib/src/attachments/platform/attachment_services.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-05addc20418554cf532330f6b1cb0ecac8ef22e74d42cfe93ba03a5eb441e420))
- ❇️ Class added: `LdAttachmentServices`

**`typedef` LdAttachmentServicesFactory** ([lib/src/attachments/platform/attachment_services.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-05addc20418554cf532330f6b1cb0ecac8ef22e74d42cfe93ba03a5eb441e420))
- ❇️ Typedef added: `LdAttachmentServicesFactory`

**`class` LdAttachmentServicesScope** ([lib/src/attachments/platform/attachment_services_scope.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-52c9698d2e606a09144e1279441168869f26e3993009a429527ef9c6f91ed2a0))
- ❇️ Class added: `LdAttachmentServicesScope`

**`enum` LdAttachmentTab** ([lib/src/attachments/attachment_models.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-4bc5e9a15fa911b85bf1d1dae243711882c2406b16ab22e4eba55b5f3422fc71))
- ❇️ Enum added: `LdAttachmentTab`

**`class` LdAttachmentTabSpec** ([lib/src/attachments/attachment_config.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-07992cd5cc09bb547da7637804fc5ce2a287841de181e92333a1b3355cb39cf2))
- ❇️ Class added: `LdAttachmentTabSpec`

**`typedef` LdBytes** ([lib/src/attachments/attachment_models.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-4bc5e9a15fa911b85bf1d1dae243711882c2406b16ab22e4eba55b5f3422fc71))
- ❇️ Typedef added: `LdBytes`

**`class` LdCalendarEvent** ([lib/src/genui/composites/ld_calendar_event.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-b79b7846106e336250fb9ad1ba684488a13d403dfd5219609b326ed06bc8360f))
- ❇️ Class added: `LdCalendarEvent`

**`class` LdCallout** ([lib/src/genui/composites/ld_callout.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-4794b95191d960a21350c008ee8d898d97918a9e7cb96d0b2ed45170821d3039))
- ❇️ Class added: `LdCallout`

**`class` LdCameraException** ([lib/src/attachments/platform/camera_facade.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-d00bb7e70c56fc6babdfe1f315b462abac9261598e55d028ec39cea3d68910d1))
- ❇️ Class added: `LdCameraException`

**`class` LdCameraFacade** ([lib/src/attachments/platform/camera_facade.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-d00bb7e70c56fc6babdfe1f315b462abac9261598e55d028ec39cea3d68910d1))
- ❇️ Class added: `LdCameraFacade`

**`class` LdCameraSession** ([lib/src/attachments/platform/camera_facade.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-d00bb7e70c56fc6babdfe1f315b462abac9261598e55d028ec39cea3d68910d1))
- ❇️ Class added: `LdCameraSession`

**`class` LdCameraView** ([lib/src/attachments/camera/camera_capture_view.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-1729a60d2bd137d07054cef564d6198c48638a45bbf249992e9b0338fe04d4fc))
- ❇️ Class added: `LdCameraView`

**`class` LdCardGallery** ([lib/src/genui/composites/ld_card_gallery.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-845fcc3010c6a7517b7a48acb10096ee5cc0f255c10d29d4333514ede01131f7))
- ❇️ Class added: `LdCardGallery`

**`class` LdComposeAttachment** ([lib/src/models/compose_attachment.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-700bb9bc814d74a92870cd01178022cf5f1d4779304956ecdf5a69953857625f))
- ❇️ Params added in default constructor: `file` (named, optional), `kind` (named, optional), `size` (named, optional), `persistProgress` (named, optional), `remoteId` (named, optional), `persistError` (named, optional)
- ❇️ Constructor added: `fromPicked`
- ❇️ Properties added: `file`, `kind`, `size`, `persistProgress`, `remoteId`, `persistError`, `needsPersist`, `isPersisting`, `hasPersistError`
- ❇️ Method added: `copyWith`

**`class` LdComposeAttachmentTile** ([lib/src/attachments/widgets/attachment_chip.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-46a25efd48746dfde10457eaff10c5ff7e914bfbee0c203e561d1628f43b5270))
- ❇️ Class added: `LdComposeAttachmentTile`

**`class` LdComposeBar** ([lib/src/compose/compose_bar.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-d04104682d6247ded49e232303bb5e9ed61a8e52d7545c7c140134d40f87781a))
- ❇️ Params added in default constructor: `onAttachmentsPicked` (named, optional), `attachmentPickerConfig` (named, optional), `attachmentServices` (named, optional), `clipboardHasData` (named, optional)
- ❇️ Properties added: `onAttachmentsPicked`, `attachmentPickerConfig`, `attachmentServices`, `clipboardHasData`

**`class` LdConfirm** ([lib/src/genui/composites/ld_confirm.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-ea48f5638ce0b97deca266600e4ff83d5c846cb4d1f15e112e843ad5e8e65534))
- ❇️ Class added: `LdConfirm`

**`class` LdContactEntry** ([lib/src/attachments/attachment_models.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-4bc5e9a15fa911b85bf1d1dae243711882c2406b16ab22e4eba55b5f3422fc71))
- ❇️ Class added: `LdContactEntry`

**`class` LdContactsFacade** ([lib/src/attachments/platform/contacts_facade.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-571a445f750519fc4d16aeef116330fb110474aed4af6a4a41252ff2b5acab26))
- ❇️ Class added: `LdContactsFacade`

**`class` LdConversation** ([lib/src/conversation/conversation.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-e5a35ca4d3d4595a399c2a4d1b948c8533ba246752c3f50870a39ebc58a19ed6))
- ❇️ Param added in default constructor: `onToolCallPressed` (named, optional)
- ❇️ Property added: `onToolCallPressed`
- ❇️ Param added in method `defaultItemBuilder`: `onToolCallPressed` (named, optional)

**`class` LdDetailList** ([lib/src/genui/composites/ld_detail_list.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-d57de17043325dd6a7ad800ceeb835e2c28329aac73540dd54d0682ef3e1ec3a))
- ❇️ Class added: `LdDetailList`

**`class` LdEmptyPlaceSource** ([lib/src/attachments/platform/location_facade.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-27b83238001e9b69f7357b7051f48306300be5b50c45fa89573152568796d55d))
- ❇️ Class added: `LdEmptyPlaceSource`

**`class` LdEmptyRecentFilesSource** ([lib/src/attachments/platform/file_facade.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-7b17abc3f24bb8dfc6a854b9fe96176643cdd8258927ee6f3f1d56832fb2639f))
- ❇️ Class added: `LdEmptyRecentFilesSource`

**`class` LdFileEntry** ([lib/src/attachments/attachment_models.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-4bc5e9a15fa911b85bf1d1dae243711882c2406b16ab22e4eba55b5f3422fc71))
- ❇️ Class added: `LdFileEntry`

**`class` LdFileFacade** ([lib/src/attachments/platform/file_facade.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-7b17abc3f24bb8dfc6a854b9fe96176643cdd8258927ee6f3f1d56832fb2639f))
- ❇️ Class added: `LdFileFacade`

**`enum` LdFlashMode** ([lib/src/attachments/attachment_models.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-4bc5e9a15fa911b85bf1d1dae243711882c2406b16ab22e4eba55b5f3422fc71))
- ❇️ Enum added: `LdFlashMode`

**`class` LdGenuiSurfaceItem** ([lib/src/models/conversation_item.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-b6311485a1e7737cc9fca3fa6f467f70801e0140ebf9cea2035232ae77afbdfe))
- ❇️ Class added: `LdGenuiSurfaceItem`

**`class` LdGenuiSurfaceManager** ([lib/src/genui/genui_surface_manager.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-ef01387f473c2b4b5c9d1dfb4268333f3889d8727ebd77938e64dac92d29bbf7))
- ❇️ Property added: `surfaceAnchors`
- ❇️ Param added in method `processMessageText`: `anchor` (named, optional)
- ❇️ Methods added: `anchorFor`, `deleteSurface`

**`class` LdGenuiTimeline** ([lib/src/genui/composites/ld_timeline.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-c37935ec7f576667655642a33128b42c1e92b9046a9337dbc592d2ca92eefc87))
- ❇️ Class added: `LdGenuiTimeline`

**`class` LdGeoPosition** ([lib/src/attachments/attachment_models.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-4bc5e9a15fa911b85bf1d1dae243711882c2406b16ab22e4eba55b5f3422fc71))
- ❇️ Class added: `LdGeoPosition`

**`enum` LdLensDirection** ([lib/src/attachments/attachment_models.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-4bc5e9a15fa911b85bf1d1dae243711882c2406b16ab22e4eba55b5f3422fc71))
- ❇️ Enum added: `LdLensDirection`

**`class` LdLocationFacade** ([lib/src/attachments/platform/location_facade.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-27b83238001e9b69f7357b7051f48306300be5b50c45fa89573152568796d55d))
- ❇️ Class added: `LdLocationFacade`

**`class` LdMapFacade** ([lib/src/attachments/platform/map_facade.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-7d6f7e511214db34cf2b3940a371c84d5e3565b7c977b411ea2d94aa4dad6b94))
- ❇️ Class added: `LdMapFacade`

**`class` LdMapRequest** ([lib/src/attachments/attachment_models.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-4bc5e9a15fa911b85bf1d1dae243711882c2406b16ab22e4eba55b5f3422fc71))
- ❇️ Class added: `LdMapRequest`

**`class` LdMediaAsset** ([lib/src/attachments/attachment_models.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-4bc5e9a15fa911b85bf1d1dae243711882c2406b16ab22e4eba55b5f3422fc71))
- ❇️ Class added: `LdMediaAsset`

**`class` LdMediaFacade** ([lib/src/attachments/platform/media_facade.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-fe9a7663377f16acae3b0b2751db70990ccdb313be424feb170f0cfb238301fe))
- ❇️ Class added: `LdMediaFacade`

**`enum` LdMediaType** ([lib/src/attachments/attachment_models.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-4bc5e9a15fa911b85bf1d1dae243711882c2406b16ab22e4eba55b5f3422fc71))
- ❇️ Enum added: `LdMediaType`

**`enum` LdMessageDelivery** ([lib/src/models/outgoing.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-748e619b29a2beaa11ebcabc0c5182a976836a66558dd19ecef2316abbd0cf8f))
- ❇️ Enum added: `LdMessageDelivery`

**`class` LdMultipleChoice** ([lib/src/genui/composites/ld_multiple_choice.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-422bd4b42b5552a1e6275f2be9a5e7acf0c2d3561c67c0e10681feb3cb4ec050))
- ❇️ Class added: `LdMultipleChoice`

**`class` LdOutgoingMessage** ([lib/src/models/outgoing.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-748e619b29a2beaa11ebcabc0c5182a976836a66558dd19ecef2316abbd0cf8f))
- ❇️ Class added: `LdOutgoingMessage`

**`class` LdOutgoingScope** ([lib/src/send/outgoing_scope.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-be161b18dfb059256b1c0c2e92a3e4c9b7dcd9d6fa1e29099a295fc6dd6691cb))
- ❇️ Class added: `LdOutgoingScope`

**`class` LdOutgoingScopeState** ([lib/src/send/outgoing_scope.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-be161b18dfb059256b1c0c2e92a3e4c9b7dcd9d6fa1e29099a295fc6dd6691cb))
- ❇️ Class added: `LdOutgoingScopeState`

**`class` LdPermissionFacade** ([lib/src/attachments/platform/permission_facade.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-4012e9d3bddf8be63307f4027351b6b70ef05bd1b9833e7631cf4136c726bf4e))
- ❇️ Class added: `LdPermissionFacade`

**`enum` LdPermissionKind** ([lib/src/attachments/attachment_models.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-4bc5e9a15fa911b85bf1d1dae243711882c2406b16ab22e4eba55b5f3422fc71))
- ❇️ Enum added: `LdPermissionKind`

**`enum` LdPermissionState** ([lib/src/attachments/attachment_models.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-4bc5e9a15fa911b85bf1d1dae243711882c2406b16ab22e4eba55b5f3422fc71))
- ❇️ Enum added: `LdPermissionState`

**`class` LdPersistDone** ([lib/src/models/outgoing.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-748e619b29a2beaa11ebcabc0c5182a976836a66558dd19ecef2316abbd0cf8f))
- ❇️ Class added: `LdPersistDone`

**`class` LdPersistEvent** ([lib/src/models/outgoing.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-748e619b29a2beaa11ebcabc0c5182a976836a66558dd19ecef2316abbd0cf8f))
- ❇️ Class added: `LdPersistEvent`

**`class` LdPersistProgress** ([lib/src/models/outgoing.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-748e619b29a2beaa11ebcabc0c5182a976836a66558dd19ecef2316abbd0cf8f))
- ❇️ Class added: `LdPersistProgress`

**`class` LdPersistedAttachment** ([lib/src/models/outgoing.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-748e619b29a2beaa11ebcabc0c5182a976836a66558dd19ecef2316abbd0cf8f))
- ❇️ Class added: `LdPersistedAttachment`

**`class` LdPickedAttachment** ([lib/src/attachments/attachment_result.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-69a8dbc0622e623c899e3a9af9f87ccabffee07d83d045e3ee139671fc346909))
- ❇️ Class added: `LdPickedAttachment`

**`class` LdPlace** ([lib/src/attachments/attachment_models.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-4bc5e9a15fa911b85bf1d1dae243711882c2406b16ab22e4eba55b5f3422fc71))
- ❇️ Class added: `LdPlace`

**`extension` LdPlaceLabel** ([lib/src/attachments/platform/attachment_services.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-05addc20418554cf532330f6b1cb0ecac8ef22e74d42cfe93ba03a5eb441e420))
- ❇️ Extension added: `LdPlaceLabel`

**`class` LdPlaceSource** ([lib/src/attachments/platform/location_facade.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-27b83238001e9b69f7357b7051f48306300be5b50c45fa89573152568796d55d))
- ❇️ Class added: `LdPlaceSource`

**`class` LdRecentFilesSource** ([lib/src/attachments/platform/file_facade.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-7b17abc3f24bb8dfc6a854b9fe96176643cdd8258927ee6f3f1d56832fb2639f))
- ❇️ Class added: `LdRecentFilesSource`

**`typedef` LdSendMessage** ([lib/src/models/outgoing.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-748e619b29a2beaa11ebcabc0c5182a976836a66558dd19ecef2316abbd0cf8f))
- ❇️ Typedef added: `LdSendMessage`

**`class` LdToolCallCard** ([lib/src/bubbles/tool_call.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-53f37ab1a7f00df97ebff841cc81201fe438cdeafea1b20330ab792195c05682))
- ❇️ Param added in default constructor: `onPressed` (named, optional)
- ❇️ Property added: `onPressed`

**`class` LdToolCallItem** ([lib/src/models/conversation_item.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-b6311485a1e7737cc9fca3fa6f467f70801e0140ebf9cea2035232ae77afbdfe))
- ❇️ Params added in default constructor: `args` (named, optional), `result` (named, optional)
- ❇️ Properties added: `args`, `result`

**`typedef` LdToolCallPressedCallback** ([lib/src/conversation/conversation.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-e5a35ca4d3d4595a399c2a4d1b948c8533ba246752c3f50870a39ebc58a19ed6))
- ❇️ Typedef added: `LdToolCallPressedCallback`

**`class` LdTurnErrorCard** ([lib/src/bubbles/turn_error.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-3797c62db5ab14e1859f71ea7e83262e20670b6b8687910c81a4cd0331009ef3))
- ❇️ Class added: `LdTurnErrorCard`

**`class` LdTurnErrorItem** ([lib/src/models/conversation_item.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-b6311485a1e7737cc9fca3fa6f467f70801e0140ebf9cea2035232ae77afbdfe))
- ❇️ Class added: `LdTurnErrorItem`

**`class` LdUserBubble** ([lib/src/bubbles/user_bubble.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-71d988565bbff9775ee880b42a6c650f781e298b75c7ced6736b75da406c0c70))
- ❇️ Params added in default constructor: `delivery` (named, optional, default: LdMessageDelivery.sent), `deliveryError` (named, optional), `onRetry` (named, optional), `onRetryAttachment` (named, optional)
- ❇️ Properties added: `delivery`, `deliveryError`, `onRetry`, `onRetryAttachment`

**`class` LdUserMessageItem** ([lib/src/models/conversation_item.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-b6311485a1e7737cc9fca3fa6f467f70801e0140ebf9cea2035232ae77afbdfe))
- ❇️ Params added in default constructor: `delivery` (named, optional, default: LdMessageDelivery.sent), `deliveryError` (named, optional)
- ❇️ Properties added: `delivery`, `deliveryError`
- ❇️ Method added: `copyWith`

**`class` LdWeatherCard** ([lib/src/genui/composites/ld_weather_card.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-1d4809158d3442cb9670c53a2fcfb301e65616ecc9b99f75d990c4c18a550480))
- ❇️ Class added: `LdWeatherCard`

**`function` ldCameraFittedPreview** ([lib/src/attachments/camera/camera_capture_view.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-1729a60d2bd137d07054cef564d6198c48638a45bbf249992e9b0338fe04d4fc))
- ❇️ Function added: `ldCameraFittedPreview`

**`function` ldFormatBytes** ([lib/src/attachments/attachment_models.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-4bc5e9a15fa911b85bf1d1dae243711882c2406b16ab22e4eba55b5f3422fc71))
- ❇️ Function added: `ldFormatBytes`

**`function` ldFormatMediaDuration** ([lib/src/attachments/widgets/media_tile.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-3c797fe044bb0e7550b5a391b995bb8962a2f193bf9e3dfb4b40b86e72e268aa))
- ❇️ Function added: `ldFormatMediaDuration`

**`function` ldIconForComposeAttachment** ([lib/src/attachments/widgets/attachment_chip.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-46a25efd48746dfde10457eaff10c5ff7e914bfbee0c203e561d1628f43b5270))
- ❇️ Function added: `ldIconForComposeAttachment`

**`function` ldInitialsFromName** ([lib/src/attachments/attachment_models.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-4bc5e9a15fa911b85bf1d1dae243711882c2406b16ab22e4eba55b5f3422fc71))
- ❇️ Function added: `ldInitialsFromName`

**`function` ldPrettyPrintJsonish** ([lib/src/bubbles/tool_call_detail_modal.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-875a201d2578a76e7a2bfd3328a07fd164e3e115a34ffedd32b478ee1a588235))
- ❇️ Function added: `ldPrettyPrintJsonish`

**`function` showLdAttachmentPicker** ([lib/src/attachments/attachment_picker.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-046d43ee5de0e6d3ea94b9e6448eaf52e973014ba0c8ad011622600553ffb2d8))
- ❇️ Function added: `showLdAttachmentPicker`

**`function` showLdToolCallDetailModal** ([lib/src/bubbles/tool_call_detail_modal.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-875a201d2578a76e7a2bfd3328a07fd164e3e115a34ffedd32b478ee1a588235))
- ❇️ Function added: `showLdToolCallDetailModal`

#### 👀 Patch changes

**`class` LdComposeAttachment** ([lib/src/models/compose_attachment.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-700bb9bc814d74a92870cd01178022cf5f1d4779304956ecdf5a69953857625f))
- ❇️ Property added: `_unset`

**`class` LdGenuiSurfaceManager** ([lib/src/genui/genui_surface_manager.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-ef01387f473c2b4b5c9d1dfb4268333f3889d8727ebd77938e64dac92d29bbf7))
- ❇️ Property added: `_anchorBySurfaceId`
- ❇️ Param added in method `_processGenuiLines`: `anchor` (named, optional)
- ❇️ Method added: `_trackAnchor`

**`class` LdUserBubble** ([lib/src/bubbles/user_bubble.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-71d988565bbff9775ee880b42a6c650f781e298b75c7ced6736b75da406c0c70))
- ❌ Param removed in method `_buildAttachments`: `theme` (positional, required)
- ❌ Method removed: `_buildAttachmentChip`
- ❇️ Methods added: `_buildDelivery`, `_buildSendError`, `_retryFor`

**`class` LdUserMessageItem** ([lib/src/models/conversation_item.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-b6311485a1e7737cc9fca3fa6f467f70801e0140ebf9cea2035232ae77afbdfe))
- ❇️ Property added: `_unset`

**`class` _BottomAnchoredScrollController** ([lib/src/conversation/conversation.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-e5a35ca4d3d4595a399c2a4d1b948c8533ba246752c3f50870a39ebc58a19ed6))
- ❇️ Class added: `_BottomAnchoredScrollController`

**`class` _BottomAnchoredScrollPosition** ([lib/src/conversation/conversation.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-e5a35ca4d3d4595a399c2a4d1b948c8533ba246752c3f50870a39ebc58a19ed6))
- ❇️ Class added: `_BottomAnchoredScrollPosition`

**`class` _DurationPill** ([lib/src/attachments/widgets/media_tile.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-3c797fe044bb0e7550b5a391b995bb8962a2f193bf9e3dfb4b40b86e72e268aa))
- ❇️ Class added: `_DurationPill`

**`class` _GalleryCard** ([lib/src/genui/composites/ld_card_gallery.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-845fcc3010c6a7517b7a48acb10096ee5cc0f255c10d29d4333514ede01131f7))
- ❌ Class removed: `_GalleryCard`

**`class` _LdAttachmentPickerState** ([lib/src/attachments/attachment_picker.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-046d43ee5de0e6d3ea94b9e6448eaf52e973014ba0c8ad011622600553ffb2d8))
- ❇️ Class added: `_LdAttachmentPickerState`

**`class` _LdCardGalleryBody** ([lib/src/genui/composites/ld_card_gallery.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-845fcc3010c6a7517b7a48acb10096ee5cc0f255c10d29d4333514ede01131f7))
- ❇️ Class added: `_LdCardGalleryBody`

**`class` _LdComposeBarState** ([lib/src/compose/compose_bar.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-d04104682d6247ded49e232303bb5e9ed61a8e52d7545c7c140134d40f87781a))
- ❇️ Property added: `_canSend`
- ❌ Method removed: `_buildChrome`
- ❇️ Method added: `_openAttachmentPicker`

**`class` _LdConversationState** ([lib/src/conversation/conversation.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-e5a35ca4d3d4595a399c2a4d1b948c8533ba246752c3f50870a39ebc58a19ed6))
- ❇️ Properties added: `_bottomPinThreshold`, `_ownedController`, `_pinnedToBottom`, `_scrollController`, `_lastMaxScrollExtent`
- ❌ Method removed: `_onScrollNotification`
- ❇️ Methods added: `_pinToBottom`, `_handleScrollNotification`, `_onFlingNotification`, `_handleScrollMetrics`

**`class` _LdDetailPage** ([lib/src/genui/composites/ld_detail_list.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-d57de17043325dd6a7ad800ceeb835e2c28329aac73540dd54d0682ef3e1ec3a))
- ❇️ Class added: `_LdDetailPage`

**`class` _LdGalleryCard** ([lib/src/genui/composites/ld_card_gallery.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-845fcc3010c6a7517b7a48acb10096ee5cc0f255c10d29d4333514ede01131f7))
- ❇️ Class added: `_LdGalleryCard`

**`class` _LdMultipleChoiceForm** ([lib/src/genui/composites/ld_multiple_choice.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-422bd4b42b5552a1e6275f2be9a5e7acf0c2d3561c67c0e10681feb3cb4ec050))
- ❇️ Class added: `_LdMultipleChoiceForm`

**`class` _LdMultipleChoiceFormState** ([lib/src/genui/composites/ld_multiple_choice.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-422bd4b42b5552a1e6275f2be9a5e7acf0c2d3561c67c0e10681feb3cb4ec050))
- ❇️ Class added: `_LdMultipleChoiceFormState`

**`class` _LdOutgoingScopeWidgetState** ([lib/src/send/outgoing_scope.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-be161b18dfb059256b1c0c2e92a3e4c9b7dcd9d6fa1e29099a295fc6dd6691cb))
- ❇️ Class added: `_LdOutgoingScopeWidgetState`

**`class` _LdToolAllowRulePickerSheetState** ([lib/src/approval/tool_allow_rule_picker.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-4bced1e8f2d8600f3a01eea8e775d6b31cb4fa7644c3fbb19cd519e2359415ed))
- ❇️ Properties added: `_usedArgumentsRule`, `_usedWildcardRule`, `_wildcard`, `_usedArgumentsActive`, `_usedWildcardActive`
- ❇️ Methods added: `_buildSession`, `_buildUsedWildcardSession`, `_applyWildcard`, `_applyUsedArguments`, `_applyUsedWildcard`

**`class` _LdToolCallCardState** ([lib/src/bubbles/tool_call.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-53f37ab1a7f00df97ebff841cc81201fe438cdeafea1b20330ab792195c05682))
- ❇️ Method added: `_handlePressed`

**`class` _LdWeatherCardBody** ([lib/src/genui/composites/ld_weather_card.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-1d4809158d3442cb9670c53a2fcfb301e65616ecc9b99f75d990c4c18a550480))
- ❇️ Class added: `_LdWeatherCardBody`

**`class` _MultipleChoice** ([lib/src/genui/composites/ld_multiple_choice.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-422bd4b42b5552a1e6275f2be9a5e7acf0c2d3561c67c0e10681feb3cb4ec050))
- ❌ Class removed: `_MultipleChoice`

**`class` _MultipleChoiceState** ([lib/src/genui/composites/ld_multiple_choice.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-422bd4b42b5552a1e6275f2be9a5e7acf0c2d3561c67c0e10681feb3cb4ec050))
- ❌ Class removed: `_MultipleChoiceState`

**`class` _ShutterButton** ([lib/src/attachments/camera/camera_capture_view.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-1729a60d2bd137d07054cef564d6198c48638a45bbf249992e9b0338fe04d4fc))
- ❇️ Class added: `_ShutterButton`

**`class` _TimelineRow** ([lib/src/genui/composites/ld_timeline.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-c37935ec7f576667655642a33128b42c1e92b9046a9337dbc592d2ca92eefc87))
- ❌ Class removed: `_TimelineRow`

**`meta` pubspec.yaml** ([pubspec.yaml](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-8b7e9df87668ffa6a04b32e1769a33434999e54ae081c52e5d943c541d4c0d25))
- 📦 `liquid_flutter_md` version changed: from `^0.0.1-1` to `^0.0.1-3`
- 📦 Added `camera`: with version `^0.12.1`
- 📦 Added `photo_manager`: with version `^3.12.0`
- 📦 Added `permission_handler`: with version `^13.0.2`
- 📦 Added `file_picker`: with version `^11.0.3`
- 📦 Added `geolocator`: with version `^14.0.2`
- 📦 Added `maplibre`: with version `^0.3.5`
- 📦 Added `flutter_contacts`: with version `^2.5.0`
- 📦 Added `flutter_doc_scanner`: with version `^0.0.21`

**`function` _markLastGroups** ([lib/src/conversation/group_items.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-ed6c35ae34bcb60e8c9431c6c635cd58fc93a9d000742b07feda778a4f6bdd1e))
- ❇️ Function added: `_markLastGroups`

**`function` _openDetail** ([lib/src/genui/composites/ld_detail_list.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-d57de17043325dd6a7ad800ceeb835e2c28329aac73540dd54d0682ef3e1ec3a))
- ❌ Function removed: `_openDetail`

**`function` _timelineTone** ([lib/src/genui/composites/ld_timeline.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-2..liquid_flutter_ai/v0.0.1-3#diff-c37935ec7f576667655642a33128b42c1e92b9046a9337dbc592d2ca92eefc87))
- 🔄 Function type changed: `_timelineTone` (`Color` → `LdColor`)
- 🔄 Param type changed in function `_timelineTone`: `tone` (`String?` → `LdGenuiTone`)

## 0.0.1-2
Released on: 8/22/2026, changelog automatically generated.

### API Changes

#### 👀 Patch changes

**`meta` pubspec.yaml** ([pubspec.yaml](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_ai/v0.0.1-1..liquid_flutter_ai/v0.0.1-2#diff-8b7e9df87668ffa6a04b32e1769a33434999e54ae081c52e5d943c541d4c0d25))
- 📦 `liquid_flutter_md` version changed: from `^0.0.1-1` to `^0.0.1-2`

## 0.0.1-2

* Allow-rule picker: nested Any pins match calls that omit those objects.

## 0.0.1-1

* Initial release: conversation list, compose bar, bubbles (user / agent /
  tool / approval / reasoning), activity grouping, send-fly, tool allow-rule
  UI, GenUI surfaces, and usage/cost helpers.
