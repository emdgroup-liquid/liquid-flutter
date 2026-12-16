import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter/src/haptics.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

/// a collection of collapsible items in a group.
class LdAccordion extends StatefulWidget {
  /// Function that is called to build each item in the accordion.
  final Widget Function(BuildContext context, int n) childBuilder;

  /// Function that is called to build each header in the accordion.
  final Widget Function(BuildContext context, int n) headerBuilder;

  /// The number of items in the accordion.
  final int itemCount;

  /// Deprecated: use [openIndex] to control which items are open, together
  /// with [onOpenIndexChanged] if you want to be notified of changes made
  /// through the UI.
  ///
  /// Still works as before as a set-and-forget initial value when
  /// [openIndex] is not provided. This parameter is ignored once
  /// [openIndex] is provided.
  @Deprecated(
    "Use openIndex together with onOpenIndexChanged instead. "
    "This still works as an initial value when openIndex is not provided.",
  )
  final Set<int> initialOpenIndex;

  /// The indexes of the items that should be open.
  ///
  /// When provided, the accordion applies this value whenever it changes
  /// (e.g. on [didUpdateWidget]), while still letting users expand and
  /// collapse items by tapping on them. [onOpenIndexChanged] is only called
  /// for user-driven changes (taps), not when [openIndex] is updated
  /// externally.
  ///
  /// This is not a fully controlled widget: the accordion keeps track of
  /// its own open indexes internally and only re-applies [openIndex] when
  /// the property value differs from the value passed on the previous build,
  /// so you don't have to store every tap in your own state if you don't
  /// care about it. As a consequence, passing the same [openIndex] value
  /// again after the user changed the open items internally does not reset
  /// them; provide a different value or use a new [Key] to remount the
  /// accordion when you need to force a specific state.
  final Set<int>? openIndex;

  /// Called when the user expands or collapses an item by tapping its header.
  ///
  /// Programmatic updates from [openIndex] (or deprecated [initialOpenIndex])
  /// and changes caused by toggling [allowMultipleOpen] do not invoke this
  /// callback.
  final ValueChanged<Set<int>>? onOpenIndexChanged;

  /// The padding to apply to the header.
  final EdgeInsets? headerPadding;

  /// The padding to apply to the child.
  final EdgeInsets? childPadding;

  /// Whether or not multiple items can be open at once.
  final bool allowMultipleOpen;

  /// The duration of the animation.
  final Duration speed;

  /// Whether or not to wrap the active item in a card.
  final bool wrapActiveInCard;

  /// Whether or not to use a flat card.
  final bool flatCard;

  /// Whether or not to shrink the accordion to the content.
  final bool shrinkWrap;

  ///  The size of the accordion.
  final LdSize? size;

  const LdAccordion({
    required this.childBuilder,
    required this.headerBuilder,
    required this.itemCount,
    this.allowMultipleOpen = false,
    this.childPadding,
    this.size,
    this.headerPadding,
    // ignore: deprecated_member_use_from_same_package
    this.initialOpenIndex = const {},
    this.openIndex,
    this.onOpenIndexChanged,
    this.wrapActiveInCard = false,
    this.flatCard = true,
    this.speed = const Duration(milliseconds: 300),
    this.shrinkWrap = true,
    super.key,
  });

  factory LdAccordion.single(
      {Key? key,
      EdgeInsets? headerPadding,
      EdgeInsets? childPadding,
      LdSize? size,
      bool wrapActiveInCard = false,
      bool flatCard = true,
      bool allowMultipleOpen = false,
      required Widget child,
      required Widget header,
      @Deprecated(
        "Use openIndex instead. This still works as an initial value when openIndex is not provided.",
      )
      bool initialOpen = false,
      Set<int>? openIndex,
      ValueChanged<Set<int>>? onOpenIndexChanged}) {
    return LdAccordion(
      childBuilder: (context, n) => child,
      itemCount: 1,
      headerBuilder: (context, n) => header,
      key: key,
      headerPadding: headerPadding,
      childPadding: childPadding,
      size: size,
      wrapActiveInCard: wrapActiveInCard,
      flatCard: flatCard,
      allowMultipleOpen: allowMultipleOpen,
      // ignore: deprecated_member_use_from_same_package
      initialOpenIndex: initialOpen ? {0} : const {},
      openIndex: openIndex,
      onOpenIndexChanged: onOpenIndexChanged,
    );
  }

  /// Creates an accordion from a list of [LdAccordionItem]s.
  factory LdAccordion.fromList(
    List<LdAccordionItem> items, {
    Key? key,
    bool wrapActiveInCard = false,
    bool flatCard = true,
    bool allowMultipleOpen = false,
    LdSize? size,
    @Deprecated(
      "Use openIndex together with onOpenIndexChanged instead. "
      "This still works as an initial value when openIndex is not provided.",
    )
    Set<int> initialOpenIndex = const {},
    Set<int>? openIndex,
    ValueChanged<Set<int>>? onOpenIndexChanged,
  }) {
    return LdAccordion(
        childBuilder: (context, n) => items[n].child,
        itemCount: items.length,
        headerBuilder: (context, n) => items[n].header,
        size: size,
        wrapActiveInCard: wrapActiveInCard,
        flatCard: flatCard,
        allowMultipleOpen: allowMultipleOpen,
        // ignore: deprecated_member_use_from_same_package
        initialOpenIndex: initialOpenIndex,
        openIndex: openIndex,
        onOpenIndexChanged: onOpenIndexChanged,
        key: key);
  }

  @override
  State<LdAccordion> createState() => _LdAccordionState();
}

/// item of an accordion used in utility constructor [LdAccordion.fromList].
class LdAccordionItem {
  final Widget child;
  final Widget header;
  LdAccordionItem({required this.child, required this.header});
}

class _LdAccordionChild extends StatelessWidget {
  final Widget child;
  final Widget header;
  final bool wrapActiveInCard;
  final Duration speed;

  final EdgeInsets headerPadding;
  final EdgeInsets childPadding;
  final Function() onPressed;
  final LdSize size;
  final bool collapsed;
  final bool disableElevation;
  const _LdAccordionChild(
      {required this.collapsed,
      required this.child,
      required this.wrapActiveInCard,
      required this.disableElevation,
      required this.onPressed,
      required this.headerPadding,
      required this.childPadding,
      required this.speed,
      required this.header,
      required this.size});

  @override
  Widget build(BuildContext context) {
    var theme = LdTheme.of(context, listen: true);
    var color = context.isSurface ? theme.background : theme.surface;

    bool hasShadow = !collapsed && wrapActiveInCard && !disableElevation;

    return AnimatedContainer(
      duration: speed,
      margin: EdgeInsets.symmetric(
        vertical: wrapActiveInCard ? 4 : 0,
      ),
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        color: !collapsed ? color : null,
        borderRadius: wrapActiveInCard ? theme.radius(size) : null,
        border: Border.all(
          color: wrapActiveInCard && !collapsed ? theme.border : Colors.transparent,
          width: theme.borderWidth,
          strokeAlign: BorderSide.strokeAlignOutside,
        ),
        boxShadow: hasShadow ? [ldShadowDefault] : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LdTouchableSurface(
              onPressed: onPressed,
              active: !collapsed,
              builder: (contxt, status, _) {
                final colorBundle = neutralGhostColor(theme, status);
                return Container(
                  padding: headerPadding,
                  decoration: BoxDecoration(
                    color: colorBundle.surface,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: DefaultTextStyle(
                          style: ldBuildTextStyle(
                            theme,
                            LdTextType.label,
                            size,
                            color: colorBundle.text,
                          ),
                          maxLines: 1,
                          child: header,
                        ),
                      ),
                      AnimatedRotation(
                        duration: const Duration(milliseconds: 150),
                        turns: !collapsed ? 0.25 : 0,
                        child: Icon(
                          LucideIcons.chevronRight,
                          size: theme.labelSize(size),
                          color: colorBundle.icon,
                        ),
                      ),
                    ],
                  ),
                );
              }),
          LdCollapse(
            collapsed: collapsed,
            child: Container(
              color: color,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const LdDivider(),
                  Provider.value(
                    value: LdSurfaceInfo(isSurface: !context.isSurface),
                    child: Padding(
                      padding: childPadding,
                      child: child,
                    ),
                  ),
                ],
              ),
            ),
          )
        ],
      ),
    );
  }
}

class _LdAccordionState extends State<LdAccordion> {
  Set<int> openIndex = {};

  @override
  Widget build(BuildContext context) {
    var theme = LdTheme.of(context, listen: true);

    var headerPadding = widget.headerPadding ?? theme.pad(size: widget.size ?? LdSize.m);
    var childPadding = widget.childPadding ?? theme.pad(size: widget.size ?? LdSize.m);

    return FocusTraversalGroup(
      child: ListView.separated(
        padding: EdgeInsets.zero,
        shrinkWrap: widget.shrinkWrap,
        physics: widget.shrinkWrap ? const NeverScrollableScrollPhysics() : null,
        itemCount: widget.itemCount,
        separatorBuilder: (context, n) => !widget.wrapActiveInCard ? const LdDivider() : const SizedBox.shrink(),
        itemBuilder: (context, n) => _LdAccordionChild(
          collapsed: !openIndex.contains(n),
          wrapActiveInCard: widget.wrapActiveInCard,
          disableElevation: widget.flatCard,
          size: widget.size ?? LdSize.m,
          headerPadding: headerPadding,
          speed: widget.speed,
          childPadding: childPadding,
          onPressed: () => _onTap(n),
          header: widget.headerBuilder(context, n),
          child: widget.childBuilder(context, n),
        ),
      ),
    );
  }

  @override
  void didUpdateWidget(covariant LdAccordion oldWidget) {
    super.didUpdateWidget(oldWidget);

    var next = Set<int>.from(openIndex);

    if (widget.openIndex != null) {
      // Controlled: only re-apply the provided set when it actually changed
      // from the last build, so we don't stomp on taps the caller hasn't
      // echoed back into openIndex (see [_onTap]) just because it rebuilt
      // for some unrelated reason.
      if (!setEquals(widget.openIndex, oldWidget.openIndex)) {
        next = Set<int>.from(widget.openIndex!);
      }
      // ignore: deprecated_member_use_from_same_package
    } else if (!setEquals(widget.initialOpenIndex, oldWidget.initialOpenIndex)) {
      // Deprecated path: initialOpenIndex is only re-applied when openIndex
      // isn't provided, preserving the old set-and-forget behavior unless
      // the caller keeps changing it.
      // ignore: deprecated_member_use_from_same_package
      next = Set<int>.from(widget.initialOpenIndex);
    }

    // If allowMultiple is false and several items are open, close all but
    // the last. For the deprecated initialOpenIndex path, preserve the
    // historical behavior of only enforcing this when allowMultipleOpen
    // itself changes.
    final allowMultipleChanged = widget.allowMultipleOpen != oldWidget.allowMultipleOpen;
    final enforceSingleOpen = !widget.allowMultipleOpen && (widget.openIndex != null || allowMultipleChanged);
    if (enforceSingleOpen && next.length > 1) {
      next = {next.last};
    }

    // Never notify from didUpdateWidget: this runs during the build phase,
    // and invoking a parent callback that calls setState would throw.
    // Callbacks are reserved for user-driven changes in [_onTap].
    _applyOpenIndex(next, notify: false);
  }

  @override
  void initState() {
    super.initState();
    // ignore: deprecated_member_use_from_same_package
    openIndex = Set<int>.from(widget.openIndex ?? widget.initialOpenIndex);
  }

  void _applyOpenIndex(Set<int> next, {bool notify = true}) {
    if (setEquals(openIndex, next)) {
      return;
    }
    setState(() {
      openIndex = next;
    });
    if (notify) {
      widget.onOpenIndexChanged?.call(Set<int>.from(openIndex));
    }
  }

  void _onTap(int n) {
    LdHaptics.vibrate(HapticsType.selection);
    if (openIndex.contains(n)) {
      _applyOpenIndex(Set<int>.from(openIndex)..remove(n));
      return;
    }
    _applyOpenIndex(widget.allowMultipleOpen ? (Set<int>.from(openIndex)..add(n)) : {n});
  }
}
