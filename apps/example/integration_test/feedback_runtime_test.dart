import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:liquid/components/interaction/conversation.dart';
import 'package:liquid_feedback/liquid_feedback.dart';
import 'package:liquid_feedback/testing.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_ai/liquid_flutter_ai.dart';
import 'package:material_ui/material_ui.dart';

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
    () => !LdFeedbackRuntimeProbe.isEngineInitialized || LdFeedbackRuntimeProbe.activeVoiceCount == 0,
    reason: 'active voices to drain',
  );
}

void _setLifecycle(WidgetTester tester, AppLifecycleState state) {
  // ignore: invalid_use_of_protected_member
  tester.binding.handleAppLifecycleStateChanged(state);
}

void _ensureForeground(WidgetTester tester) {
  final state = WidgetsBinding.instance.lifecycleState;
  switch (state) {
    case AppLifecycleState.resumed:
      return;
    case AppLifecycleState.paused:
      _setLifecycle(tester, AppLifecycleState.hidden);
      _setLifecycle(tester, AppLifecycleState.inactive);
      _setLifecycle(tester, AppLifecycleState.resumed);
    case AppLifecycleState.hidden:
      _setLifecycle(tester, AppLifecycleState.inactive);
      _setLifecycle(tester, AppLifecycleState.resumed);
    case AppLifecycleState.inactive:
      _setLifecycle(tester, AppLifecycleState.resumed);
    case AppLifecycleState.detached:
      _setLifecycle(tester, AppLifecycleState.resumed);
    case null:
      // A null previous state accepts any first lifecycle state.
      _setLifecycle(tester, AppLifecycleState.resumed);
  }
}

Future<LdFeedbackMixerCapture> _startCapture() async {
  final capture = LdFeedbackMixerCapture()..start();
  await _waitFor(
    () => LdFeedbackRuntimeProbe.isMixerCaptureRunning,
    timeout: const Duration(seconds: 5),
    reason: 'mixer capture stream to start',
  );
  // Allow the native capture pipeline to settle, then discard pre-action
  // silence/tail chunks so short cues cannot race capture startup.
  await Future<void>.delayed(const Duration(milliseconds: 120));
  capture.chunks.clear();
  return capture;
}

Future<void> _waitForBusyTurn(
  WidgetTester tester,
  LdComposeBarController compose,
  LdConversationController conversation,
) async {
  final stopwatch = Stopwatch()..start();
  while (!compose.isBusy || !conversation.isTurnActive) {
    if (stopwatch.elapsed > const Duration(seconds: 10)) {
      fail('Timed out waiting for a busy turn');
    }
    await Future<void>.delayed(const Duration(milliseconds: 25));
    await tester.pump();
  }
  await tester.pump();
}

Future<void> _expectSound(WidgetTester tester, Future<void> Function() action, {required String label}) async {
  await _waitForSilence();
  _ensureForeground(tester);
  final capture = await _startCapture();
  try {
    _ensureForeground(tester);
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
  final capture = await _startCapture();
  try {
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
    _ensureForeground(tester);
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

    // Wait for the process-wide SoLoud engine and the controller's eager
    // asset preload to be ready before exercising cues.
    await _waitFor(
      () => LdFeedbackRuntimeProbe.isEngineInitialized,
      timeout: const Duration(seconds: 15),
      reason: 'SoLoud engine initialization',
    );
    try {
      await feedback.preloadComplete.timeout(const Duration(seconds: 20));
    } on TimeoutException {
      fail('Timed out waiting for sound asset preload');
    }
    _ensureForeground(tester);

    final taskPanel = tester.widget<LdAgentTaskPanel>(find.byType(LdAgentTaskPanel));
    final conversation = tester.widget<LdConversation>(find.byType(LdConversation));
    final composeBar = tester.widget<LdComposeBar>(find.byType(LdComposeBar));
    final tasks = taskPanel.controller;
    final conversationController = conversation.controller;
    final compose = composeBar.controller;
    final events = <LdConversationEvent>[];
    final eventsSub = conversationController.events.listen(events.add);
    addTearDown(eventsSub.cancel);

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

    // Busy Stop: the cancel cue plays once and the turn ends as cancelled.
    events.clear();
    compose.text = 'busy stop prompt';
    compose.send();
    await _waitForBusyTurn(tester, compose, conversationController);
    expect(find.byKey(const ValueKey('ld-compose-stop')), findsOneWidget);
    await _expectSound(tester, () async {
      compose.requestStop();
    }, label: 'busy stop cancel cue');
    expect(conversationController.isTurnActive, isFalse);
    final busyStopFinishes = events.whereType<LdTurnFinished>().toList();
    expect(busyStopFinishes, hasLength(1));
    expect(busyStopFinishes.single.cancelled, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 300));

    // Busy Send now: interrupts silently (no cancel or turn-finished cue).
    events.clear();
    compose.text = 'busy send-now prompt';
    compose.send();
    await _waitForBusyTurn(tester, compose, conversationController);
    expect(compose.isBusy, isTrue);
    compose.text = 'send now while busy';
    await _expectSilence(tester, () async {
      compose.send(LdSendIntent.sendNow);
    }, label: 'busy send now');
    final busySendNowFinishes = events.whereType<LdTurnFinished>().toList();
    expect(busySendNowFinishes, hasLength(1));
    expect(busySendNowFinishes.single.cancelled, isTrue);
    // Stop the simulated reply started by send now, then drain pending work.
    compose.requestStop();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await _waitForSilence();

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
    _setLifecycle(tester, AppLifecycleState.inactive);
    _setLifecycle(tester, AppLifecycleState.hidden);
    _setLifecycle(tester, AppLifecycleState.paused);
    await _expectSilence(tester, () async {
      tasks.setTasks(const [
        LdAgentTask(id: 'runtime-task-1', label: 'Search', status: LdAgentTaskStatus.done),
        LdAgentTask(id: 'runtime-task-2', label: 'Muted task', status: LdAgentTaskStatus.inProgress),
        LdAgentTask(id: 'runtime-task-3', label: 'Unmuted task', status: LdAgentTaskStatus.inProgress),
        LdAgentTask(id: 'runtime-task-4', label: 'Background task', status: LdAgentTaskStatus.inProgress),
      ]);
    }, label: 'task add while backgrounded');

    // Resuming does not replay the dropped cue, but a new cue plays.
    _setLifecycle(tester, AppLifecycleState.hidden);
    _setLifecycle(tester, AppLifecycleState.inactive);
    _setLifecycle(tester, AppLifecycleState.resumed);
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
