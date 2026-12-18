import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

/// Drives [LdPaginator] page fetches from a scrollable's build pass.
///
/// A scrollable calls [requestPageForPosition] while it renders a position that
/// has not been loaded yet (a gap) and [requestPendingRefresh] for items that
/// are waiting for a background refresh. Both forward to
/// [LdPaginator.fetchPageAtOffset], so page-size normalization and the
/// paginator's debounce behavior are preserved.
///
/// Gap requests are collapsed per page until [reset] is called: a single build
/// pass that renders several placeholders of the same page only queues that
/// page once. Call [reset] whenever the paginator data changes so newly exposed
/// gaps can be requested again.
///
/// This helper is independent of [LdList] so any scrollable (for example a data
/// table) can reuse the same gap-fill behavior. Callers own the lifecycle:
/// keep one trigger per paginator and call [reset] whenever the paginator data
/// changes. Changing [LdPaginator.pageSize] clears the request memory
/// automatically.
class LdPaginatorScrollTrigger<T extends Identifiable<IdType>, IdType> {
  LdPaginatorScrollTrigger(this.paginator);

  /// The paginator whose pages are requested.
  final LdPaginator<T, IdType> paginator;

  final Set<int> _requestedPageOffsets = {};

  int? _pageSize;

  /// Requests the page that contains [position] unless that page has already
  /// been requested since the last [reset].
  ///
  /// While a controlled refresh is running ([LdPaginator.isControlledRefresh])
  /// the paginator already replaces affected pages itself and ignores page
  /// requests, so nothing is recorded and `false` is returned.
  ///
  /// Returns `true` when the request was forwarded to the paginator.
  bool requestPageForPosition(BuildContext context, int position) {
    if (paginator.isControlledRefresh) return false;
    if (!_requestedPageOffsets.add(_pageOffsetFor(position))) {
      return false;
    }

    paginator.fetchPageAtOffset(context, position);
    return true;
  }

  /// Requests the page for an item that is awaiting a background refresh.
  ///
  /// Missing gap items are handled by [requestPageForPosition]. While a
  /// controlled refresh is running ([LdPaginator.isControlledRefresh]) the
  /// paginator already replaces the affected pages itself, so this is a no-op.
  ///
  /// Returns `true` when the request was forwarded to the paginator.
  bool requestPendingRefresh(BuildContext context, int position, LdPaginatorItemState state) {
    if (state != LdPaginatorItemState.pendingRefresh || paginator.isControlledRefresh) {
      return false;
    }

    paginator.fetchPageAtOffset(context, position);
    return true;
  }

  /// Clears the request memory so the next build pass can request pages again.
  ///
  /// Call this whenever the paginator data changes.
  void reset() {
    _requestedPageOffsets.clear();
  }

  int _pageOffsetFor(int position) {
    final pageSize = paginator.pageSize;
    if (_pageSize != pageSize) {
      _pageSize = pageSize;
      _requestedPageOffsets.clear();
    }
    return (position ~/ pageSize) * pageSize;
  }
}
