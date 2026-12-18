/// Returns whether changing [before] to [after] might change list membership or
/// sort order for views that use this filter or sort option.
///
/// Used for cache invalidation and paginator layout decisions. Bias toward `true`
/// — false negatives cause visible glitches.
typedef LdAffectedByUpdate<T> = bool Function(T? before, T? after);

/// Evaluates [predicate], defaulting to `true` when unset (conservative).
bool evaluateAffectedByUpdate<T>(
  LdAffectedByUpdate<T>? predicate,
  T? before,
  T? after,
) {
  return predicate?.call(before, after) ?? true;
}
