import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/identifiable.dart';
import '../../core/ld_affected_by_update.dart';
import '../../core/ld_sort_option.dart';
import '../filter/ld_filter_option.dart';
import '../monkey_sort_and_filter_state.dart';
import 'ld_list_cache_key.dart';

/// Re-export shim for backwards compatibility.
///
/// [LdAffectedByUpdate] and [evaluateAffectedByUpdate] now live in the neutral
/// core module. Import `package:liquid_flutter/src/core/ld_affected_by_update.dart`
/// for new code.
export '../../core/ld_affected_by_update.dart';

/// Whether an update may change list layout for the active filter/sort query.
bool isLayoutAffectedByUpdate<T extends Identifiable<IdType>, IdType>({
  required BuildContext context,
  required T? before,
  required T? after,
}) {
  final state = context.read<LdMonkeySortAndFilterState<T, IdType>?>();
  if (state == null) {
    return false;
  }

  final activeFilters = state.activeFilters;
  final activeSortOptions = state.activeSortOptions;

  final hasAnyPredicate = state.filters.any((filter) => filter.affectedByUpdate != null) ||
      state.sortOptions.any((sort) => sort.affectedByUpdate != null);

  if (!hasAnyPredicate) {
    return true;
  }

  for (final filter in activeFilters) {
    if (evaluateAffectedByUpdate(filter.affectedByUpdate, before, after)) {
      return true;
    }
  }

  for (final sort in activeSortOptions) {
    if (evaluateAffectedByUpdate(sort.affectedByUpdate, before, after)) {
      return true;
    }
  }

  return false;
}

/// Whether a cached page under [cacheKey] may be stale after an update.
bool isCacheKeyAffectedByUpdate<T extends Identifiable<IdType>, IdType>({
  required String cacheKey,
  required T? before,
  required T? after,
  required Map<String, LdFilterOption<T, IdType>> filtersByName,
  required Map<String, LdSortOption<T, IdType>> sortsByName,
}) {
  for (final part in parseLdListCacheKey(cacheKey)) {
    switch (part.kind) {
      case 'filter':
        final filter = filtersByName[part.name];
        if (filter == null) {
          return true;
        }
        if (evaluateAffectedByUpdate(filter.affectedByUpdate, before, after)) {
          return true;
        }
      case 'sort':
        final sort = sortsByName[part.name];
        if (sort == null) {
          return true;
        }
        if (evaluateAffectedByUpdate(sort.affectedByUpdate, before, after)) {
          return true;
        }
      case 'token':
        break;
    }
  }

  return false;
}
