import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter/src/monkey/monkey_list_filter_adapter.dart';
import 'package:provider/provider.dart';

/// Provides monkey filter/selection state from [LdEphemeralMonkeyController]
/// without [GoRouter].
class LdEphemeralMonkeyAdapter<T extends Identifiable<IdType>, IdType> extends StatefulWidget {
  const LdEphemeralMonkeyAdapter({
    super.key,
    required this.controller,
    required this.child,
  });

  final LdEphemeralMonkeyController<T, IdType> controller;
  final Widget child;

  @override
  State<LdEphemeralMonkeyAdapter<T, IdType>> createState() => _LdEphemeralMonkeyAdapterState<T, IdType>();
}

class _LdEphemeralMonkeyAdapterState<T extends Identifiable<IdType>, IdType>
    extends State<LdEphemeralMonkeyAdapter<T, IdType>> {
  LdMonkeySortAndFilterState<T, IdType>? _cachedSortAndFilterState;
  LdMonkeySelection<T, IdType>? _cachedMonkeySelection;

  LdMonkeySortAndFilterState<T, IdType> _sortAndFilterState() {
    final next = widget.controller.sortAndFilterState;
    final cached = _cachedSortAndFilterState;
    if (cached != null &&
        cached.filters.equals(next.filters) &&
        cached.sortOptions.equals(next.sortOptions)) {
      return cached;
    }
    return _cachedSortAndFilterState = next;
  }

  LdMonkeySelection<T, IdType> _monkeySelection() {
    final next = widget.controller.monkeySelection;
    final cached = _cachedMonkeySelection;
    if (cached != null &&
        setEquals(cached.selection, next.selection) &&
        setEquals(cached.viewing, next.viewing) &&
        cached.showSelectionControls == next.showSelectionControls) {
      return cached;
    }
    return _cachedMonkeySelection = next;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableProvider<LdEphemeralMonkeyController<T, IdType>>.value(
      value: widget.controller,
      child: Builder(
        builder: (context) {
          context.watch<LdEphemeralMonkeyController<T, IdType>>();

          return MultiProvider(
            providers: [
              Provider<LdMonkeyRouterController<T, IdType>>.value(
                value: widget.controller.controllerDelegate,
              ),
              Provider<LdMonkeySortAndFilterState<T, IdType>>.value(
                value: _sortAndFilterState(),
              ),
              Provider<LdMonkeySelection<T, IdType>>.value(
                value: _monkeySelection(),
              ),
              Provider<LdMonkeyShowingDetail<T, IdType>>.value(value: false),
            ],
            child: LdMonkeyListFilterAdapter<T, IdType>(
              child: widget.child,
            ),
          );
        },
      ),
    );
  }
}
