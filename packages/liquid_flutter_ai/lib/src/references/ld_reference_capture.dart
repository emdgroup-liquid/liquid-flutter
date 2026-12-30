import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show SelectedContent;
import 'package:flutter/services.dart';
import 'package:liquid_flutter_md/liquid_flutter_md.dart';
import 'package:material_ui/material_ui.dart';

/// Turns a text selection inside [child] into a quoted-text reference.
///
/// Wraps [child] in the single [SelectionArea] for this subtree. The keyboard
/// model is: select text in the selectable content, then trigger the capture
/// shortcut ([activator], default `Cmd+L` on Apple platforms and `Ctrl+L`
/// elsewhere) or choose "Add reference" from the selection context menu. The
/// result is an [LdTextReference] token that the host inserts into the draft,
/// typically through `LdReferenceEditingController.insertTextReference`; in
/// the draft the token renders as a chip and Backspace adjacent to it removes
/// the whole token.
///
/// Empty and whitespace-only selections are no-ops.
///
/// The shortcut binding sits above the [SelectionArea] without requesting
/// focus, so the selection region keeps focus and its selection while the
/// shortcut is active. On web, browsers own `Cmd/Ctrl+L` (focus address bar);
/// pass a different [activator] or rely on the context-menu item, which is the
/// primary path there.
class LdReferenceCapture extends StatefulWidget {
  /// Message id embedded in captured [LdTextReference]s.
  final String messageId;

  /// Called with the captured reference when the shortcut or context-menu item
  /// is invoked on a non-empty selection.
  final ValueChanged<LdTextReference> onAddReference;

  /// Keyboard shortcut that captures the current selection.
  ///
  /// Defaults to `Cmd+L` on Apple platforms and `Ctrl+L` on other platforms.
  /// On web browsers own `Cmd/Ctrl+L`, so configure a different chord or use
  /// the context-menu item.
  final ShortcutActivator? activator;

  /// Selectable content owned by this capture region.
  final Widget? child;

  const LdReferenceCapture({
    super.key,
    required this.messageId,
    required this.onAddReference,
    this.activator,
    this.child,
  });

  @override
  State<LdReferenceCapture> createState() => _LdReferenceCaptureState();
}

class _LdReferenceCaptureState extends State<LdReferenceCapture> {
  /// Most recent non-empty plain-text selection. Flutter does not re-emit the
  /// same excerpt, and losing focus clears the live selection, so the excerpt
  /// is snapshotted when it is selected and read when capture is triggered.
  String? _selectedText;

  ShortcutActivator get _activator {
    final configured = widget.activator;
    if (configured != null) return configured;
    final apple =
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.iOS;
    return apple
        ? const SingleActivator(LogicalKeyboardKey.keyL, meta: true)
        : const SingleActivator(LogicalKeyboardKey.keyL, control: true);
  }

  void _handleSelectionChanged(SelectedContent? content) {
    if (content == null) return;
    if (content.plainText.isEmpty) return;
    _selectedText = content.plainText;
  }

  void _capture() {
    final selection = _selectedText;
    if (selection == null) return;
    final reference = LdReference.capture(
      messageId: widget.messageId,
      selection: selection,
    );
    if (reference.excerpt.isEmpty) return;
    widget.onAddReference(reference);
  }

  Widget _buildContextMenu(
    BuildContext context,
    SelectableRegionState selectableRegionState,
  ) {
    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: selectableRegionState.contextMenuAnchors,
      buttonItems: [
        ...selectableRegionState.contextMenuButtonItems,
        ContextMenuButtonItem(
          label: 'Add reference',
          onPressed: () {
            selectableRegionState.hideToolbar();
            _capture();
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {_activator: _capture},
      child: SelectionArea(
        onSelectionChanged: _handleSelectionChanged,
        contextMenuBuilder: _buildContextMenu,
        child: widget.child ?? const SizedBox.shrink(),
      ),
    );
  }
}
