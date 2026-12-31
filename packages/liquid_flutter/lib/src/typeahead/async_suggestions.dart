import 'dart:async';

import 'package:flutter/foundation.dart';

import 'suggestion.dart';

/// Snapshot of an async Suggestion request.
class LdTypeaheadAsyncSuggestionState {
  const LdTypeaheadAsyncSuggestionState({
    this.suggestions = const [],
    this.groups = const [],
    this.isLoading = false,
    this.error,
  });

  /// Suggestions from the most recent successful response.
  ///
  /// Kept while a newer request is debouncing or revalidating.
  final List<LdTypeaheadSuggestion> suggestions;

  /// Suggestion Groups from the most recent successful Trigger response.
  ///
  /// Kept while a newer request is debouncing or revalidating. Empty for flat
  /// Suggestion sources.
  final List<LdTypeaheadSuggestionGroup> groups;

  /// Whether a request is pending (debouncing or awaiting its source).
  final bool isLoading;

  /// The most recent failure, or null when the last request succeeded.
  final Object? error;

  /// Whether the most recent request failed.
  bool get hasError => error != null;

  static const empty = LdTypeaheadAsyncSuggestionState();
}

class _AsyncSuggestionsResult {
  const _AsyncSuggestionsResult({
    required this.suggestions,
    this.groups = const [],
  });

  final List<LdTypeaheadSuggestion> suggestions;
  final List<LdTypeaheadSuggestionGroup> groups;
}

/// Internal async Suggestion state controller with `LdSubmit`-like semantics.
///
/// Requests are debounced (~200 ms by default), stale completions are ignored
/// by a generation counter, the previous Suggestions stay visible while
/// revalidating, and failures keep the stale list while exposing an inline
/// error that can be retried.
class LdTypeaheadAsyncSuggestionController extends ChangeNotifier {
  LdTypeaheadAsyncSuggestionController({
    this.debounce = const Duration(milliseconds: 200),
  });

  /// Delay before invoking the Suggestion source.
  final Duration debounce;

  LdTypeaheadAsyncSuggestionState _state =
      LdTypeaheadAsyncSuggestionState.empty;

  /// Current async Suggestion state.
  LdTypeaheadAsyncSuggestionState get state => _state;

  Timer? _debounceTimer;
  int _generation = 0;
  bool _disposed = false;
  String? _requestKey;
  String? _requestFragment;
  Object? _source;
  Future<_AsyncSuggestionsResult> Function(String)? _loader;

  /// Key of the active request, or null when cleared.
  String? get requestKey => _requestKey;

  /// Fragment of the active request, or null when cleared.
  String? get requestFragment => _requestFragment;

  /// Whether the active request matches [key] and [fragment].
  bool isActiveFor({required String key, required String fragment}) {
    return _requestKey == key && _requestFragment == fragment;
  }

  /// Requests Suggestions for [fragment] under [key] from [loader].
  ///
  /// Repeating the active key and fragment is a no-op. Changing the key drops
  /// previous Suggestions immediately; changing only the fragment keeps the
  /// stale list visible while the new request debounces and revalidates.
  void request({
    required String key,
    required String fragment,
    required LdTypeaheadAsyncSuggestionSource loader,
  }) {
    _request(
      key: key,
      fragment: fragment,
      source: loader,
      loader: (fragment) async {
        final suggestions = await loader(fragment);
        return _AsyncSuggestionsResult(
          suggestions: List.unmodifiable(suggestions),
        );
      },
    );
  }

  /// Requests grouped Suggestions for [fragment] under [key] from [loader].
  ///
  /// Behaves like [request] but preserves Suggestion Group titles and hints
  /// returned by a Trigger's async source.
  void requestGroups({
    required String key,
    required String fragment,
    required LdTypeaheadAsyncSuggestionGroupSource loader,
  }) {
    _request(
      key: key,
      fragment: fragment,
      source: loader,
      loader: (fragment) async {
        final groups = List<LdTypeaheadSuggestionGroup>.unmodifiable(
          await loader(fragment),
        );
        return _AsyncSuggestionsResult(
          suggestions: List.unmodifiable(_flattenGroups(groups)),
          groups: groups,
        );
      },
    );
  }

  void _request({
    required String key,
    required String fragment,
    required Object source,
    required Future<_AsyncSuggestionsResult> Function(String) loader,
  }) {
    if (_disposed) return;
    if (_requestKey == key && _requestFragment == fragment && _source == source) {
      return;
    }

    final sameKey = _requestKey == key;
    final staleSuggestions = sameKey
        ? _state.suggestions
        : const <LdTypeaheadSuggestion>[];
    final staleGroups = sameKey
        ? _state.groups
        : const <LdTypeaheadSuggestionGroup>[];
    _debounceTimer?.cancel();
    final generation = ++_generation;
    _requestKey = key;
    _requestFragment = fragment;
    _source = source;
    _loader = loader;
    _setState(
      LdTypeaheadAsyncSuggestionState(
        suggestions: staleSuggestions,
        groups: staleGroups,
        isLoading: true,
      ),
    );
    if (debounce <= Duration.zero) {
      _run(generation, fragment, loader);
      return;
    }
    _debounceTimer = Timer(debounce, () {
      if (_disposed || generation != _generation) return;
      _run(generation, fragment, loader);
    });
  }

  Future<void> _run(
    int generation,
    String fragment,
    Future<_AsyncSuggestionsResult> Function(String) loader,
  ) async {
    try {
      final result = await loader(fragment);
      if (_disposed || generation != _generation) return;
      _setState(
        LdTypeaheadAsyncSuggestionState(
          suggestions: result.suggestions,
          groups: result.groups,
          isLoading: false,
        ),
      );
    } catch (error) {
      if (_disposed || generation != _generation) return;
      _setState(
        LdTypeaheadAsyncSuggestionState(
          suggestions: _state.suggestions,
          groups: _state.groups,
          isLoading: false,
          error: error,
        ),
      );
    }
  }

  /// Retries the active request immediately, bypassing the debounce timer.
  void retry() {
    if (_disposed) return;
    final loader = _loader;
    final key = _requestKey;
    final fragment = _requestFragment;
    if (loader == null || key == null || fragment == null) return;
    _debounceTimer?.cancel();
    final generation = ++_generation;
    _setState(
      LdTypeaheadAsyncSuggestionState(
        suggestions: _state.suggestions,
        groups: _state.groups,
        isLoading: true,
      ),
    );
    _run(generation, fragment, loader);
  }

  /// Clears the active request and resets Suggestions, loading, and error.
  void clear() {
    if (_disposed) return;
    if (_requestKey == null &&
        !_state.isLoading &&
        _state.error == null &&
        _state.suggestions.isEmpty &&
        _state.groups.isEmpty) {
      return;
    }
    _debounceTimer?.cancel();
    _generation++;
    _requestKey = null;
    _requestFragment = null;
    _source = null;
    _loader = null;
    _setState(LdTypeaheadAsyncSuggestionState.empty);
  }

  void _setState(LdTypeaheadAsyncSuggestionState next) {
    if (_disposed) return;
    _state = next;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _generation++;
    _loader = null;
    super.dispose();
  }
}

List<LdTypeaheadSuggestion> _flattenGroups(
  Iterable<LdTypeaheadSuggestionGroup> groups,
) {
  return [
    for (final group in groups) ...group.suggestions,
  ];
}
