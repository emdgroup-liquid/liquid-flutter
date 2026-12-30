import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter/src/typeahead/async_suggestions.dart';

const _open = LdTypeaheadSuggestion(title: 'Open');
const _closed = LdTypeaheadSuggestion(title: 'Closed');
const _recovered = LdTypeaheadSuggestion(title: 'Recovered');

void main() {
  group('LdTypeaheadAsyncSuggestionController', () {
    test('debounces requests for ~200 ms and collapses rapid fragments', () {
      fakeAsync((async) {
        final controller = LdTypeaheadAsyncSuggestionController();
        final calls = <String>[];
        Future<List<LdTypeaheadSuggestion>> load(String fragment) async {
          calls.add(fragment);
          return [_open];
        }

        controller.request(key: 'values:state', fragment: 'o', loader: load);
        async.elapse(const Duration(milliseconds: 100));
        expect(calls, isEmpty);
        expect(controller.state.isLoading, isTrue);

        controller.request(key: 'values:state', fragment: 'op', loader: load);
        async.elapse(const Duration(milliseconds: 199));
        expect(calls, isEmpty);

        async.elapse(const Duration(milliseconds: 1));
        expect(calls, ['op']);
        async.flushMicrotasks();

        expect(controller.state.isLoading, isFalse);
        expect(controller.state.suggestions.map((s) => s.title), ['Open']);
        controller.dispose();
      });
    });

    test('keeps stale suggestions while revalidating and ignores stale completions', () {
      fakeAsync((async) {
        final controller = LdTypeaheadAsyncSuggestionController(
          debounce: Duration.zero,
        );
        final completers = <String, Completer<List<LdTypeaheadSuggestion>>>{};
        Future<List<LdTypeaheadSuggestion>> load(String fragment) {
          final completer = Completer<List<LdTypeaheadSuggestion>>();
          completers[fragment] = completer;
          return completer.future;
        }

        controller.request(key: 'values:label', fragment: 'a', loader: load);
        async.flushMicrotasks();
        expect(controller.state.isLoading, isTrue);
        completers['a']!.complete([_open]);
        async.flushMicrotasks();
        expect(controller.state.suggestions.map((s) => s.title), ['Open']);
        expect(controller.state.isLoading, isFalse);

        controller.request(key: 'values:label', fragment: 'b', loader: load);
        async.flushMicrotasks();
        expect(controller.state.isLoading, isTrue);
        expect(controller.state.suggestions.map((s) => s.title), ['Open']);

        controller.request(key: 'values:label', fragment: 'c', loader: load);
        async.flushMicrotasks();
        completers['b']!.complete([_closed]);
        async.flushMicrotasks();
        expect(controller.state.suggestions.map((s) => s.title), ['Open']);
        expect(controller.state.isLoading, isTrue);

        completers['c']!.complete([_closed]);
        async.flushMicrotasks();
        expect(controller.state.suggestions.map((s) => s.title), ['Closed']);
        expect(controller.state.isLoading, isFalse);
        controller.dispose();
      });
    });

    test('clears stale suggestions when the request key changes', () {
      fakeAsync((async) {
        final controller = LdTypeaheadAsyncSuggestionController(
          debounce: Duration.zero,
        );
        controller.request(
          key: 'values:state',
          fragment: '',
          loader: (fragment) async => [_open],
        );
        async.flushMicrotasks();
        expect(controller.state.suggestions, hasLength(1));

        controller.request(
          key: 'values:label',
          fragment: '',
          loader: (fragment) async => [],
        );
        async.flushMicrotasks();
        expect(controller.state.suggestions, isEmpty);
        controller.dispose();
      });
    });

    test('keeps stale suggestions on failure and recovers through retry', () {
      fakeAsync((async) {
        final controller = LdTypeaheadAsyncSuggestionController(
          debounce: Duration.zero,
        );
        var attempts = 0;
        Future<List<LdTypeaheadSuggestion>> failFirst(String fragment) async {
          attempts++;
          if (attempts == 1) throw StateError('boom');
          return [_recovered];
        }

        controller.request(
          key: 'values:label',
          fragment: '',
          loader: (fragment) async => [_open],
        );
        async.flushMicrotasks();

        controller.request(
          key: 'values:label',
          fragment: 're',
          loader: failFirst,
        );
        async.flushMicrotasks();
        expect(controller.state.hasError, isTrue);
        expect(controller.state.isLoading, isFalse);
        expect(controller.state.error, isA<StateError>());
        expect(controller.state.suggestions.map((s) => s.title), ['Open']);

        controller.retry();
        async.flushMicrotasks();
        expect(attempts, 2);
        expect(controller.state.hasError, isFalse);
        expect(controller.state.isLoading, isFalse);
        expect(controller.state.suggestions.map((s) => s.title), ['Recovered']);
        controller.dispose();
      });
    });

    test('requestGroups preserves grouped suggestions and stale groups while revalidating', () {
      fakeAsync((async) {
        final controller = LdTypeaheadAsyncSuggestionController(
          debounce: Duration.zero,
        );
        final completers =
            <String, Completer<List<LdTypeaheadSuggestionGroup>>>{};
        Future<List<LdTypeaheadSuggestionGroup>> load(String fragment) {
          final completer = Completer<List<LdTypeaheadSuggestionGroup>>();
          completers[fragment] = completer;
          return completer.future;
        }

        controller.requestGroups(
          key: 'trigger:@',
          fragment: 'a',
          loader: load,
        );
        async.flushMicrotasks();
        expect(controller.state.isLoading, isTrue);
        completers['a']!.complete(const [
          LdTypeaheadSuggestionGroup(
            title: 'People',
            hint: 'Tagging teammates...',
            suggestions: [_open],
          ),
        ]);
        async.flushMicrotasks();
        expect(controller.state.groups.single.title, 'People');
        expect(controller.state.groups.single.hint, 'Tagging teammates...');
        expect(controller.state.suggestions.map((s) => s.title), ['Open']);

        controller.requestGroups(
          key: 'trigger:@',
          fragment: 'ab',
          loader: load,
        );
        async.flushMicrotasks();
        expect(controller.state.isLoading, isTrue);
        expect(controller.state.groups.single.title, 'People');
        expect(controller.state.suggestions.map((s) => s.title), ['Open']);

        completers['ab']!.complete(const [
          LdTypeaheadSuggestionGroup(
            title: 'People',
            suggestions: [_closed],
          ),
        ]);
        async.flushMicrotasks();
        expect(controller.state.isLoading, isFalse);
        expect(controller.state.groups.single.suggestions.single.title, 'Closed');
        controller.dispose();
      });
    });

    test('clear resets state and ignores in-flight completions', () {
      fakeAsync((async) {
        final controller = LdTypeaheadAsyncSuggestionController(
          debounce: Duration.zero,
        );
        final completer = Completer<List<LdTypeaheadSuggestion>>();
        controller.request(
          key: 'values:label',
          fragment: '',
          loader: (fragment) => completer.future,
        );
        async.flushMicrotasks();
        expect(controller.state.isLoading, isTrue);

        controller.clear();
        expect(controller.requestKey, isNull);
        expect(controller.requestFragment, isNull);
        expect(controller.state.isLoading, isFalse);
        expect(controller.state.suggestions, isEmpty);

        completer.complete([_open]);
        async.flushMicrotasks();
        expect(controller.state.suggestions, isEmpty);
        expect(controller.state.hasError, isFalse);
        controller.dispose();
      });
    });
  });
}
