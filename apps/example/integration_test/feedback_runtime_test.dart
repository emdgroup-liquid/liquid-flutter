import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:liquid/components/interaction/conversation.dart';
import 'package:liquid_feedback/liquid_feedback.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/liquid_flutter_ai.dart';
import 'package:material_ui/material_ui.dart';

/// Captures the real SoLoud master mixer output and reports whether any
/// non-silent PCM sample was rendered.
class _MixerCapture {
  final List<Uint8List> chunks = [];
  StreamSubscription<Uint8List>? _sub;

  void start() {
    chunks.clear();
    _sub = SoLoud.instance.startMixerOutputStream(chunkPCMFrames: 2048).listen(chunks.add);
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    if (SoLoud.instance.isMixerOutputStreamRunning) {
      SoLoud.instance.stopMixerOutputStream();
    }
  }

  bool get hasSignal {
    for (final chunk in chunks) {
      if (chunk.length < 4) {
        continue;
      }
      final data = ByteData.sublistView(chunk);
      for (var offset = 0; offset + 3 < chunk.length; offset += 4) {
        final sample = data.getFloat32(offset, Endian.little);
        if (sample.abs() > 1e-4) {
          return true;
        }
      }
    }
    return false;
  }
}

Future<void> _waitFor(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 10),
  required String reason,
}) async {
  final stopwatch = Stopwatch()..start();
  while (!condition()) {
    if (stopwatch.elapsed > timeout) {
      fail('Timed out after $timeout waiting for $reason');
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

Future<void> _waitForSilence() async {
  await _waitFor(
    () => !SoLoud.instance.isInitialized || SoLoud.instance.getActiveVoiceCount() == 0,
    reason: 'active voices to drain',
  );
}

Future<void> _expectSound(WidgetTester tester, Future<void> Function() action, {required String label}) async {
  await _waitForSilence();
  final capture = _MixerCapture()..start();
  try {
    await Future<void>.delayed(const Duration(milliseconds: 60));
    await action();
    await tester.pump();
    await _waitFor(
      () => capture.hasSignal,
      timeout: const Duration(seconds: 12),
      reason: '$label to render non-silent PCM through SoLoud',
    );
  } finally {
    await capture.stop();
  }
}

Future<void> _expectSilence(
  WidgetTester tester,
  Future<void> Function() action, {
  required String label,
  Duration window = const Duration(milliseconds: 450),
}) async {
  await _waitForSilence();
  final capture = _MixerCapture()..start();
  try {
    // Discard any tail from previously playing sounds before the action.
    await Future<void>.delayed(const Duration(milliseconds: 120));
    capture.chunks.clear();
    await action();
    await tester.pump();
    await Future<void>.delayed(window);
    expect(capture.hasSignal, isFalse, reason: '$label must not render audio through SoLoud');
  } finally {
    await capture.stop();
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('real SoLoud playback: demo cues play, send-now/toggles/background stay silent', (tester) async {
    final feedback = LdFeedbackController();
    addTearDown(feedback.dispose);

    await tester.pumpWidget(
      LdThemeProvider(
        theme: LdTheme(),
        child: MaterialApp(
          localizationsDelegates: liquidLocalizationsDelegates,
          supportedLocales: LiquidLocalizations.supportedLocales,
          home: ConversationDemo(feedbackController: feedback),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Wait for the process-wide SoLoud engine to initialise; the first
    // cue then awaits the controller's in-flight asset preload.
    await _waitFor(
      () => SoLoud.instance.isInitialized,
      timeout: const Duration(seconds: 15),
      reason: 'SoLoud engine initialization',
    );

    final taskPanel = tester.widget<LdAgentTaskPanel>(find.byType(LdAgentTaskPanel));
    final conversation = tester.widget<LdConversation>(find.byType(LdConversation));
    final composeBar = tester.widget<LdComposeBar>(find.byType(LdComposeBar));
    final tasks = taskPanel.controller;
    final conversationController = conversation.controller;
    final compose = composeBar.controller;

    // First cue also covers eager preload completion.
    await _expectSound(tester, () async {
      tasks.setTasks(const [LdAgentTask(id: 'runtime-task-1', label: 'Search', status: LdAgentTaskStatus.inProgress)]);
    }, label: 'task add tap cue');
    await _expectSound(tester, () async {
      tasks.setTasks(const [LdAgentTask(id: 'runtime-task-1', label: 'Search', status: LdAgentTaskStatus.done)]);
    }, label: 'task done tap cue');
    await _expectSound(tester, () async {
      conversationController.appendItem(const LdApprovalItem(id: 'runtime-approval', title: 'Allow?'));
    }, label: 'pending approval thump cue');
    await _expectSound(tester, () async {
      conversationController.beginTurn();
      conversationController.finishTurn();
    }, label: 'turn finished thump cue');
    await _expectSound(tester, () async {
      compose.requestStop();
    }, label: 'compose stop cancel cue');

    // Send now is silent (only the host message path runs; no cue).
    compose.text = 'send now silently';
    await _expectSilence(tester, () async {
      compose.send(LdSendIntent.sendNow);
    }, label: 'send now');
    // Stop the simulated reply started by send now, then drain pending work.
    compose.requestStop();
    await Future<void>.delayed(const Duration(milliseconds: 300));

    // Sounds toggle off -> task cue is silent; on again -> cue plays.
    feedback.soundsEnabled = false;
    await _expectSilence(tester, () async {
      tasks.setTasks(const [
        LdAgentTask(id: 'runtime-task-1', label: 'Search', status: LdAgentTaskStatus.done),
        LdAgentTask(id: 'runtime-task-2', label: 'Muted task', status: LdAgentTaskStatus.inProgress),
      ]);
    }, label: 'task add with sounds disabled');
    feedback.soundsEnabled = true;
    await _expectSound(tester, () async {
      tasks.setTasks(const [
        LdAgentTask(id: 'runtime-task-1', label: 'Search', status: LdAgentTaskStatus.done),
        LdAgentTask(id: 'runtime-task-2', label: 'Muted task', status: LdAgentTaskStatus.inProgress),
        LdAgentTask(id: 'runtime-task-3', label: 'Unmuted task', status: LdAgentTaskStatus.inProgress),
      ]);
    }, label: 'task add with sounds re-enabled');

    // Background app lifecycle drops cues without queuing. Use the
    // platform lifecycle transition sequence so lifecycle listeners accept it.
    void setLifecycle(AppLifecycleState state) {
      // ignore: invalid_use_of_protected_member
      tester.binding.handleAppLifecycleStateChanged(state);
    }

    setLifecycle(AppLifecycleState.inactive);
    setLifecycle(AppLifecycleState.hidden);
    setLifecycle(AppLifecycleState.paused);
    await _expectSilence(tester, () async {
      tasks.setTasks(const [
        LdAgentTask(id: 'runtime-task-1', label: 'Search', status: LdAgentTaskStatus.done),
        LdAgentTask(id: 'runtime-task-2', label: 'Muted task', status: LdAgentTaskStatus.inProgress),
        LdAgentTask(id: 'runtime-task-3', label: 'Unmuted task', status: LdAgentTaskStatus.inProgress),
        LdAgentTask(id: 'runtime-task-4', label: 'Background task', status: LdAgentTaskStatus.inProgress),
      ]);
    }, label: 'task add while backgrounded');

    // Resuming does not replay the dropped cue, but a new cue plays.
    setLifecycle(AppLifecycleState.hidden);
    setLifecycle(AppLifecycleState.inactive);
    setLifecycle(AppLifecycleState.resumed);
    await Future<void>.delayed(const Duration(milliseconds: 150));
    await _expectSilence(
      tester,
      () async {},
      label: 'resume replay of dropped background cue',
      window: const Duration(milliseconds: 250),
    );
    await _expectSound(tester, () async {
      tasks.setTasks(const [
        LdAgentTask(id: 'runtime-task-1', label: 'Search', status: LdAgentTaskStatus.done),
        LdAgentTask(id: 'runtime-task-2', label: 'Muted task', status: LdAgentTaskStatus.inProgress),
        LdAgentTask(id: 'runtime-task-3', label: 'Unmuted task', status: LdAgentTaskStatus.inProgress),
        LdAgentTask(id: 'runtime-task-4', label: 'Background task', status: LdAgentTaskStatus.inProgress),
        LdAgentTask(id: 'runtime-task-5', label: 'Foreground again', status: LdAgentTaskStatus.inProgress),
      ]);
    }, label: 'task add after returning to foreground');

    // Ensure cleanup leaves no active voices/timers behind.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
