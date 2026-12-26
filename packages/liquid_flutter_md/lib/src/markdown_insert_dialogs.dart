import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_md/src/markdown_editing_controller.dart';
import 'package:material_ui/material_ui.dart';

// ---------------------------------------------------------------------------
// Insert dialog infrastructure
// ---------------------------------------------------------------------------

typedef _LinkDialogResult = ({String url, String label});
typedef _ImageDialogResult = ({String src, String alt});
typedef _TableDialogResult = ({int rows, int cols});

String _selectedControllerText(LdMarkdownEditingController controller) {
  final selection = controller.value.selection;
  if (!selection.isValid || selection.isCollapsed) return '';
  final source = controller.text;
  if (selection.start < 0 || selection.end > source.length) return '';
  return source.substring(selection.start, selection.end);
}

Future<T?> _showInsertRoute<T>({
  required BuildContext context,
  required LdSize dialogSize,
  required WidgetBuilder builder,
}) async {
  final previousFocus = FocusManager.instance.primaryFocus;
  final result = await LdModalRoute<T>(
    context: context,
    dialogSize: dialogSize,
    pageBuilder: builder,
  ).show(context);
  if (previousFocus != null &&
      previousFocus.context != null &&
      previousFocus.canRequestFocus) {
    previousFocus.requestFocus();
  }
  return result;
}

/// Opens the shared link insert dialog for [controller] and inserts the link
/// when the author confirms.
Future<void> openLinkInsertDialog(
  BuildContext context,
  LdMarkdownEditingController controller,
) async {
  final initialLabel = _selectedControllerText(controller);
  final result = await _showInsertRoute<_LinkDialogResult>(
    context: context,
    dialogSize: LdSize.m,
    builder: (dialogContext) => _LinkInsertDialog(initialLabel: initialLabel),
  );
  if (result == null) return;
  final url = result.url.trim();
  if (url.isEmpty) return;
  final label = result.label.trim().isEmpty ? url : result.label;
  controller.insertLink(url, label);
}

Future<void> openImageInsertDialog(
  BuildContext context,
  LdMarkdownEditingController controller,
) async {
  final result = await _showInsertRoute<_ImageDialogResult>(
    context: context,
    dialogSize: LdSize.m,
    builder: (dialogContext) => const _ImageInsertDialog(),
  );
  if (result == null) return;
  final src = result.src.trim();
  if (src.isEmpty) return;
  controller.insertImage(src, result.alt);
}

Future<void> openTableInsertDialog(
  BuildContext context,
  LdMarkdownEditingController controller,
) async {
  final result = await _showInsertRoute<_TableDialogResult>(
    context: context,
    dialogSize: LdSize.s,
    builder: (dialogContext) => const _TableInsertDialog(),
  );
  if (result == null) return;
  controller.insertTable(result.rows, result.cols);
}

final RegExp _footnoteTokenPattern = RegExp(r'\[\^([^\]]+)\]');
final RegExp _footnoteReferencePattern = RegExp(r'\[\^([^\] \r\n\t]+)\](?!:)');
final RegExp _footnoteDefinitionPattern = RegExp(
  r'^[ ]{0,3}\[\^([^\] \r\n\t]+)\]:',
  multiLine: true,
);

Set<String> _footnoteLabels(String source) => {
  for (final match in _footnoteTokenPattern.allMatches(source))
    match.group(1)!.trim().toLowerCase(),
};

int _footnoteOrdinalCount(String source) {
  final defined = {
    for (final match in _footnoteDefinitionPattern.allMatches(source))
      match.group(1)!.toLowerCase(),
  };
  final referenced = {
    for (final match in _footnoteReferencePattern.allMatches(source))
      if (defined.contains(match.group(1)!.toLowerCase()))
        match.group(1)!.toLowerCase(),
  };
  return referenced.length;
}

int _nextFootnoteLabel(String source) {
  final used = <int>{};
  for (final match in _footnoteTokenPattern.allMatches(source)) {
    final value = int.tryParse(match.group(1)!);
    if (value != null && value > 0) used.add(value);
  }
  // Start above the rendered footnote count so the suggested label does not
  // collide with a visible footnote number rendered from a non-numeric label
  // such as `[^bignote]`.
  var next = _footnoteOrdinalCount(source) + 1;
  while (used.contains(next)) {
    next++;
  }
  return next;
}

bool _isValidFootnoteLabel(String value) {
  final label = value.trim();
  return label.isNotEmpty && !RegExp(r'[\s\]]').hasMatch(label);
}

Future<void> openFootnoteInsertDialog(
  BuildContext context,
  LdMarkdownEditingController controller,
) async {
  final source = controller.text;
  final initialLabel = '${_nextFootnoteLabel(source)}';
  final existingLabels = _footnoteLabels(source);
  final label = await _showInsertRoute<String>(
    context: context,
    dialogSize: LdSize.s,
    builder: (dialogContext) => _FootnoteInsertDialog(
      initialLabel: initialLabel,
      existingLabels: existingLabels,
    ),
  );
  if (label == null) return;
  controller.insertFootnote(label);
}

class _InsertDialogScaffold extends StatelessWidget {
  const _InsertDialogScaffold({
    required this.title,
    required this.child,
    required this.confirmEnabled,
    required this.onConfirm,
  });

  final String title;
  final Widget child;
  final bool confirmEnabled;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return LdScaffold(
      body: LdAppBar(
        title: LdText.hs(title),
        child: LdAppBar(
          positionMode: LdAppBarPositionMode.bottom,
          avoidViewInsets: true,
          attachedMode: LdAppBarAttachedMode.attached,
          actions: [
            LdFlexibleChild(
              child: LdButton.vague(
                key: const Key('ld-markdown-dialog-cancel'),
                color: theme.error,
                width: double.infinity,
                size: LdSize.l,
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
            ),
            LdFlexibleChild(
              child: LdButton.filled(
                key: const Key('ld-markdown-dialog-confirm'),
                size: LdSize.l,
                width: double.infinity,
                disabled: !confirmEnabled,
                onPressed: onConfirm,
                child: const Text('Insert'),
              ),
            ),
          ],
          child: LdScaffoldBody(
            shrinkWrap: true,
            minimumPadding: theme.pad(size: LdSize.l),
            children: [child],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Link dialog
// ---------------------------------------------------------------------------

class _LinkInsertDialog extends StatefulWidget {
  const _LinkInsertDialog({required this.initialLabel});

  final String initialLabel;

  @override
  State<_LinkInsertDialog> createState() => _LinkInsertDialogState();
}

class _LinkInsertDialogState extends State<_LinkInsertDialog> {
  final TextEditingController _urlController = TextEditingController();
  late final TextEditingController _labelController = TextEditingController(
    text: widget.initialLabel,
  );

  bool get _isValid => _urlController.text.trim().isNotEmpty;

  @override
  void dispose() {
    _urlController.dispose();
    _labelController.dispose();
    super.dispose();
  }

  void _submit() {
    final url = _urlController.text.trim();
    if (url.isEmpty) return;
    Navigator.of(
      context,
    ).pop<_LinkDialogResult>((url: url, label: _labelController.text));
  }

  @override
  Widget build(BuildContext context) {
    return _InsertDialogScaffold(
      title: 'Insert link',
      confirmEnabled: _isValid,
      onConfirm: _submit,
      child: LdAutoSpace(
        children: [
          LdInput(
            key: const Key('ld-markdown-link-url'),
            controller: _urlController,
            label: 'URL',
            hint: 'https://example.com',
            autofocus: true,
            valid: _isValid,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) {
              if (_isValid) _submit();
            },
          ),
          LdInput(
            key: const Key('ld-markdown-link-label'),
            controller: _labelController,
            label: 'Label',
            hint: 'Link text',
            onSubmitted: (_) {
              if (_isValid) _submit();
            },
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Image dialog
// ---------------------------------------------------------------------------

class _ImageInsertDialog extends StatefulWidget {
  const _ImageInsertDialog();

  @override
  State<_ImageInsertDialog> createState() => _ImageInsertDialogState();
}

class _ImageInsertDialogState extends State<_ImageInsertDialog> {
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _altController = TextEditingController();

  bool get _isValid => _urlController.text.trim().isNotEmpty;

  @override
  void dispose() {
    _urlController.dispose();
    _altController.dispose();
    super.dispose();
  }

  void _submit() {
    final src = _urlController.text.trim();
    if (src.isEmpty) return;
    Navigator.of(
      context,
    ).pop<_ImageDialogResult>((src: src, alt: _altController.text));
  }

  @override
  Widget build(BuildContext context) {
    return _InsertDialogScaffold(
      title: 'Insert image',
      confirmEnabled: _isValid,
      onConfirm: _submit,
      child: LdAutoSpace(
        children: [
          LdInput(
            key: const Key('ld-markdown-image-url'),
            controller: _urlController,
            label: 'URL',
            hint: 'https://example.com/image.png',
            autofocus: true,
            valid: _isValid,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) {
              if (_isValid) _submit();
            },
          ),
          LdInput(
            key: const Key('ld-markdown-image-alt'),
            controller: _altController,
            label: 'Alt text',
            hint: 'Describe the image',
            onSubmitted: (_) {
              if (_isValid) _submit();
            },
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Table dialog
// ---------------------------------------------------------------------------

class _TableInsertDialog extends StatefulWidget {
  const _TableInsertDialog();

  @override
  State<_TableInsertDialog> createState() => _TableInsertDialogState();
}

class _TableInsertDialogState extends State<_TableInsertDialog> {
  static const int _minCount = 1;
  static const int _maxCount = 10;

  int _rows = 2;
  int _cols = 2;

  void _submit() {
    Navigator.of(context).pop<_TableDialogResult>((rows: _rows, cols: _cols));
  }

  List<LdSelectItem<int>> _countItems(String keyPrefix) => [
    for (var count = _minCount; count <= _maxCount; count++)
      LdSelectItem<int>(
        value: count,
        key: Key('$keyPrefix-$count'),
        child: Text('$count'),
      ),
  ];

  @override
  Widget build(BuildContext context) {
    return _InsertDialogScaffold(
      title: 'Insert table',
      confirmEnabled: true,
      onConfirm: _submit,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: LdSelect<int>(
              key: const Key('ld-markdown-table-rows'),
              label: 'Rows',
              value: _rows,
              onChanged: (value) => setState(() => _rows = value),
              items: _countItems('ld-markdown-table-rows'),
            ),
          ),
          ldHSpacerM,
          Expanded(
            child: LdSelect<int>(
              key: const Key('ld-markdown-table-columns'),
              label: 'Columns',
              value: _cols,
              onChanged: (value) => setState(() => _cols = value),
              items: _countItems('ld-markdown-table-columns'),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Footnote dialog
// ---------------------------------------------------------------------------

class _FootnoteInsertDialog extends StatefulWidget {
  const _FootnoteInsertDialog({
    required this.initialLabel,
    required this.existingLabels,
  });

  final String initialLabel;
  final Set<String> existingLabels;

  @override
  State<_FootnoteInsertDialog> createState() => _FootnoteInsertDialogState();
}

class _FootnoteInsertDialogState extends State<_FootnoteInsertDialog> {
  late final TextEditingController _labelController = TextEditingController(
    text: widget.initialLabel,
  );

  String get _trimmedLabel => _labelController.text.trim();

  bool get _isLabelValid => _isValidFootnoteLabel(_labelController.text);

  bool get _isDuplicate =>
      _isLabelValid &&
      widget.existingLabels.contains(_trimmedLabel.toLowerCase());

  bool get _isValid => _isLabelValid && !_isDuplicate;

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_isValid) return;
    Navigator.of(context).pop<String>(_trimmedLabel);
  }

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);
    return _InsertDialogScaffold(
      title: 'Insert footnote',
      confirmEnabled: _isValid,
      onConfirm: _submit,
      child: LdAutoSpace(
        children: [
          LdText.p(
            'Inserts a [^label] reference at the cursor and adds a [^label]: '
            'definition at the end of the document. The cursor moves to the '
            'definition so you can type the footnote text.',
          ),
          LdInput(
            key: const Key('ld-markdown-footnote-label'),
            controller: _labelController,
            label: 'Footnote label',
            hint: 'note',
            autofocus: true,
            selectAllOnFocus: true,
            valid: _isValid,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _submit(),
          ),
          if (_isDuplicate)
            LdText.ps(
              'This label is already used in the document. Choose another '
              'label.',
              color: theme.errorColorText,
            ),
        ],
      ),
    );
  }
}
