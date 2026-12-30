import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

void main() {
  testWidgets('keeps focused descendant across rebuilds', (tester) async {
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    final rebuild = ValueNotifier<int>(0);
    addTearDown(rebuild.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<int>(
            valueListenable: rebuild,
            builder: (context, _, __) => PreventAutoFocus(
              child: TextField(focusNode: focusNode),
            ),
          ),
        ),
      ),
    );

    focusNode.requestFocus();
    await tester.pump();
    expect(focusNode.hasFocus, isTrue);

    rebuild.value++;
    await tester.pump();
    await tester.pump();

    expect(focusNode.hasFocus, isTrue);
  });

  testWidgets('prevents autofocus when the child is replaced', (tester) async {
    final outsideFocus = FocusNode();
    addTearDown(outsideFocus.dispose);
    final autofocus = FocusNode();
    addTearDown(autofocus.dispose);
    final showReplacement = ValueNotifier<bool>(false);
    addTearDown(showReplacement.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              TextField(focusNode: outsideFocus),
              ValueListenableBuilder<bool>(
                valueListenable: showReplacement,
                builder: (context, show, _) => PreventAutoFocus(
                  child: show
                      ? TextField(
                          key: const ValueKey('replacement'),
                          focusNode: autofocus,
                          autofocus: true,
                        )
                      : const SizedBox(key: ValueKey('placeholder')),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    outsideFocus.requestFocus();
    await tester.pump();
    expect(outsideFocus.hasFocus, isTrue);

    showReplacement.value = true;
    await tester.pump();
    await tester.pump();

    expect(autofocus.hasFocus, isFalse);
    expect(outsideFocus.hasFocus, isTrue);
  });

  testWidgets('distinguishes same-type children by key', (tester) async {
    final outsideFocus = FocusNode();
    addTearDown(outsideFocus.dispose);
    final autofocus = FocusNode();
    addTearDown(autofocus.dispose);
    final showReplacement = ValueNotifier<bool>(false);
    addTearDown(showReplacement.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              TextField(focusNode: outsideFocus),
              ValueListenableBuilder<bool>(
                valueListenable: showReplacement,
                builder: (context, show, _) => PreventAutoFocus(
                  child: TextField(
                    key: ValueKey(show ? 'b' : 'a'),
                    focusNode: show ? autofocus : null,
                    autofocus: show,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    outsideFocus.requestFocus();
    await tester.pump();
    expect(outsideFocus.hasFocus, isTrue);

    showReplacement.value = true;
    await tester.pump();
    await tester.pump();

    expect(autofocus.hasFocus, isFalse);
    expect(outsideFocus.hasFocus, isTrue);
  });
}
