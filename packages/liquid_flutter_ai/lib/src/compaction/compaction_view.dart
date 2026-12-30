import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/src/compaction/compaction_press.dart';
import 'package:liquid_flutter_ai/src/compaction/compaction_shared.dart';
import 'package:liquid_flutter_ai/src/models/conversation_item.dart';
import 'package:material_ui/material_ui.dart';

/// Plays the conversation compaction animation: the conversation [items] fall
/// into the press, get compacted, and drain as liquid into a summary card.
///
/// The modal/listener follows [stream], whose emitted lists carry an
/// [LdCompactionSummaryItem] with the summary-so-far in `content` and a
/// `complete` flag. The animation completes once both the choreography and the
/// stream's completed summary have arrived; [onCompleted] is called once.
/// If the stream emits an error or closes without a summary marked
/// `complete: true`, [onFailed] is called instead.
///
/// Use [showLdCompaction] to present this inside a standard Liquid modal.
class LdCompactionView extends StatefulWidget {
  const LdCompactionView({
    super.key,
    required this.stream,
    this.items = const [],
    this.onCompleted,
    this.onFailed,
  });

  /// Stream of conversation snapshots. The latest [LdCompactionSummaryItem]
  /// in each emission supplies the summary text and completion flag. When
  /// [items] is empty, the non-summary items from the first emission are used
  /// as the pieces being compacted.
  final Stream<List<LdConversationItem>> stream;

  /// Conversation pieces to compact. Optional when the stream emits them.
  final List<LdConversationItem> items;

  /// Called once the choreography and the summary stream have both finished.
  final VoidCallback? onCompleted;

  /// Called once when the stream fails or closes without a completed summary.
  final VoidCallback? onFailed;

  @override
  State<LdCompactionView> createState() => _LdCompactionViewState();
}

class _LdCompactionViewState extends State<LdCompactionView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _elapsed = ValueNotifier(0);
  StreamSubscription<List<LdConversationItem>>? _subscription;
  late List<LdConversationItem> _items;
  late bool _itemsCaptured;
  LdCompactionSummaryItem? _summary;
  var _streamDone = false;
  var _streamFailed = false;
  double? _completedAt;
  var _finishScheduled = false;

  @override
  void initState() {
    super.initState();
    _items = List.of(widget.items);
    _itemsCaptured = widget.items.isNotEmpty;
    _ticker = createTicker(_onTick)..start();
    _subscription = widget.stream.listen(
      _onData,
      onError: (Object error, StackTrace stackTrace) {
        if (!mounted || _streamDone) {
          return;
        }
        _streamFailed = true;
        _subscription?.cancel();
        _onStreamDone();
      },
      onDone: _onStreamDone,
    );
  }

  void _onData(List<LdConversationItem> items) {
    if (!mounted || _streamDone) return;
    LdCompactionSummaryItem? summary;
    for (final item in items) {
      if (item is LdCompactionSummaryItem) {
        summary = item;
      }
    }
    final derived = _itemsCaptured
        ? const <LdConversationItem>[]
        : items.where((item) => item is! LdCompactionSummaryItem).toList();
    setState(() {
      if (derived.isNotEmpty) {
        _items = derived;
        _itemsCaptured = true;
      }
      if (summary != null) {
        _summary = summary;
      }
    });
    if (summary?.complete == true) {
      _onStreamDone();
    }
  }

  void _onStreamDone() {
    if (_streamDone) return;
    _streamDone = true;
    _completedAt = _elapsed.value;
    _maybeFinish(_elapsed.value);
  }

  void _onTick(Duration elapsed) {
    final seconds = elapsed.inMicroseconds / 1000000.0;
    _elapsed.value = seconds;
    _maybeFinish(seconds);
  }

  void _maybeFinish(double seconds) {
    if (!mounted || _finishScheduled || !_streamDone) return;
    final choreographyEnd =
        kCompactionAnimSeconds + kCompactionChoreographyHoldSeconds;
    final completedAt = _completedAt ?? 0;
    final closeAt = math.max(
      choreographyEnd,
      completedAt + kCompactionCompleteHoldSeconds,
    );
    final ready = ldDisableAnimations || seconds >= closeAt;
    if (!ready) return;
    _finishScheduled = true;
    _ticker.stop();
    final succeeded = !_streamFailed && _summary?.complete == true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (succeeded) {
        widget.onCompleted?.call();
      } else {
        widget.onFailed?.call();
      }
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _ticker.dispose();
    _elapsed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = LdTheme.of(context, listen: true);

    return AspectRatio(
      aspectRatio: kCompactionModalAspectRatio,
      child: ColoredBox(
        color: theme.surface,
        child: ValueListenableBuilder<double>(
          valueListenable: _elapsed,
          builder: (context, elapsed, _) {
            final t = ldDisableAnimations
                ? 1.0
                : (elapsed / kCompactionAnimSeconds).clamp(0.0, 1.0);
            return ShaderMask(
              // Fade the whole illustration softly into the modal surface
              // at the top and bottom edges instead of hard-clipping it.
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) {
                final h = bounds.height;
                if (h <= 1) {
                  return const LinearGradient(
                    colors: [Colors.white, Colors.white],
                  ).createShader(bounds);
                }
                final top = (46.0 / h).clamp(0.0, 0.4);
                final bottom = (28.0 / h).clamp(0.0, 0.4);
                return LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: const [
                    Colors.transparent,
                    Colors.white,
                    Colors.white,
                    Colors.transparent,
                  ],
                  stops: [0, top, 1 - bottom, 1],
                ).createShader(bounds);
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment.center,
                        radius: 0.85,
                        colors: [
                          theme.primaryColor.withValues(
                            alpha: theme.isDark ? 0.10 : 0.06,
                          ),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: CompactionStageCanvas(
                        child: CompactionPress(
                          t: t,
                          time: elapsed,
                          items: _items,
                          summary: _summary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
