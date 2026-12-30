import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

void main() {
  test('ldChooseCanConfirmSelection needs a selection unless empty is allowed', () {
    expect(
      ldChooseCanConfirmSelection<String>(selection: {}, allowEmpty: false),
      isFalse,
    );
    expect(
      ldChooseCanConfirmSelection<String>(selection: {'a'}, allowEmpty: false),
      isTrue,
    );
    expect(
      ldChooseCanConfirmSelection<String>(selection: {}, allowEmpty: true),
      isTrue,
    );
  });

  test('ldChooseCanDismissPicker respects allowEmpty', () {
    expect(
      ldChooseCanDismissPicker<String>(initial: {}, allowEmpty: true),
      isTrue,
    );
    expect(
      ldChooseCanDismissPicker<String>(initial: {}, allowEmpty: false),
      isFalse,
    );
    expect(
      ldChooseCanDismissPicker<String>(initial: {'a'}, allowEmpty: false),
      isTrue,
    );
  });

  testWidgets('allowEmpty confirms an empty selection', (tester) async {
    Set<String>? result;

    await tester.pumpWidget(
      LdThemeProvider(
        child: MaterialApp(
          localizationsDelegates: liquidLocalizationsDelegates,
          home: Scaffold(
            body: LdChoose.fromSelectItems<String>(
              label: 'Pie',
              placeholder: const Text('Choose a pie'),
              allowEmpty: true,
              items: const [
                LdSelectItem(value: 'a', child: Text('Apple pie'), searchString: 'Apple pie'),
              ],
              onChanged: (next) => result = next,
              searchText: (item) => item.searchString ?? '',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('ldChoose_trigger')));
    await tester.pumpAndSettle();

    expect(tester.widget<LdAppBarAction>(find.byKey(const Key('ldChoose_done'))).disabled, isFalse);
    expect(find.byKey(const Key('ldChoose_dismiss')), findsOneWidget);

    await tester.tap(find.byKey(const Key('ldChoose_done')));
    await tester.pumpAndSettle();

    expect(result, isEmpty);
  });

  testWidgets('allowEmpty false keeps Done disabled until selection', (tester) async {
    await tester.pumpWidget(
      LdThemeProvider(
        child: MaterialApp(
          localizationsDelegates: liquidLocalizationsDelegates,
          home: Scaffold(
            body: LdChoose.fromSelectItems<String>(
              label: 'Pie',
              placeholder: const Text('Choose a pie'),
              allowEmpty: false,
              items: const [
                LdSelectItem(value: 'a', child: Text('Apple pie'), searchString: 'Apple pie'),
              ],
              onChanged: (_) {},
              searchText: (item) => item.searchString ?? '',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('ldChoose_trigger')));
    await tester.pumpAndSettle();

    final doneButton = tester.widget<LdAppBarAction>(find.byKey(const Key('ldChoose_done')));
    expect(doneButton.disabled, isTrue);

    await tester.tap(find.text('Apple pie'));
    await tester.pumpAndSettle();

    final enabledDoneButton = tester.widget<LdAppBarAction>(find.byKey(const Key('ldChoose_done')));
    expect(enabledDoneButton.disabled, isFalse);
  });

  testWidgets('multi-select clear does not throw and enables Done', (tester) async {
    Set<String>? result;

    await tester.pumpWidget(
      LdThemeProvider(
        child: MaterialApp(
          localizationsDelegates: liquidLocalizationsDelegates,
          home: Scaffold(
            body: LdChoose.fromSelectItems<String>(
              label: 'Pie',
              placeholder: const Text('Choose a pie'),
              multiple: true,
              allowEmpty: true,
              value: {'a', 'b'},
              items: const [
                LdSelectItem(value: 'a', child: Text('Apple pie'), searchString: 'Apple pie'),
                LdSelectItem(value: 'b', child: Text('Banana bread'), searchString: 'Banana bread'),
              ],
              onChanged: (next) => result = next,
              searchText: (item) => item.searchString ?? '',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('ldChoose_trigger')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();

    final doneButton = tester.widget<LdAppBarAction>(find.byKey(const Key('ldChoose_done')));
    expect(doneButton.disabled, isFalse);

    await tester.tap(find.byKey(const Key('ldChoose_done')));
    await tester.pumpAndSettle();

    expect(result, isEmpty);
  });

  testWidgets('multi-select deselect disables Done when selection matches initial', (tester) async {
    await tester.pumpWidget(
      LdThemeProvider(
        child: MaterialApp(
          localizationsDelegates: liquidLocalizationsDelegates,
          home: Scaffold(
            body: LdChoose.fromSelectItems<String>(
              label: 'Pie',
              placeholder: const Text('Choose a pie'),
              multiple: true,
              allowEmpty: false,
              items: const [
                LdSelectItem(value: 'a', child: Text('Apple pie'), searchString: 'Apple pie'),
                LdSelectItem(value: 'b', child: Text('Banana bread'), searchString: 'Banana bread'),
              ],
              onChanged: (_) {},
              searchText: (item) => item.searchString ?? '',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('ldChoose_trigger')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Apple pie'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<LdAppBarAction>(find.byKey(const Key('ldChoose_done'))).disabled,
      isFalse,
    );

    await tester.tap(find.text('Apple pie'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<LdAppBarAction>(find.byKey(const Key('ldChoose_done'))).disabled,
      isTrue,
    );
  });

  testWidgets('shows dismiss button when an existing selection allows dismissal', (tester) async {
    Set<String>? result;

    await tester.pumpWidget(
      LdThemeProvider(
        child: MaterialApp(
          localizationsDelegates: liquidLocalizationsDelegates,
          home: Scaffold(
            body: LdChoose.fromSelectItems<String>(
              label: 'Pie',
              mode: LdChooseMode.modal,
              placeholder: const Text('Choose a pie'),
              allowEmpty: false,
              value: {'a'},
              items: const [
                LdSelectItem(value: 'a', child: Text('Apple pie'), searchString: 'Apple pie'),
                LdSelectItem(value: 'b', child: Text('Banana bread'), searchString: 'Banana bread'),
              ],
              onChanged: (next) => result = next,
              searchText: (item) => item.searchString ?? '',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('ldChoose_trigger')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ldChoose_dismiss')), findsOneWidget);
    expect(
      tester.element(find.byKey(const Key('ldChoose_dismiss'))).findAncestorWidgetOfExactType<LdAppBar>()?.positionMode,
      LdAppBarPositionMode.top,
    );

    await tester.tap(find.byKey(const Key('ldChoose_dismiss')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ldChoose_dismiss')), findsNothing);
    expect(result, isNull);
  });

  testWidgets('does not show dismiss button when dismissal is not allowed', (tester) async {
    await tester.pumpWidget(
      LdThemeProvider(
        child: MaterialApp(
          localizationsDelegates: liquidLocalizationsDelegates,
          home: Scaffold(
            body: LdChoose.fromSelectItems<String>(
              label: 'Pie',
              mode: LdChooseMode.modal,
              placeholder: const Text('Choose a pie'),
              allowEmpty: false,
              items: const [
                LdSelectItem(value: 'a', child: Text('Apple pie'), searchString: 'Apple pie'),
              ],
              onChanged: (_) {},
              searchText: (item) => item.searchString ?? '',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('ldChoose_trigger')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ldChoose_done')), findsOneWidget);
    expect(find.byKey(const Key('ldChoose_dismiss')), findsNothing);
  });

  testWidgets('required modal picker does not dismiss from backdrop tap', (tester) async {
    Set<String>? result;

    await tester.pumpWidget(
      LdThemeProvider(
        child: MaterialApp(
          localizationsDelegates: liquidLocalizationsDelegates,
          home: Scaffold(
            body: LdChoose.fromSelectItems<String>(
              label: 'Pie',
              mode: LdChooseMode.modal,
              placeholder: const Text('Choose a pie'),
              allowEmpty: false,
              items: const [
                LdSelectItem(value: 'a', child: Text('Apple pie'), searchString: 'Apple pie'),
              ],
              onChanged: (next) => result = next,
              searchText: (item) => item.searchString ?? '',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('ldChoose_trigger')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ldChoose_done')), findsOneWidget);

    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('ldChoose_done')), findsOneWidget);
    expect(result, isNull);
  });
}
