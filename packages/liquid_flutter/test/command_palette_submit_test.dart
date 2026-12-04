import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

LdSubmitCommand<T> _configCommand<T>(
  String id, {
  required Future<T> Function(LdCommandInvocation? invocation) action,
  LdCommandDisposition resultDisposition = LdCommandDisposition.dismiss,
  bool allowResubmit = true,
  bool allowCancel = false,
  LdRetryConfig? retryConfig,
}) {
  return LdSubmitCommand<T>(
    id: id,
    title: Text(id),
    resultDisposition: resultDisposition,
    config: LdSubmitConfig<T, LdCommandInvocation>(
      action: action,
      withHaptics: false,
      allowResubmit: allowResubmit,
      allowCancel: allowCancel,
      retryConfig: retryConfig,
    ),
  );
}

LdCommandScope _scopeWith(String id, List<LdCommandItem> items) {
  return LdCommandScope(
    id: id,
    title: id,
    groups: [
      LdCommandGroup(id: '$id-group', title: id, items: items),
    ],
  );
}

void main() {
  group('LdSubmitCommand model', () {
    test('defaults resultDisposition to dismiss', () {
      final command = LdSubmitCommand<int>(
        id: 'submit',
        title: const Text('Submit'),
        config: LdSubmitConfig<int, LdCommandInvocation>(
          action: (_) async => 1,
        ),
      );

      expect(command.resultDisposition, LdCommandDisposition.dismiss);
      expect(command.resultBuilder, isNull);
    });

    test('requires exactly one of config or controller', () {
      expect(
        () => LdSubmitCommand<int>(id: 'submit', title: const Text('Submit')),
        throwsAssertionError,
      );

      final controller = LdSubmitController<dynamic, dynamic>(
        config: LdSubmitConfig<dynamic, dynamic>(action: (_) async => 1),
      );
      addTearDown(controller.dispose);

      expect(
        () => LdSubmitCommand<int>(
          id: 'submit',
          title: const Text('Submit'),
          config: LdSubmitConfig<int, LdCommandInvocation>(
            action: (_) async => 1,
          ),
          controller: controller,
        ),
        throwsAssertionError,
      );
    });

    test('rejects configs that auto trigger', () {
      expect(
        () => LdSubmitCommand<int>(
          id: 'submit',
          title: const Text('Submit'),
          config: LdSubmitConfig<int, LdCommandInvocation>(
            autoTrigger: true,
            action: (_) async => 1,
          ),
        ),
        throwsAssertionError,
      );
    });

    test('requires resultBuilder to use stayOpen', () {
      Widget buildResult(
        BuildContext context,
        int result,
        LdSubmitController<int, LdCommandInvocation> controller,
      ) =>
          Text('$result');

      expect(
        () => LdSubmitCommand<int>(
          id: 'submit',
          title: const Text('Submit'),
          resultBuilder: buildResult,
          config: LdSubmitConfig<int, LdCommandInvocation>(
            action: (_) async => 1,
          ),
        ),
        throwsAssertionError,
      );

      final command = LdSubmitCommand<int>(
        id: 'submit',
        title: const Text('Submit'),
        resultDisposition: LdCommandDisposition.stayOpen,
        resultBuilder: buildResult,
        config: LdSubmitConfig<int, LdCommandInvocation>(
          action: (_) async => 1,
        ),
      );
      expect(command.resultBuilder, same(buildResult));
    });
  });

  group('submit controller ownership', () {
    test('creates palette-owned controllers lazily once per command id', () {
      final palette = LdCommandPaletteController();
      addTearDown(palette.dispose);
      final command = _configCommand<int>('submit', action: (_) async => 1);
      final other = _configCommand<int>('other', action: (_) async => 2);

      expect(palette.submitControllerForId('submit'), isNull);

      final controller = palette.submitControllerFor(command);
      expect(controller, isNotNull);
      expect(palette.submitControllerFor(command), same(controller));
      expect(palette.submitControllerForId('submit'), same(controller));

      final otherController = palette.submitControllerFor(other);
      expect(otherController, isNot(same(controller)));
    });

    test('does not reinitialize a palette-owned controller on lookup', () async {
      final palette = LdCommandPaletteController();
      addTearDown(palette.dispose);
      final command = _configCommand<int>('submit', action: (_) async => 1);

      final controller = palette.submitControllerFor(command);
      final states = <LdSubmitState<dynamic>>[];
      final subscription = controller.stateStream.listen(states.add);
      addTearDown(subscription.cancel);

      // init() emits the current state once; repeated lookups must not emit
      // another initialization state.
      expect(palette.submitControllerFor(command), same(controller));
      expect(palette.submitControllerForId('submit'), same(controller));
      await Future<void>.delayed(Duration.zero);

      expect(states, isEmpty);
    });

    test('observes a supplied controller without owning it', () {
      final palette = LdCommandPaletteController();
      final supplied = LdSubmitController<dynamic, dynamic>(
        config: LdSubmitConfig<dynamic, dynamic>(
          withHaptics: false,
          action: (_) async => 'external',
        ),
      );
      final command = LdSubmitCommand<String>(
        id: 'external',
        title: const Text('External'),
        controller: supplied,
      );

      expect(palette.submitControllerFor(command), same(supplied));
      expect(palette.submitControllerForId('external'), same(supplied));

      palette.dispose();

      expect(supplied.disposed, isFalse);
      supplied.dispose();
    });

    test('disposes palette-owned controllers with the palette', () {
      final palette = LdCommandPaletteController();
      final command = _configCommand<int>('submit', action: (_) async => 1);
      final controller = palette.submitControllerFor(command);

      expect(controller.disposed, isFalse);
      palette.dispose();
      expect(controller.disposed, isTrue);
    });
  });

  group('submit activation', () {
    test('dismisses on the result edge and returns the result as value', () async {
      final completer = Completer<int>();
      final palette = LdCommandPaletteController();
      addTearDown(palette.dispose);
      final command = _configCommand<int>('submit', action: (_) => completer.future);
      palette.registerScope(_scopeWith('root', [command]), depth: 1);
      palette.open();

      final activation = palette.activate(command);
      final submit = palette.submitControllerForId('submit')!;
      expect(submit.state.type, LdSubmitStateType.loading);
      expect(submit.canTrigger, isFalse);
      expect(palette.isOpen, isTrue);

      completer.complete(42);
      await activation;

      expect(palette.isOpen, isFalse);
      expect(palette.selection?.command.id, 'submit');
      expect(palette.selection?.value, 42);
      expect(palette.selection?.path.map((item) => item.id), ['submit']);
      expect(palette.selection?.scopeIds, ['root']);
    });

    test('stayOpen keeps the palette open and exposes one result edge', () async {
      final completer = Completer<int>();
      final palette = LdCommandPaletteController();
      addTearDown(palette.dispose);
      final command = _configCommand<int>(
        'submit',
        action: (_) => completer.future,
        resultDisposition: LdCommandDisposition.stayOpen,
      );
      palette.registerScope(_scopeWith('root', [command]), depth: 1);
      palette.open();

      final activation = palette.activate(command);
      completer.complete(7);
      await activation;

      expect(palette.isOpen, isTrue);
      expect(palette.selection, isNull);
      expect(palette.submitResultEpoch('submit'), 1);

      final submit = palette.submitControllerForId('submit')!;
      expect(submit.state.type, LdSubmitStateType.result);
      expect(submit.state.result, 7);

      // Later notifications must not re-apply the result edge.
      submit.disabled = true;
      expect(palette.submitResultEpoch('submit'), 1);
      expect(palette.isOpen, isTrue);
      expect(palette.selection, isNull);
    });

    test('does not apply a disposition for a result observed after the edge', () async {
      final supplied = LdSubmitController<int, String>(
        config: LdSubmitConfig<int, String>(
          withHaptics: false,
          action: (_) async => 1,
        ),
      );
      addTearDown(supplied.dispose);
      await supplied.trigger();
      expect(supplied.state.type, LdSubmitStateType.result);

      final palette = LdCommandPaletteController();
      addTearDown(palette.dispose);
      final command = LdSubmitCommand<int>(
        id: 'external',
        title: const Text('External'),
        controller: supplied,
      );
      palette.registerScope(_scopeWith('root', [command]), depth: 1);
      palette.open();

      expect(palette.submitControllerFor(command), same(supplied));
      supplied.disabled = true;

      expect(palette.submitResultEpoch('external'), 0);
      expect(palette.isOpen, isTrue);
      expect(palette.selection, isNull);
    });

    test('failure keeps the palette open and preserves retry state', () async {
      final first = Completer<int>();
      final second = Completer<int>();
      var attempts = 0;
      final palette = LdCommandPaletteController();
      addTearDown(palette.dispose);
      final command = _configCommand<int>(
        'submit',
        action: (_) {
          attempts++;
          return attempts == 1 ? first.future : second.future;
        },
        retryConfig: const LdRetryConfig(maxAttempts: 2),
      );
      palette.registerScope(_scopeWith('root', [command]), depth: 1);
      palette.open();

      final activation = palette.activate(command);
      first.completeError(Exception('boom'));
      await activation;

      final submit = palette.submitControllerForId('submit')!;
      expect(palette.isOpen, isTrue);
      expect(palette.selection, isNull);
      expect(submit.state.type, LdSubmitStateType.error);
      expect(submit.state.error, isA<LdException>());
      expect(submit.retryController.state.canRetry, isTrue);

      submit.retryController.retry();
      expect(submit.state.type, LdSubmitStateType.loading);

      second.complete(5);
      await Future<void>.delayed(Duration.zero);

      expect(submit.state.type, LdSubmitStateType.result);
      expect(submit.state.result, 5);
      expect(palette.isOpen, isFalse);
      expect(palette.selection?.value, 5);
      expect(palette.submitResultEpoch('submit'), 1);
    });

    test('cancel returns to idle without applying a disposition', () async {
      final completer = Completer<int>();
      var cancelCalls = 0;
      final palette = LdCommandPaletteController();
      addTearDown(palette.dispose);
      final command = LdSubmitCommand<int>(
        id: 'submit',
        title: const Text('Submit'),
        config: LdSubmitConfig<int, LdCommandInvocation>(
          withHaptics: false,
          allowCancel: true,
          onCanceled: () => cancelCalls++,
          action: (_) => completer.future,
        ),
      );
      palette.registerScope(_scopeWith('root', [command]), depth: 1);
      palette.open();

      final activation = palette.activate(command);
      final submit = palette.submitControllerForId('submit')!;
      expect(submit.canCancel, isTrue);

      await submit.cancel();
      expect(cancelCalls, 1);
      expect(submit.state.type, LdSubmitStateType.idle);

      completer.complete(9);
      await activation;

      expect(submit.state.type, LdSubmitStateType.idle);
      expect(palette.isOpen, isTrue);
      expect(palette.selection, isNull);
      expect(palette.submitResultEpoch('submit'), 0);
    });

    test('honors allowResubmit and canTrigger after success', () async {
      var runs = 0;
      final palette = LdCommandPaletteController();
      addTearDown(palette.dispose);
      final command = _configCommand<int>(
        'submit',
        action: (_) async {
          runs++;
          return runs;
        },
        resultDisposition: LdCommandDisposition.stayOpen,
        allowResubmit: false,
      );
      palette.registerScope(_scopeWith('root', [command]), depth: 1);
      palette.open();

      await palette.activate(command);
      final submit = palette.submitControllerForId('submit')!;
      expect(runs, 1);
      expect(submit.state.type, LdSubmitStateType.result);
      expect(submit.canTrigger, isFalse);

      await palette.activate(command);
      expect(runs, 1);
      expect(palette.submitResultEpoch('submit'), 1);
    });

    test('allows another run and result edge when allowResubmit is true', () async {
      var runs = 0;
      final palette = LdCommandPaletteController();
      addTearDown(palette.dispose);
      final command = _configCommand<int>(
        'submit',
        action: (_) async {
          runs++;
          return runs;
        },
        resultDisposition: LdCommandDisposition.stayOpen,
      );
      palette.registerScope(_scopeWith('root', [command]), depth: 1);
      palette.open();

      await palette.activate(command);
      final submit = palette.submitControllerForId('submit')!;
      expect(runs, 1);
      expect(submit.canTrigger, isTrue);

      await palette.activate(command);
      expect(runs, 2);
      expect(submit.state.result, 2);
      expect(palette.submitResultEpoch('submit'), 2);
    });

    test('applies the disposition when the command completes in another tier', () async {
      final completer = Completer<int>();
      final palette = LdCommandPaletteController();
      addTearDown(palette.dispose);
      final command = _configCommand<int>('submit', action: (_) => completer.future);
      final parent = LdCommand(
        id: 'parent',
        title: const Text('Parent'),
        children: [
          LdCommand(id: 'child', title: const Text('Child')),
        ],
      );
      palette.registerScope(_scopeWith('root', [command, parent]), depth: 1);
      palette.open();

      final activation = palette.activate(command);
      palette.activate(parent);
      expect(palette.currentTier?.id, 'parent');

      completer.complete(3);
      await activation;

      expect(palette.isOpen, isFalse);
      expect(palette.selection?.command.id, 'submit');
      expect(palette.selection?.path.map((item) => item.id), ['submit']);
      expect(palette.selection?.value, 3);
    });
  });

  group('submit arguments', () {
    test('sets the invocation argument only for palette-owned controllers', () async {
      final completer = Completer<int>();
      LdCommandInvocation? received;
      final palette = LdCommandPaletteController();
      addTearDown(palette.dispose);
      final command = _configCommand<int>(
        'submit',
        action: (invocation) {
          received = invocation;
          return completer.future;
        },
      );
      palette.registerScope(_scopeWith('root', [command]), depth: 1);
      palette.open();
      palette.setQuery('query');
      palette.selectedIds = {'a', 'b'};

      final activation = palette.activate(command);
      expect(received, isNotNull);
      expect(received!.command.id, 'submit');
      expect(received!.query, 'query');
      expect(received!.selectedIds, {'a', 'b'});

      completer.complete(1);
      await activation;
    });

    test('leaves a supplied controller argument untouched', () async {
      final completer = Completer<String>();
      final arg = ValueNotifier<dynamic>('external-arg');
      addTearDown(arg.dispose);
      Object? received;
      final supplied = LdSubmitController<dynamic, dynamic>(
        config: LdSubmitConfig<dynamic, dynamic>(
          withHaptics: false,
          action: (value) {
            received = value;
            return completer.future;
          },
        ),
        arg: arg,
      );
      addTearDown(supplied.dispose);

      final palette = LdCommandPaletteController();
      addTearDown(palette.dispose);
      final command = LdSubmitCommand<String>(
        id: 'external',
        title: const Text('External'),
        controller: supplied,
      );
      palette.registerScope(_scopeWith('root', [command]), depth: 1);
      palette.open();
      palette.setQuery('query');

      final activation = palette.activate(command);
      expect(received, 'external-arg');
      expect(arg.value, 'external-arg');
      expect(supplied.arg, same(arg));

      completer.complete('done');
      await activation;
    });
  });
}
