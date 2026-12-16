import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

/// Marks whether the conversation piece currently being built was inserted
/// after the transcript was first shown.
///
/// [LdConversation] wraps each row in this scope. Items present on the first
/// non-empty build (history, restored sessions, seed content) report `false`,
/// while pieces appended by a running turn report `true` for their first
/// frame. Bubbles use it to play their entrance animation only for genuinely
/// new content instead of every time a row mounts — for example when a long
/// transcript is scrolled and rows are rebuilt.
class LdConversationEntrance extends InheritedWidget {
  final bool isNew;

  const LdConversationEntrance({
    super.key,
    required this.isNew,
    required super.child,
  });

  /// Whether the enclosing conversation piece is newly inserted.
  ///
  /// Defaults to `false` when there is no [LdConversation] ancestor.
  static bool isNewOf(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<LdConversationEntrance>()
            ?.isNew ??
        false;
  }

  @override
  bool updateShouldNotify(LdConversationEntrance oldWidget) =>
      oldWidget.isNew != isNew;
}

/// Fade / slide / size-open entrance for conversation rows (agent pieces).
///
/// Opt-in, like [LdSendFlyTarget]: wrap newly inserted items so seed content
/// does not animate on first paint. Respects [ldDisableAnimations]. The
/// default [LdConversation] bubbles gate their own reveals through
/// [LdConversationEntrance]; use this wrapper for custom rows.
class LdConversationAppear extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final Curve curve;

  /// When false, [child] is shown immediately (useful while ids are tracked).
  final bool animate;

  final VoidCallback? onCompleted;

  const LdConversationAppear({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 360),
    this.curve = Curves.easeOutCubic,
    this.animate = true,
    this.onCompleted,
  });

  @override
  State<LdConversationAppear> createState() => _LdConversationAppearState();
}

class _LdConversationAppearState extends State<LdConversationAppear>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _animation;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    _animation = CurvedAnimation(
      parent: _controller,
      curve: widget.curve,
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.12),
      end: Offset.zero,
    ).animate(_animation);

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onCompleted?.call();
      }
    });

    if (!widget.animate || ldDisableAnimations) {
      _controller.value = 1;
      return;
    }

    _controller.forward();
  }

  @override
  void didUpdateWidget(covariant LdConversationAppear oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate && !widget.animate && _controller.value < 1) {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.animate || ldDisableAnimations) {
      return widget.child;
    }

    // Reverse lists grow from the compose edge (bottom). Keep left-aligned —
    // bottomCenter was sliding content from the horizontal center as it grew.
    return SizeTransition(
      sizeFactor: _animation,
      alignment: Alignment.bottomLeft,
      child: FadeTransition(
        opacity: _animation,
        child: SlideTransition(
          position: _slide,
          child: SizedBox(
            width: double.infinity,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
