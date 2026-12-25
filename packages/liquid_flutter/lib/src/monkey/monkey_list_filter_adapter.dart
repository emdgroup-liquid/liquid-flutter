// ignore_for_file: use_build_context_synchronously

import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:provider/provider.dart';

/// Refreshes the enclosing [LdListController] when the active filter or sort
/// state changes.
///
/// Must be mounted below [LdMonkeySortAndFilterState] so that fetch parameters
/// resolved from this widget's context see the updated state.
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
  LdMonkeySortAndFilterState<T, IdType>? _lastSortAndFilterState;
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

    final previous = _lastSortAndFilterState;
    _lastSortAndFilterState = state;

    if (previous == null) {
      // Apply initial active filters/sort options once the tree is mounted.
      if (state.activeFilters.isNotEmpty) {
        _filterRefreshPending = true;
      }
      if (state.activeSortOptions.isNotEmpty) {
        _sortRefreshPending = true;
      }
    } else {
      if (!previous.filters.equals(state.filters)) {
        _filterRefreshPending = true;
      }
      if (!previous.sortOptions.equals(state.sortOptions)) {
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
        final filtersChanged = _filterRefreshPending;
        _filterRefreshPending = false;
        _sortRefreshPending = false;

        final repository = context.read<LdListController<T, IdType>>();
        await repository.refreshList(
          context: context,
          reason: filtersChanged ? LdFetchReason.filter : LdFetchReason.sort,
        );
      }
    } finally {
      _refreshing = false;
      if (mounted && (_filterRefreshPending || _sortRefreshPending)) {
        _scheduleRefresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    context.watch<LdMonkeySortAndFilterState<T, IdType>?>();
    return widget.child;
  }
}
