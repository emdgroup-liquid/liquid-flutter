import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_log/liquid_log.dart';
import 'package:material_ui/material_ui.dart';

import 'log_test_utils.dart';

Widget _app({
  required Widget child,
  RecordingEmitter? emitter,
  LdLogConfig config = const LdLogConfig(),
}) {
  return LdThemeProvider(
    theme: LdTheme(),
    child: MaterialApp(
      localizationsDelegates: const [LiquidLocalizations.delegate],
      home: Scaffold(
        body: LdEventScope(
          emitter: emitter,
          config: config,
          child: Center(child: child),
        ),
      ),
    ),
  );
}

const _pies = <LdSelectItem<String>>[
  LdSelectItem(value: 'a', child: Text('Apple pie')),
  LdSelectItem(value: 'b', child: Text('Banana bread')),
  LdSelectItem(value: 'c', child: Text('Cherry tart')),
];

/// Pumps an [LdChoose] that keeps its selection in local state.
Future<List<String>> _pumpChoose(
  WidgetTester tester, {
  required RecordingEmitter? emitter,
  LdLogConfig config = const LdLogConfig(),
  String? eventKey = 'pies',
  bool? logEvents,
  bool? captureValue,
  bool disabled = false,
  bool multiple = false,
  bool wrapInRedactionScope = false,
  Key? widgetKey,
}) async {
  final changes = <String>[];
  Set<String>? value;
  late StateSetter setState;

  Widget choose() {
    final widget = LdChoose.fromSelectItems<String>(
      key: widgetKey,
      eventKey: eventKey,
      logEvents: logEvents,
      captureValue: captureValue,
      label: 'Pie',
      placeholder: const Text('Choose a pie'),
      disabled: disabled,
      multiple: multiple,
      allowEmpty: true,
      value: value,
      items: _pies,
      onChanged: (next) {
        changes.add(next.join(','));
        setState(() => value = next);
      },
      searchText: (item) => item.searchString ?? '',
    );
    return wrapInRedactionScope ? LdRedactionScope(child: widget) : widget;
  }

  await tester.pumpWidget(
    _app(
      emitter: emitter,
      config: config,
      child: StatefulBuilder(
        builder: (context, update) {
          setState = update;
          return choose();
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
  return changes;
}

Future<void> _openPicker(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('ldChoose_trigger')));
  await tester.pumpAndSettle();
}

Future<void> _toggle(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

Future<void> _confirm(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('ldChoose_done')));
  await tester.pumpAndSettle();
}

Iterable<LdInteractionEvent> _eventsOfType(RecordingEmitter emitter, String componentType) {
  return emitter.events.where((event) => event.componentType == componentType);
}

void main() {
  testWidgets('pointer selection emits one changed event with identity and value', (tester) async {
    final emitter = RecordingEmitter();
    final changes = await _pumpChoose(tester, emitter: emitter);

    await _openPicker(tester);
    await _toggle(tester, 'Banana bread');
    await _confirm(tester);

    expect(changes, ['b']);
    final chooseEvents = _eventsOfType(emitter, 'choose').toList();
    expect(chooseEvents, hasLength(1));
    final event = chooseEvents.single;
    expect(event.action, 'changed');
    expect(event.componentId, 'pies');
    expect(event.value, 'b');
    expect(event.category, 'interaction');
    expect(event.level, LiquidLogLevel.info);
    expect(_eventsOfType(emitter, 'listItem'), isEmpty);
    expect(emitter.events.where((event) => event.action == 'selected'), isEmpty);
  });

  testWidgets('multi-select joins ids deterministically and emits once', (tester) async {
    final emitter = RecordingEmitter();
    final changes = await _pumpChoose(tester, emitter: emitter, multiple: true);

    await _openPicker(tester);
    await _toggle(tester, 'Apple pie');
    await _toggle(tester, 'Cherry tart');
    await _confirm(tester);

    expect(changes, ['a,c']);
    final chooseEvents = _eventsOfType(emitter, 'choose').toList();
    expect(chooseEvents, hasLength(1));
    expect(chooseEvents.single.value, 'a,c');
  });

  testWidgets('keyboard activation of the trigger emits the same event', (tester) async {
    final emitter = RecordingEmitter();
    final changes = await _pumpChoose(tester, emitter: emitter);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ldChoose_done')), findsOneWidget);

    await _toggle(tester, 'Banana bread');
    await _confirm(tester);

    expect(changes, ['b']);
    final chooseEvents = _eventsOfType(emitter, 'choose').toList();
    expect(chooseEvents, hasLength(1));
    expect(chooseEvents.single.componentId, 'pies');
    expect(chooseEvents.single.value, 'b');
  });

  testWidgets('disabled chooses emit nothing and do not open the picker', (tester) async {
    final emitter = RecordingEmitter();
    final changes = await _pumpChoose(tester, emitter: emitter, disabled: true);

    await _openPicker(tester);

    expect(find.byKey(const Key('ldChoose_done')), findsNothing);
    expect(changes, isEmpty);
    expect(emitter.events, isEmpty);
  });

  testWidgets('a choose without identity emits nothing but still changes', (tester) async {
    final emitter = RecordingEmitter();
    final changes = await _pumpChoose(tester, emitter: emitter, eventKey: null);

    await _openPicker(tester);
    await _toggle(tester, 'Banana bread');
    await _confirm(tester);

    expect(changes, ['b']);
    expect(_eventsOfType(emitter, 'choose'), isEmpty);
  });

  testWidgets('a widget key identifies the choose', (tester) async {
    final emitter = RecordingEmitter();
    await _pumpChoose(tester, emitter: emitter, eventKey: null, widgetKey: const ValueKey('pies'));

    await _openPicker(tester);
    await _toggle(tester, 'Cherry tart');
    await _confirm(tester);

    expect(_eventsOfType(emitter, 'choose').single.componentId, 'pies');
  });

  testWidgets('captureValue false emits the event without a value', (tester) async {
    final emitter = RecordingEmitter();
    await _pumpChoose(tester, emitter: emitter, captureValue: false);

    await _openPicker(tester);
    await _toggle(tester, 'Banana bread');
    await _confirm(tester);

    expect(_eventsOfType(emitter, 'choose').single.value, isNull);
  });

  testWidgets('global captureValues false suppresses the value', (tester) async {
    final emitter = RecordingEmitter();
    await _pumpChoose(
      tester,
      emitter: emitter,
      config: const LdLogConfig(captureValues: false),
    );

    await _openPicker(tester);
    await _toggle(tester, 'Banana bread');
    await _confirm(tester);

    expect(_eventsOfType(emitter, 'choose').single.value, isNull);
  });

  testWidgets('redaction scope redacts the selected ids', (tester) async {
    final emitter = RecordingEmitter();
    await _pumpChoose(tester, emitter: emitter, wrapInRedactionScope: true);

    await _openPicker(tester);
    await _toggle(tester, 'Banana bread');
    await _confirm(tester);

    expect(_eventsOfType(emitter, 'choose').single.value, LiquidLogEntry.redactedValue);
  });

  testWidgets('the configured redactor rewrites the selected ids', (tester) async {
    final emitter = RecordingEmitter();
    await _pumpChoose(
      tester,
      emitter: emitter,
      config: const LdLogConfig(redactor: MarkerRedactor('log:')),
    );

    await _openPicker(tester);
    await _toggle(tester, 'Banana bread');
    await _confirm(tester);

    expect(_eventsOfType(emitter, 'choose').single.value, 'log:b');
  });

  testWidgets('logEvents false opts a choose out', (tester) async {
    final emitter = RecordingEmitter();
    await _pumpChoose(tester, emitter: emitter, logEvents: false);

    await _openPicker(tester);
    await _toggle(tester, 'Banana bread');
    await _confirm(tester);

    expect(_eventsOfType(emitter, 'choose'), isEmpty);
  });

  testWidgets('global logEvents false suppresses choose events', (tester) async {
    final emitter = RecordingEmitter();
    await _pumpChoose(
      tester,
      emitter: emitter,
      config: const LdLogConfig(logEvents: false),
    );

    await _openPicker(tester);
    await _toggle(tester, 'Banana bread');
    await _confirm(tester);

    expect(emitter.events, isEmpty);
  });

  testWidgets('removing a selected item emits one semantic change', (tester) async {
    final emitter = RecordingEmitter();
    Set<String> value = {'a', 'b'};

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: StatefulBuilder(
          builder: (context, setState) {
            return LdChoose.fromSelectItems<String>(
              eventKey: 'pies',
              label: 'Pies',
              placeholder: const Text('No pies linked'),
              multiple: true,
              allowEmpty: true,
              value: value,
              items: _pies,
              onChanged: (next) => setState(() => value = next),
              searchText: (item) => item.searchString ?? '',
              triggerBuilder: (context, config) => LdChooseLinkedListTrigger(
                config: config,
                addLabel: 'Link a pie',
                removeLabel: 'Unlink',
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.text('Apple pie'), const Offset(-150, 0));
    await tester.pump();
    await tester.pumpAndSettle(const Duration(seconds: 3));

    final chooseEvents = _eventsOfType(emitter, 'choose').toList();
    expect(chooseEvents, hasLength(1));
    expect(chooseEvents.single.value, 'b');
  });

  testWidgets('choosing without an event scope does not throw', (tester) async {
    var changes = 0;

    await tester.pumpWidget(
      LdThemeProvider(
        theme: LdTheme(),
        child: MaterialApp(
          localizationsDelegates: const [LiquidLocalizations.delegate],
          home: Scaffold(
            body: Center(
              child: LdChoose.fromSelectItems<String>(
                eventKey: 'pies',
                label: 'Pie',
                placeholder: const Text('Choose a pie'),
                items: _pies,
                onChanged: (_) => changes++,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _openPicker(tester);
    await _toggle(tester, 'Banana bread');
    await _confirm(tester);

    expect(tester.takeException(), isNull);
    expect(changes, 1);
  });
}
