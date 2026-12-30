## 0.0.1-11
Released on: 12/28/2026, changelog automatically generated.

### API Changes

#### ✨ Minor changes

**`enum` LdMarkdownBlockFormat** ([lib/src/markdown_format_state.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-1144648b323068691d0e1ced45415e0adf20c2824294db50bf510cdfac9a6eb8))
- ❇️ Enum added: `LdMarkdownBlockFormat`

**`class` LdMarkdownEditingController** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Properties added: `onChanged`, `programmaticMutationRevision`, `formatState`
- ❇️ Methods added: `toggleBold`, `toggleItalic`, `toggleStrikethrough`, `toggleInlineCode`, `setHeading`, `toggleBulletList`, `toggleOrderedList`, `toggleTaskList`, `toggleBlockquote`, `toggleCodeBlock`, `insertLink`, `insertImage`, `insertTable`, `insertHorizontalRule`, `insertFootnote`, `indent`, `unindent`, `applyHistoryValue`

**`class` LdMarkdownEditor** ([lib/src/markdown_editor.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-f40a3d83a11f7f30653e1411eae72ae861ffa8128119dfe76c79f249bb2ba7f1))
- ❇️ Params added in default constructor: `undoController` (named, optional), `toolbar` (named, optional, default: false), `toolbarLeading` (named, optional, default: const <Widget>[]), `toolbarTrailing` (named, optional, default: const <Widget>[]), `toolbarBuilder` (named, optional)
- ❇️ Properties added: `undoController`, `toolbar`, `toolbarLeading`, `toolbarTrailing`, `toolbarBuilder`

**`class` LdMarkdownFormatState** ([lib/src/markdown_format_state.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-1144648b323068691d0e1ced45415e0adf20c2824294db50bf510cdfac9a6eb8))
- ❇️ Class added: `LdMarkdownFormatState`

**`enum` LdMarkdownHeadingState** ([lib/src/markdown_format_state.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-1144648b323068691d0e1ced45415e0adf20c2824294db50bf510cdfac9a6eb8))
- ❇️ Enum added: `LdMarkdownHeadingState`

**`enum` LdMarkdownInlineFormat** ([lib/src/markdown_format_state.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-1144648b323068691d0e1ced45415e0adf20c2824294db50bf510cdfac9a6eb8))
- ❇️ Enum added: `LdMarkdownInlineFormat`

**`class` LdMarkdownToolbar** ([lib/src/markdown_toolbar.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-ed0633ba8e6d60687097e9bf62bcc66410c18ed21a1c60cf6758fc3de4886599))
- ❇️ Class added: `LdMarkdownToolbar`

**`typedef` LdMarkdownToolbarBuilder** ([lib/src/markdown_toolbar.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-ed0633ba8e6d60687097e9bf62bcc66410c18ed21a1c60cf6758fc3de4886599))
- ❇️ Typedef added: `LdMarkdownToolbarBuilder`

**`class` LdMarkdownToolbarButton** ([lib/src/markdown_toolbar.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-ed0633ba8e6d60687097e9bf62bcc66410c18ed21a1c60cf6758fc3de4886599))
- ❇️ Class added: `LdMarkdownToolbarButton`

**`function` ldMarkdownBlockTextStyle** ([lib/src/markdown_format_state.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-1144648b323068691d0e1ced45415e0adf20c2824294db50bf510cdfac9a6eb8))
- ❇️ Function added: `ldMarkdownBlockTextStyle`

#### 👀 Patch changes

**`class` LdMarkdownEditingController** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Property added: `_programmaticMutationRevision`
- 🔄 Method type changed: `_handleSoftTabBackspace` (`void` → `TextEditingValue?`), `_handleNewlineInserted` (`void` → `TextEditingValue?`)
- ❇️ Methods added: `_formatStateFrom`, `_canRunCommand`, `_applyProgrammaticValue`, `_toggleInline`, `_applyLineIndent`

**`class` _DocumentLine** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Class added: `_DocumentLine`

**`class` _EmptyInlineSpan** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Class added: `_EmptyInlineSpan`

**`class` _HeadingControl** ([lib/src/markdown_toolbar.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-ed0633ba8e6d60687097e9bf62bcc66410c18ed21a1c60cf6758fc3de4886599))
- ❇️ Class added: `_HeadingControl`

**`class` _HeadingMenuItem** ([lib/src/markdown_toolbar.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-ed0633ba8e6d60687097e9bf62bcc66410c18ed21a1c60cf6758fc3de4886599))
- ❇️ Class added: `_HeadingMenuItem`

**`class` _InlineSpanRange** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Class added: `_InlineSpanRange`

**`class` _LdMarkdownEditorState** ([lib/src/markdown_editor.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-f40a3d83a11f7f30653e1411eae72ae861ffa8128119dfe76c79f249bb2ba7f1))
- ❇️ Properties added: `_controllerCallbackSnapshot`, `_lastValidSelection`, `_undoEntries`, `_undoCursor`, `_seenProgrammaticMutationRevision`, `_lastTypingUndoTime`, `_lastEditWasTyping`, `_applyingHistory`, `_historyRequestActive`, `_historyRequestDirection`, `_historyRequestStartText`, `_syncingHostUndoValue`, `_boundUndoController`, `_hostApplyListenersAttached`, `_undoDirection`, `_redoDirection`, `_canUndoHistory`, `_canRedoHistory`
- ❌ Methods removed: `_indent`, `_unindent`, `_applyLineIndent`, `_wrapSelection`
- ❇️ Methods added: `_attachController`, `_detachController`, `_isSelectionWithinText`, `_recordValidSelection`, `_effectiveToolbarSelection`, `_prepareEditorForToolbarAction`, `_resetUndoHistoryForController`, `_bindUndoController`, `_unbindUndoController`, `_syncHostUndoValue`, `_handleHostUndoValueChanged`, `_handleHostUndoRequest`, `_handleHostRedoRequest`, `_handleHostUndoApply`, `_handleHostRedoApply`, `_handleControllerHistoryChanged`, `_performUndo`, `_performRedo`, `_applyHistoryMove`, `_handleTextFieldChanged`, `_buildToolbarContent`, `_toolbarDecoration`, `_buildDesktopToolbar`, `_buildMobileOverlay`

**`enum` _ListBlockKind** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Enum added: `_ListBlockKind`

**`class` _MarkdownControllerCallbacks** ([lib/src/markdown_editor.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-f40a3d83a11f7f30653e1411eae72ae861ffa8128119dfe76c79f249bb2ba7f1))
- ❇️ Class added: `_MarkdownControllerCallbacks`

**`class` _OpenInlineDelimiter** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Class added: `_OpenInlineDelimiter`

**`class` _ParsedHeading** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Class added: `_ParsedHeading`

**`class` _ParsedListLine** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Class added: `_ParsedListLine`

**`class` _TextEdit** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Class added: `_TextEdit`

**`class` _ToolbarDivider** ([lib/src/markdown_toolbar.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-ed0633ba8e6d60687097e9bf62bcc66410c18ed21a1c60cf6758fc3de4886599))
- ❇️ Class added: `_ToolbarDivider`

**`class` _ToolbarOverlayHost** ([lib/src/markdown_editor.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-f40a3d83a11f7f30653e1411eae72ae861ffa8128119dfe76c79f249bb2ba7f1))
- ❇️ Class added: `_ToolbarOverlayHost`

**`class` _ToolbarOverlayHostState** ([lib/src/markdown_editor.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-f40a3d83a11f7f30653e1411eae72ae861ffa8128119dfe76c79f249bb2ba7f1))
- ❇️ Class added: `_ToolbarOverlayHostState`

**`meta` pubspec.yaml** ([pubspec.yaml](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-8b7e9df87668ffa6a04b32e1769a33434999e54ae081c52e5d943c541d4c0d25))
- 📦 `liquid_flutter` version changed: from `^23.0.0-27` to `^23.0.0-29`
- 📦 Added `lucide_icons_flutter`: with version `^3.1.9`
- 📦 Added `provider`: with version `^6.0.2`

**`function` _applyLineListTransform** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_applyLineListTransform`

**`function` _applyLinePrefixEdits** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_applyLinePrefixEdits`

**`function` _applyTextEdits** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_applyTextEdits`

**`function` _blockSeparatorAfter** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_blockSeparatorAfter`

**`function` _blockSeparatorBefore** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_blockSeparatorBefore`

**`function` _buildGfmTable** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_buildGfmTable`

**`function` _computeBlockFormatSnapshot** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_computeBlockFormatSnapshot`

**`function` _emptyInlineSpanAtCaret** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_emptyInlineSpanAtCaret`

**`function` _headingLevelForKey** ([lib/src/markdown_editor.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-f40a3d83a11f7f30653e1411eae72ae861ffa8128119dfe76c79f249bb2ba7f1))
- ❇️ Function added: `_headingLevelForKey`

**`function` _insertBlockText** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_insertBlockText`

**`function` _insertFootnoteCommand** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_insertFootnoteCommand`

**`function` _insertInlineText** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_insertInlineText`

**`function` _insertTableCommand** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_insertTableCommand`

**`function` _isInFencedCode** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_isInFencedCode`

**`function` _isMarkdownWhitespace** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_isMarkdownWhitespace`

**`function` _lineInFences** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_lineInFences`

**`function` _lineIndexAtOffset** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_lineIndexAtOffset`

**`function` _lineInsideFenceContent** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_lineInsideFenceContent`

**`function` _lineIntersectsFence** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_lineIntersectsFence`

**`function` _lineIsBlockquote** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_lineIsBlockquote`

**`function` _lineIsBulletList** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_lineIsBulletList`

**`function` _lineIsOrderedList** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_lineIsOrderedList`

**`function` _lineIsTaskList** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_lineIsTaskList`

**`function` _mapOffsetThroughEdits** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_mapOffsetThroughEdits`

**`function` _markdownFencedCodeBlocks** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_markdownFencedCodeBlocks`

**`function` _markdownFencedCodeRanges** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_markdownFencedCodeRanges`

**`function` _markerForEmptyFormats** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_markerForEmptyFormats`

**`function` _parseBlockquoteLine** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_parseBlockquoteLine`

**`function` _parseBulletLine** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_parseBulletLine`

**`function` _parseHeadingLine** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_parseHeadingLine`

**`function` _parseMarkdownInlineSpans** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_parseMarkdownInlineSpans`

**`function` _parseMarkdownInlineSpansInDocument** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_parseMarkdownInlineSpansInDocument`

**`function` _parseOrderedLine** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_parseOrderedLine`

**`function` _parseTaskLine** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_parseTaskLine`

**`function` _resolveHeadingState** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_resolveHeadingState`

**`function` _selectionInsideFence** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_selectionInsideFence`

**`function` _shortcutHint** ([lib/src/markdown_toolbar.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-ed0633ba8e6d60687097e9bf62bcc66410c18ed21a1c60cf6758fc3de4886599))
- ❇️ Function added: `_shortcutHint`

**`function` _spanOverlapsFence** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_spanOverlapsFence`

**`function` _splitDocumentLines** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_splitDocumentLines`

**`function` _stripBlockStructure** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_stripBlockStructure`

**`function` _toggleBlockquoteBlock** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_toggleBlockquoteBlock`

**`function` _toggleCodeBlockCommand** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_toggleCodeBlockCommand`

**`function` _toggleListBlock** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_toggleListBlock`

**`function` _tooltipLabel** ([lib/src/markdown_toolbar.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-ed0633ba8e6d60687097e9bf62bcc66410c18ed21a1c60cf6758fc3de4886599))
- ❇️ Function added: `_tooltipLabel`

**`function` _touchedDocumentLines** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-10..liquid_flutter_md/v0.0.1-11#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_touchedDocumentLines`

## 0.0.1-10
Released on: 12/26/2026, changelog automatically generated.


### Bug Fixes

- **references:** address cycle 2 review findings ([80d7c92](commit/80d7c92))
- **references:** address cycle 1 review findings ([f97503b](commit/f97503b))
- **liquid_flutter_ai:** show click cursor on reference chip dismiss ([97d1ee3](commit/97d1ee3))
- **liquid_flutter_ai:** compact reference chips and keep boundary edits safe ([ad97a9e](commit/ad97a9e))
### Features

- **liquid_flutter_md:** add inline prompt references grammar and rendering ([a22b9f5](commit/a22b9f5))
- **liquid_flutter_ai:** capture selected reply text as a reference ([390a122](commit/390a122))
- **liquid_flutter_ai:** render reference chips in the transcript ([3e4afb9](commit/3e4afb9))
- **liquid_flutter_ai:** add LdReferenceEditingController ([f3b915a](commit/f3b915a))
- **liquid_flutter_ai:** add LdReferenceChip ([4e6f6f2](commit/4e6f6f2))
- **example:** demonstrate inline prompt references ([6baa9d0](commit/6baa9d0))

### API Changes

#### ✨ Minor changes

**`class` LdFileReference** ([lib/src/markdown/reference.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-4e8b8f7f9dbbea35c29141906425d4d8dee52d2dfd32454b0ff12bc4234fff74))
- ❇️ Class added: `LdFileReference`

**`class` LdMarkdown** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❇️ Params added in default constructor: `parseReferences` (named, optional, default: false), `referenceBuilder` (named, optional), `onReferenceTap` (named, optional)
- ❇️ Properties added: `parseReferences`, `referenceBuilder`, `onReferenceTap`

**`class` LdReference** ([lib/src/markdown/reference.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-4e8b8f7f9dbbea35c29141906425d4d8dee52d2dfd32454b0ff12bc4234fff74))
- ❇️ Class added: `LdReference`

**`class` LdTextReference** ([lib/src/markdown/reference.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-4e8b8f7f9dbbea35c29141906425d4d8dee52d2dfd32454b0ff12bc4234fff74))
- ❇️ Class added: `LdTextReference`

**`class` ReferenceMatch** ([lib/src/markdown/reference.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-4e8b8f7f9dbbea35c29141906425d4d8dee52d2dfd32454b0ff12bc4234fff74))
- ❇️ Class added: `ReferenceMatch`

**`class` ReferenceScanner** ([lib/src/markdown/reference.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-4e8b8f7f9dbbea35c29141906425d4d8dee52d2dfd32454b0ff12bc4234fff74))
- ❇️ Class added: `ReferenceScanner`

**`class` ReferenceSyntax** ([lib/src/markdown/inline_syntaxes/reference_syntax.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-3ab7f557ace45ee9ab36c890fad0e09057bde2edd360125d2a8fb9ff632b09b2))
- ❇️ Class added: `ReferenceSyntax`

**`function` buildText** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❇️ Params added in function `buildText`: `referenceBuilder` (named, optional), `onReferenceTap` (named, optional)

**`function` buildTextSpan** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❇️ Params added in function `buildTextSpan`: `referenceBuilder` (named, optional), `onReferenceTap` (named, optional)

**`function` markdownToWidgets** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❇️ Params added in function `markdownToWidgets`: `referenceBuilder` (named, optional), `onReferenceTap` (named, optional)

#### 👀 Patch changes

**`class` _LdMarkdownState** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❇️ Property added: `_cachedParseReferences`

**`class` _MarkdownRenderOptions** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❇️ Class added: `_MarkdownRenderOptions`

**`meta` pubspec.yaml** ([pubspec.yaml](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-8b7e9df87668ffa6a04b32e1769a33434999e54ae081c52e5d943c541d4c0d25))
- 📦 Added `characters`: with version `^1.4.1`

**`function` _buildAnchorSpan** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❌ Params removed in function `_buildAnchorSpan`: `children` (positional, required), `onLinkTap` (named, optional)
- ❇️ Params added in function `_buildAnchorSpan`: `options` (named, required), `childrenBuilder` (named, required)

**`function` _buildLdRefSpan** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❇️ Function added: `_buildLdRefSpan`

**`function` _buildList** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❌ Params removed in function `_buildList`: `onLinkTap` (named, optional), `onHashtagTap` (named, optional), `imageBuilder` (named, optional)
- ❇️ Param added in function `_buildList`: `options` (named, required)

**`function` _buildNestedListItem** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❌ Params removed in function `_buildNestedListItem`: `onLinkTap` (named, optional), `onHashtagTap` (named, optional), `imageBuilder` (named, optional)
- ❇️ Param added in function `_buildNestedListItem`: `options` (named, required)

**`function` _buildReferenceSpan** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❇️ Function added: `_buildReferenceSpan`

**`function` _buildStandaloneListItem** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❌ Params removed in function `_buildStandaloneListItem`: `onLinkTap` (named, optional), `onHashtagTap` (named, optional), `imageBuilder` (named, optional)
- ❇️ Param added in function `_buildStandaloneListItem`: `options` (named, required)

**`function` _buildSuperscriptSpan** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❌ Params removed in function `_buildSuperscriptSpan`: `onLinkTap` (named, optional), `onHashtagTap` (named, optional), `imageBuilder` (named, optional)
- ❇️ Param added in function `_buildSuperscriptSpan`: `options` (named, required)

**`function` _buildText** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❇️ Function added: `_buildText`

**`function` _buildTextSpan** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❇️ Function added: `_buildTextSpan`

**`function` _combineBlockWidgets** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❌ Params removed in function `_combineBlockWidgets`: `onLinkTap` (named, optional), `onHashtagTap` (named, optional), `imageBuilder` (named, optional)
- ❇️ Param added in function `_combineBlockWidgets`: `options` (named, required)

**`function` _elementToBlockWidget** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❌ Params removed in function `_elementToBlockWidget`: `onLinkTap` (named, optional), `onHashtagTap` (named, optional), `imageBuilder` (named, optional)
- ❇️ Param added in function `_elementToBlockWidget`: `options` (named, required)

**`function` _flatListSpans** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❌ Params removed in function `_flatListSpans`: `onLinkTap` (named, optional), `onHashtagTap` (named, optional), `imageBuilder` (named, optional)
- ❇️ Param added in function `_flatListSpans`: `options` (named, required)

**`function` _getDocument** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❇️ Param added in function `_getDocument`: `parseReferences` (named, optional, default: false)

**`function` _inlineNodesToSpans** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❌ Params removed in function `_inlineNodesToSpans`: `onLinkTap` (named, optional), `onHashtagTap` (named, optional), `imageBuilder` (named, optional)
- ❇️ Param added in function `_inlineNodesToSpans`: `options` (named, required)

**`function` _listItemInlineSpans** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❌ Params removed in function `_listItemInlineSpans`: `onLinkTap` (named, optional), `onHashtagTap` (named, optional), `imageBuilder` (named, optional)
- ❇️ Param added in function `_listItemInlineSpans`: `options` (named, required)

**`function` _markdownToWidgets** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❇️ Function added: `_markdownToWidgets`

**`function` _nodeToBlockWidget** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❌ Params removed in function `_nodeToBlockWidget`: `onLinkTap` (named, optional), `onHashtagTap` (named, optional), `imageBuilder` (named, optional)
- ❇️ Param added in function `_nodeToBlockWidget`: `options` (named, required)

**`function` _parseMarkdownNodes** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❇️ Param added in function `_parseMarkdownNodes`: `parseReferences` (named, optional, default: false)

**`function` _tableCellContent** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-9..liquid_flutter_md/v0.0.1-10#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❌ Params removed in function `_tableCellContent`: `onLinkTap` (named, optional), `onHashtagTap` (named, optional), `imageBuilder` (named, optional)
- ❇️ Param added in function `_tableCellContent`: `options` (named, required)

## Unreleased

### Features

- Add inline prompt references: `LdReference` (`LdFileReference`,
  `LdTextReference`) with `toToken`, `parseAll`, `tryParse` and normalized
  `capture`, `ReferenceSyntax` in the new
  `ExtensionSet.gitHubWebWithReferences`, and opt-in `LdMarkdown` rendering via
  `parseReferences`, `referenceBuilder` and `onReferenceTap`. The lower-level
  `markdownToWidgets`, `buildText` and `buildTextSpan` helpers also accept
  optional `referenceBuilder` and `onReferenceTap` hooks.
- Export `ReferenceScanner` and `ReferenceMatch` for offset-aware reference
  consumers such as the compose editing controller.

## 0.0.1-9
Released on: 12/26/2026, changelog automatically generated.

### API Changes

#### 👀 Patch changes

**`meta` pubspec.yaml** ([pubspec.yaml](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-8..liquid_flutter_md/v0.0.1-9#diff-8b7e9df87668ffa6a04b32e1769a33434999e54ae081c52e5d943c541d4c0d25))
- 📦 `liquid_flutter` version changed: from `^23.0.0-24` to `^23.0.0-27`

## 0.0.1-8
Released on: 12/26/2026, changelog automatically generated.


### Bug Fixes

- address review findings for markdown checkbox toggle ([612690e](commit/612690e))
- toggle markdown task checkboxes in editor ([2bb24d6](commit/2bb24d6))

### API Changes

#### ✨ Minor changes

**`class` LdMarkdownEditingController** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-7..liquid_flutter_md/v0.0.1-8#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Property added: `onCheckboxChanged`
- ❇️ Method added: `toggleCheckboxAt`

#### 👀 Patch changes

**`class` LdMarkdownEditingController** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-7..liquid_flutter_md/v0.0.1-8#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Param added in method `_emitLine`: `sourceOffset` (named, required)

**`class` _LdMarkdownEditorState** ([lib/src/markdown_editor.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-7..liquid_flutter_md/v0.0.1-8#diff-f40a3d83a11f7f30653e1411eae72ae861ffa8128119dfe76c79f249bb2ba7f1))
- ❇️ Method added: `_syncControllerCallbacks`

**`function` _isCheckedCheckState** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-7..liquid_flutter_md/v0.0.1-8#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_isCheckedCheckState`

**`function` _isValidCheckState** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-7..liquid_flutter_md/v0.0.1-8#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_isValidCheckState`

**`function` _toggledCheckState** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-7..liquid_flutter_md/v0.0.1-8#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❇️ Function added: `_toggledCheckState`

## 0.0.1-7
Released on: 12/21/2026, changelog automatically generated.

### API Changes

#### ✨ Minor changes

**`class` LdMarkdownEditor** ([lib/src/markdown_editor.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-6..liquid_flutter_md/v0.0.1-7#diff-f40a3d83a11f7f30653e1411eae72ae861ffa8128119dfe76c79f249bb2ba7f1))
- ❇️ Param added in default constructor: `enableSwipeToIndent` (named, optional, default: true)
- ❇️ Property added: `enableSwipeToIndent`

#### 👀 Patch changes

**`class` LdMarkdownEditingController** ([lib/src/markdown_editing_controller.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-6..liquid_flutter_md/v0.0.1-7#diff-95e482a0afbe0031185502811443ca1d6f73cad700f63553b989be1ab5b96023))
- ❌ Properties removed: `_activeRecognizers`, `_gesturesEnabled`, `_initialBuildDone`
- ➖ Method annotation removed: `dispose` (@override)
- ➕ Method annotation added: `dispose` (@mustCallSuper)
- ❌ Method removed: `_disposeRecognizers`
- ❇️ Method added: `_handleSoftTabBackspace`

**`class` _LdMarkdownEditorState** ([lib/src/markdown_editor.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-6..liquid_flutter_md/v0.0.1-7#diff-f40a3d83a11f7f30653e1411eae72ae861ffa8128119dfe76c79f249bb2ba7f1))
- ❇️ Properties added: `_swipeMinDistance`, `_swipeMaxDuration`, `_swipePointer`, `_swipeDelta`, `_swipeStartTimestamp`, `_swipeCancelled`
- ❇️ Methods added: `_applyLineIndent`, `_handlePointerDown`, `_handlePointerMove`, `_handlePointerCancel`, `_handlePointerUp`

**`meta` pubspec.yaml** ([pubspec.yaml](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-6..liquid_flutter_md/v0.0.1-7#diff-8b7e9df87668ffa6a04b32e1769a33434999e54ae081c52e5d943c541d4c0d25))
- 📦 `liquid_flutter` version changed: from `^23.0.0-8` to `^23.0.0-24`

## 0.0.1-6
Released on: 11/25/2026, changelog automatically generated.

### API Changes

#### 💣 Breaking changes

**`meta` pubspec.yaml** ([pubspec.yaml](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-5..liquid_flutter_md/v0.0.1-6#diff-8b7e9df87668ffa6a04b32e1769a33434999e54ae081c52e5d943c541d4c0d25))
- 🎯 Minimum Flutter SDK version increased: from `>=1.17.0` to `>=3.47.0`

#### 👀 Patch changes

**`meta` pubspec.yaml** ([pubspec.yaml](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-5..liquid_flutter_md/v0.0.1-6#diff-8b7e9df87668ffa6a04b32e1769a33434999e54ae081c52e5d943c541d4c0d25))
- 📦 Added `material_ui`: with version `^1.11.0`

## 0.0.1-5
Released on: 11/12/2026, changelog automatically generated.

## 0.0.1-4
Released on: 11/12/2026, changelog automatically generated.

## 0.0.1-3
Released on: 11/12/2026, changelog automatically generated.

### API Changes

#### 👀 Patch changes

**`function` _codeLanguage** ([lib/markdown_widget.dart](https://github.com/emdgroup-liquid/liquid-flutter/compare/liquid_flutter_md/v0.0.1-2..liquid_flutter_md/v0.0.1-3#diff-ed771ba8e44e4634e65cf206b648bcdfc734e96895a1b5874d229b917fc6f162))
- ❇️ Function added: `_codeLanguage`

## 0.0.1-2
Released on: 8/22/2026, changelog automatically generated.

## 0.0.1-2

* `LdMarkdown` footnote refs open their definition in an `LdContextMenu`.
* `LdMarkdownEditor` enumerates GFM footnotes (`[^label]` / `[^label]:`).

## 0.0.1-1

* Initial release: `LdMarkdown` viewer and `LdMarkdownEditor` with
  `LdMarkdownEditingController`.
