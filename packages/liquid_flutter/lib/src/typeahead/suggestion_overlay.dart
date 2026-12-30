import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

/// Anchor mode used to position a Suggestion Menu overlay.
enum LdSuggestionAnchor {
  /// Below the anchor field.
  field,

  /// Below the caret's line box.
  caret,

  /// Floating card directly above the soft keyboard.
  keyboard,
}

/// Geometry for positioning a Suggestion Menu inside an overlay stack.
///
/// The positional fields mirror [Positioned]; [alignment] and [constraints]
/// are applied to the child before placement when set.
class LdSuggestionMenuPosition {
  const LdSuggestionMenuPosition({
    this.left,
    this.top,
    this.right,
    this.bottom,
    this.width,
    this.height,
    this.alignment,
    this.constraints,
  });

  final double? left;
  final double? top;
  final double? right;
  final double? bottom;
  final double? width;
  final double? height;
  final Alignment? alignment;
  final BoxConstraints? constraints;

  /// Positions a field-anchored menu below its anchor rect.
  factory LdSuggestionMenuPosition.field({
    required Rect anchorRect,
    double gap = 4,
    double maxHeight = LdSuggestionMenu.defaultMaxHeight,
  }) {
    return LdSuggestionMenuPosition(
      left: anchorRect.left,
      top: anchorRect.bottom + gap,
      width: anchorRect.width,
      height: maxHeight,
      alignment: Alignment.topLeft,
      constraints: BoxConstraints(maxHeight: maxHeight),
    );
  }

  /// Positions a caret-anchored menu from the caret's line box.
  factory LdSuggestionMenuPosition.caret({
    required Rect caretRect,
    double gap = 4,
    double maxHeight = LdSuggestionMenu.defaultMaxHeight,
    double? width,
    double? left,
  }) {
    return LdSuggestionMenuPosition(
      left: left ?? caretRect.left,
      top: caretRect.bottom + gap,
      width: width,
      height: maxHeight,
      alignment: Alignment.topLeft,
      constraints: BoxConstraints(maxHeight: maxHeight),
    );
  }

  /// Positions a keyboard-anchored floating card above the soft keyboard.
  factory LdSuggestionMenuPosition.aboveKeyboard({
    required EdgeInsets viewInsets,
    double padding = 16,
    double maxHeight = LdSuggestionMenu.defaultMaxHeight,
  }) {
    return LdSuggestionMenuPosition(
      left: padding,
      right: padding,
      bottom: viewInsets.bottom + padding,
      constraints: BoxConstraints(maxHeight: maxHeight),
    );
  }

  /// Preserves the bottom navigation bar overlay placement used by
  /// [LdSearchInput].
  factory LdSuggestionMenuPosition.bottomNavigationBar({
    required Rect anchorRect,
    required double screenHeight,
    required double topInset,
    double padding = 16,
  }) {
    return LdSuggestionMenuPosition(
      left: padding,
      right: padding,
      bottom: screenHeight - anchorRect.top + 2 * padding,
      top: topInset,
    );
  }

  /// Wraps [child] in the matching [Positioned] widget.
  Widget position(Widget child) {
    Widget positionedChild = child;

    final alignment = this.alignment;
    final constraints = this.constraints;
    if (alignment != null && constraints != null) {
      positionedChild = Align(
        alignment: alignment,
        child: ConstrainedBox(constraints: constraints, child: child),
      );
    } else if (alignment != null) {
      positionedChild = Align(alignment: alignment, child: child);
    } else if (constraints != null) {
      positionedChild = ConstrainedBox(constraints: constraints, child: child);
    }

    return Positioned(
      left: left,
      top: top,
      right: right,
      bottom: bottom,
      width: width,
      height: height,
      child: positionedChild,
    );
  }
}

/// Converts a render box's bounds into the coordinate space of the nearest
/// [Overlay].
///
/// Overlay children use the overlay's own coordinate space, which can be offset
/// from screen-root coordinates (nested Navigator, embedded view, transformed
/// ancestor, etc.).
Rect? ldRectInOverlay(BuildContext context, RenderBox? box) {
  if (box == null || !box.hasSize) return null;

  final overlayBox = Overlay.of(context).context.findRenderObject() as RenderBox?;
  if (overlayBox == null) return null;

  final pos = box.localToGlobal(Offset.zero, ancestor: overlayBox);
  return Rect.fromLTWH(pos.dx, pos.dy, box.size.width, box.size.height);
}

/// Shared low-level overlay host for a Suggestion Menu.
///
/// Renders the dismiss barrier, fade lifecycle, focus scope, and menu placement
/// for a given [anchorRectListenable] and [anchor] mode. The menu content is
/// supplied through [builder].
class LdSuggestionOverlay extends StatefulWidget {
  const LdSuggestionOverlay({
    super.key,
    required this.anchorRectListenable,
    required this.onBarrierDismiss,
    required this.suggestionsFocusNode,
    required this.builder,
    this.anchor = LdSuggestionAnchor.field,
    this.positionBuilder,
    this.maxHeight = LdSuggestionMenu.defaultMaxHeight,
    this.gap = 4,
    this.keyboardPadding = 16,
  });

  /// Anchor rect in [Overlay] coordinates. The overlay renders nothing while
  /// this is null.
  final ValueListenable<Rect?> anchorRectListenable;

  /// Anchor mode used unless [positionBuilder] overrides placement.
  final LdSuggestionAnchor anchor;

  /// Optional placement override, for example the legacy bottom navigation bar
  /// placement.
  final LdSuggestionMenuPosition Function(BuildContext context, Rect anchorRect)? positionBuilder;

  /// Called after the barrier fade-out completes.
  final VoidCallback onBarrierDismiss;

  /// Focus scope node used for keyboard navigation inside the menu.
  final FocusScopeNode suggestionsFocusNode;

  /// Builds the menu content.
  final WidgetBuilder builder;

  /// Maximum height passed to the default anchor placements.
  final double maxHeight;

  /// Gap between a field/caret anchor and the menu.
  final double gap;

  /// Horizontal padding for the keyboard-anchored floating card.
  final double keyboardPadding;

  @override
  State<LdSuggestionOverlay> createState() => _LdSuggestionOverlayState();
}

class _LdSuggestionOverlayState extends State<LdSuggestionOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _fadeController;
  late final CurvedAnimation _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _fadeController.forward();
    widget.anchorRectListenable.addListener(_onAnchorRectChanged);
  }

  @override
  void didUpdateWidget(LdSuggestionOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.anchorRectListenable != widget.anchorRectListenable) {
      oldWidget.anchorRectListenable.removeListener(_onAnchorRectChanged);
      widget.anchorRectListenable.addListener(_onAnchorRectChanged);
    }
  }

  @override
  void dispose() {
    _fadeAnimation.dispose();
    _fadeController.dispose();
    widget.anchorRectListenable.removeListener(_onAnchorRectChanged);
    super.dispose();
  }

  void _onAnchorRectChanged() {
    if (mounted) setState(() {});
  }

  void _onBarrierTapped() {
    // Fade out first so the animation is visible, then notify the parent.
    _fadeController.reverse().then((_) {
      if (mounted) widget.onBarrierDismiss();
    });
  }

  LdSuggestionMenuPosition _resolvePosition(BuildContext context, Rect anchorRect) {
    final positionBuilder = widget.positionBuilder;
    if (positionBuilder != null) {
      return positionBuilder(context, anchorRect);
    }

    switch (widget.anchor) {
      case LdSuggestionAnchor.field:
        return LdSuggestionMenuPosition.field(
          anchorRect: anchorRect,
          gap: widget.gap,
          maxHeight: widget.maxHeight,
        );
      case LdSuggestionAnchor.caret:
        return LdSuggestionMenuPosition.caret(
          caretRect: anchorRect,
          gap: widget.gap,
          maxHeight: widget.maxHeight,
        );
      case LdSuggestionAnchor.keyboard:
        return LdSuggestionMenuPosition.aboveKeyboard(
          viewInsets: MediaQuery.of(context).viewInsets,
          padding: widget.keyboardPadding,
          maxHeight: widget.maxHeight,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final anchorRect = widget.anchorRectListenable.value;
    if (anchorRect == null) return const SizedBox.shrink();

    final position = _resolvePosition(context, anchorRect);

    return Stack(
      fit: StackFit.expand,
      children: [
        FadeTransition(
          opacity: _fadeAnimation,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: ModalBarrier(
                  dismissible: true,
                  onDismiss: _onBarrierTapped,
                  color: Colors.transparent,
                ),
              ),
              position.position(
                FocusScope(
                  node: widget.suggestionsFocusNode,
                  child: widget.builder(context),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
