// ignore_for_file: use_build_context_synchronously

import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:provider/provider.dart';

/// Refreshes the enclosing [LdListController] when the effective filter or
/// sort query changes, and once on mount when the initial query is active.
///
/// Inactive filter/sort definitions and active filters with empty serialized
/// values do not trigger a refresh because they do not constrain fetches.
///
/// Refreshes wait for any in-flight controller work to finish so a filter or
/// sort change is not dropped. Changes that arrive while waiting or refreshing
/// are coalesced into the next refresh. If filters and sort change together,
/// the coalesced refresh uses [LdFetchReason.filter]; both reasons reset the
/// list to offset 0.
///
/// Must be mounted below [LdMonkeySortAndFilterState] and an
/// [LdListController] so that fetch parameters and refreshes use the updated
/// state.
class LdMonkeyListFilterAdapter<T extends Identifiable<IdType>, IdType> extends StatefulWidget {
  final Widget child;

  const LdMonkeyListFilterAdapter({
    super.key,
    required this.child,
  });

  @override
  State<LdMonkeyListFilterAdapter<T, IdType>> createState() => _LdMonkeyListFilterAdapterState<T, IdType>();
}

class _LdMonkeyListFilterAdapterState<T extends Identifiable<IdType>, IdType>
    extends State<LdMonkeyListFilterAdapter<T, IdType>> {
  Set<LdFilterOption<T, IdType>>? _lastActiveFilters;
  List<LdSortOption<T, IdType>>? _lastActiveSorts;
  bool _filterRefreshPending = false;
  bool _sortRefreshPending = false;
  bool _refreshScheduled = false;
  bool _refreshing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final state = context.read<LdMonkeySortAndFilterState<T, IdType>?>();
    if (state == null) {
      return;
    }

    final activeFilters = state.filters.where((filter) => filter.isOn && filter.serialize().isNotEmpty).toSet();
    final activeSorts = state.activeSortOptions;
    final previousFilters = _lastActiveFilters;
    final previousSorts = _lastActiveSorts;
    _lastActiveFilters = activeFilters;
    _lastActiveSorts = activeSorts;

    if (previousFilters == null) {
      // Apply initial active query once the tree is mounted.
      if (activeFilters.isNotEmpty) {
        _filterRefreshPending = true;
      }
      if (activeSorts.isNotEmpty) {
        _sortRefreshPending = true;
      }
    } else {
      if (!previousFilters.equals(activeFilters)) {
        _filterRefreshPending = true;
      }
      if (!previousSorts!.equals(activeSorts)) {
        _sortRefreshPending = true;
      }
    }

    if (_filterRefreshPending || _sortRefreshPending) {
      _scheduleRefresh();
    }
  }

  void _scheduleRefresh() {
    if (_refreshScheduled || _refreshing) {
      return;
    }
    _refreshScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshScheduled = false;
      _drainRefreshes();
    });
  }

  Future<void> _drainRefreshes() async {
    if (!mounted || _refreshing) {
      return;
    }
    _refreshing = true;
    try {
      while (mounted && (_filterRefreshPending || _sortRefreshPending)) {
        final repository = LdListController.maybeOf<T, IdType>(context);
        if (repository == null) {
          _filterRefreshPending = false;
          _sortRefreshPending = false;
          return;
        }

        if (repository.refreshInProgress) {
          await repository.waitForRefreshIdle();
          continue;
        }

        final filtersChanged = _filterRefreshPending;
        _filterRefreshPending = false;
        _sortRefreshPending = false;

        try {
          await repository.refreshList(
            context: context,
            // Both reasons reset the view to offset 0; filter takes precedence.
            reason: filtersChanged ? LdFetchReason.filter : LdFetchReason.sort,
          );
        } catch (error, stackTrace) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stackTrace,
              library: 'liquid_flutter',
              context: ErrorDescription(
                'while refreshing the list after a filter or sort change',
              ),
            ),
          );
        }
      }
    } finally {
      _refreshing = false;
      if (mounted && (_filterRefreshPending || _sortRefreshPending)) {
        _scheduleRefresh();
      }
    }
  }

  @override
  void dispose() {
    _filterRefreshPending = false;
    _sortRefreshPending = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<LdMonkeySortAndFilterState<T, IdType>?>();
    return widget.child;
  }
}
