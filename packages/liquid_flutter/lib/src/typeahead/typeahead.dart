import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

/// Callback emitted by [LdTypeahead] with both raw Query text and its parsed
/// [LdQuery].
typedef LdTypeaheadQueryCallback = void Function(String text, LdQuery query);

/// A token-aware Typeahead field built on [LdInput] and
/// [LdQueryEditingController].
///
/// The field's editable text stays the canonical flat Query while Tokens are
/// highlighted by the controller's spans. On change and submit the host
/// receives both the raw [String] text and the parsed [LdQuery]. Core does not
/// evaluate Queries against app data.
class LdTypeahead extends StatefulWidget {
  const LdTypeahead({
    super.key,
    this.controller,
    this.qualifiers,
    this.hint = '',
    this.label,
    this.onChanged,
    this.onSubmitted,
    this.onCleared,
    this.leading,
    this.trailing,
    this.trailingHint,
    this.autofocus = false,
    this.disabled = false,
    this.focusNode,
    this.textInputAction,
    this.showClear = false,
    this.size = LdSize.m,
    this.allowTapOutside = false,
    this.padding,
    this.textInputCapture,
    this.logEvents,
    this.captureValue,
    this.eventKey,
  });

  /// Optional external controller. When omitted the field creates and owns one.
  final LdQueryEditingController? controller;

  /// Qualifiers used to parse and highlight Tokens.
  ///
  /// When non-null this list is assigned to the active controller. When null
  /// an external controller keeps its own qualifiers.
  final List<LdTypeaheadQualifier>? qualifiers;

  final String hint;
  final String? label;

  /// Called when the raw Query text changes, with the raw text and parsed
  /// [LdQuery].
  final LdTypeaheadQueryCallback? onChanged;

  /// Called on submit, with the raw Query text and parsed [LdQuery].
  final LdTypeaheadQueryCallback? onSubmitted;

  final VoidCallback? onCleared;
  final Widget? leading;
  final Widget? trailing;
  final Widget? trailingHint;
  final bool autofocus;
  final bool disabled;
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;
  final bool showClear;
  final LdSize size;
  final bool allowTapOutside;
  final EdgeInsets? padding;
  final LdTextInputCapture? textInputCapture;
  final bool? logEvents;
  final bool? captureValue;
  final String? eventKey;

  @override
  State<LdTypeahead> createState() => _LdTypeaheadState();
}

class _LdTypeaheadState extends State<LdTypeahead> {
  late LdQueryEditingController _controller;
  late bool _ownsController;
  late String _lastNotifiedText;

  @override
  void initState() {
    super.initState();
    _attachController(widget.controller);
  }

  void _attachController(LdQueryEditingController? controller) {
    if (controller != null) {
      _controller = controller;
      _ownsController = false;
      final qualifiers = widget.qualifiers;
      if (qualifiers != null) {
        _controller.qualifiers = qualifiers;
      }
    } else {
      _controller = LdQueryEditingController(
        qualifiers: widget.qualifiers ?? const [],
      );
      _ownsController = true;
    }
    _lastNotifiedText = _controller.text;
  }

  @override
  void didUpdateWidget(covariant LdTypeahead oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      if (_ownsController) {
        _controller.dispose();
      }
      _attachController(widget.controller);
      return;
    }
    final qualifiers = widget.qualifiers;
    if (qualifiers != null && qualifiers != oldWidget.qualifiers) {
      _controller.qualifiers = qualifiers;
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  void _handleChanged(String text) {
    if (text == _lastNotifiedText) return;
    _lastNotifiedText = text;
    widget.onChanged?.call(text, _controller.query);
  }

  void _handleSubmitted(String text) {
    _lastNotifiedText = text;
    widget.onSubmitted?.call(text, _controller.query);
  }

  @override
  Widget build(BuildContext context) {
    return LdInput(
      key: ObjectKey(_controller),
      hint: widget.hint,
      label: widget.label,
      controller: _controller,
      onChanged: _handleChanged,
      onSubmitted: _handleSubmitted,
      onCleared: widget.onCleared,
      leading: widget.leading,
      trailing: widget.trailing,
      trailingHint: widget.trailingHint,
      autofocus: widget.autofocus,
      disabled: widget.disabled,
      focusNode: widget.focusNode,
      textInputAction: widget.textInputAction,
      showClear: widget.showClear,
      size: widget.size,
      allowTapOutside: widget.allowTapOutside,
      padding: widget.padding,
      textInputCapture: widget.textInputCapture,
      logEvents: widget.logEvents,
      captureValue: widget.captureValue,
      eventKey: widget.eventKey,
    );
  }
}
