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

const _items = <LdSelectItem<String>>[
  LdSelectItem(value: 'ascending', child: Text('Ascending')),
  LdSelectItem(value: 'descending', child: Text('Descending')),
];

Future<void> _pickItem(WidgetTester tester, String label) async {
  await tester.tap(find.byType(LdTouchableSurface).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

Future<void> _selectDescending(WidgetTester tester) => _pickItem(tester, 'Descending');

void main() {
  testWidgets('pointer selection emits one changed event with identity and value', (tester) async {
    final emitter = RecordingEmitter();
    String? selected;

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdSelect<String>(
          eventKey: 'sort',
          value: 'ascending',
          items: _items,
          onChanged: (value) => selected = value,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _selectDescending(tester);

    expect(selected, 'descending');
    expect(emitter.events, hasLength(1));
    final event = emitter.events.single;
    expect(event.action, 'changed');
    expect(event.componentType, 'select');
    expect(event.componentId, 'sort');
    expect(event.value, 'descending');
    expect(event.category, 'interaction');
    expect(event.level, LiquidLogLevel.info);
  });

  testWidgets('keyboard selection emits one changed event with the same fields', (tester) async {
    final emitter = RecordingEmitter();
    final focusNode = FocusNode();
    String? selected;

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdSelect<String>(
          eventKey: 'sort',
          focusNode: focusNode,
          value: 'ascending',
          items: _items,
          onChanged: (value) => selected = value,
        ),
      ),
    );
    await tester.pumpAndSettle();

    focusNode.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(selected, 'ascending');
    expect(emitter.events, hasLength(1));
    final event = emitter.events.single;
    expect(event.action, 'changed');
    expect(event.componentType, 'select');
    expect(event.componentId, 'sort');
    expect(event.value, 'ascending');
  });

  testWidgets('disabled selects emit nothing and do not change', (tester) async {
    final emitter = RecordingEmitter();
    var changes = 0;

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdSelect<String>(
          eventKey: 'sort',
          disabled: true,
          value: 'ascending',
          items: _items,
          onChanged: (_) => changes++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(LdTouchableSurface).first);
    await tester.pumpAndSettle();

    expect(changes, 0);
    expect(emitter.events, isEmpty);
  });

  testWidgets('item keys are not mistaken for the component identity', (tester) async {
    final emitter = RecordingEmitter();
    String? selected;

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdSelect<String>(
          value: 'ascending',
          items: const [
            LdSelectItem(value: 'ascending', key: ValueKey('item-ascending'), child: Text('Ascending')),
            LdSelectItem(value: 'descending', key: ValueKey('item-descending'), child: Text('Descending')),
          ],
          onChanged: (value) => selected = value,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _selectDescending(tester);

    expect(selected, 'descending');
    expect(emitter.events, isEmpty);
  });

  testWidgets('a widget key identifies the select instead of the tapped item', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdSelect<String>(
          key: const ValueKey('sort'),
          value: 'ascending',
          items: const [
            LdSelectItem(value: 'ascending', key: ValueKey('item-ascending'), child: Text('Ascending')),
            LdSelectItem(value: 'descending', key: ValueKey('item-descending'), child: Text('Descending')),
          ],
          onChanged: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _selectDescending(tester);

    expect(emitter.events.single.componentId, 'sort');
  });

  testWidgets('an identity scope identifies a select without its own key', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdEventIdentityScope(
          id: 'filters.sort',
          child: LdSelect<String>(
            value: 'ascending',
            items: _items,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _selectDescending(tester);

    expect(emitter.events.single.componentId, 'filters.sort');
  });

  testWidgets('captureValue false emits the event without a value', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdSelect<String>(
          eventKey: 'sort',
          captureValue: false,
          value: 'ascending',
          items: _items,
          onChanged: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _selectDescending(tester);

    expect(emitter.events.single.componentId, 'sort');
    expect(emitter.events.single.value, isNull);
  });

  testWidgets('global captureValues false suppresses the value', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        config: const LdLogConfig(captureValues: false),
        child: LdSelect<String>(
          eventKey: 'sort',
          value: 'ascending',
          items: _items,
          onChanged: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _selectDescending(tester);

    expect(emitter.events.single.value, isNull);
  });

  testWidgets('redaction scope redacts the selected value', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdRedactionScope(
          child: LdSelect<String>(
            eventKey: 'sort',
            value: 'ascending',
            items: _items,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _selectDescending(tester);

    expect(emitter.events.single.value, LiquidLogEntry.redactedValue);
  });

  testWidgets('the configured redactor rewrites the selected value', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        config: const LdLogConfig(redactor: MaskingRedactor()),
        child: const LdSelect<String>(
          eventKey: 'sort',
          value: 'secret-ascending',
          items: [
            LdSelectItem(value: 'secret-ascending', child: Text('Ascending')),
            LdSelectItem(value: 'secret-descending', child: Text('Descending')),
          ],
          onChanged: _ignore,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _selectDescending(tester);

    expect(emitter.events.single.value, '***-descending');
  });

  testWidgets('raw generic values are converted instead of retained', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdSelect<_Code>(
          eventKey: 'sort',
          value: const _Code('ascending'),
          items: const [
            LdSelectItem(value: _Code('ascending'), child: Text('Ascending')),
            LdSelectItem(value: _Code('descending'), child: Text('Descending')),
          ],
          onChanged: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _pickItem(tester, 'Descending');

    expect(emitter.events.single.value, 'code:descending');
    expect(emitter.events.single.value, isA<String>());
  });

  testWidgets('logEvents false opts a select out', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        child: LdSelect<String>(
          eventKey: 'sort',
          logEvents: false,
          value: 'ascending',
          items: _items,
          onChanged: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _selectDescending(tester);

    expect(emitter.events, isEmpty);
  });

  testWidgets('global logEvents false suppresses select events', (tester) async {
    final emitter = RecordingEmitter();

    await tester.pumpWidget(
      _app(
        emitter: emitter,
        config: const LdLogConfig(logEvents: false),
        child: LdSelect<String>(
          eventKey: 'sort',
          value: 'ascending',
          items: _items,
          onChanged: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _selectDescending(tester);

    expect(emitter.events, isEmpty);
  });

  testWidgets('selecting without an event scope does not throw', (tester) async {
    String? selected;

    await tester.pumpWidget(
      LdThemeProvider(
        theme: LdTheme(),
        child: MaterialApp(
          localizationsDelegates: const [LiquidLocalizations.delegate],
          home: Scaffold(
            body: Center(
              child: LdSelect<String>(
                eventKey: 'sort',
                value: 'ascending',
                items: _items,
                onChanged: (value) => selected = value,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _selectDescending(tester);

    expect(tester.takeException(), isNull);
    expect(selected, 'descending');
  });
}

class _Code {
  const _Code(this.code);

  final String code;

  @override
  String toString() => 'code:$code';
}

void _ignore(String _) {}
