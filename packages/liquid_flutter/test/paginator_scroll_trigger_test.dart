import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:material_ui/material_ui.dart';

class _Row with Identifiable<int> {
  _Row(this.id);

  @override
  final int id;
}

/// A paginator whose page size can change after construction for tests.
class _ResizablePaginator extends LdPaginator<_Row, int> {
  _ResizablePaginator(this.requestedOffsets)
    : super(
        pageSize: 5,
        debounceTime: Duration.zero,
        fetchListFunction: (parameters) async {
          requestedOffsets.add(parameters.offset);
          return LdListPage<_Row>(
            newItems: [for (var index = 0; index < parameters.pageSize; index++) _Row(index)],
            hasMore: true,
            total: 50,
          );
        },
      );

  final List<int> requestedOffsets;
  int currentPageSize = 5;

  @override
  int get pageSize => currentPageSize;
}

LdPaginator<_Row, int> _createPaginator(List<int> requestedOffsets, {int total = 50}) {
  return LdPaginator<_Row, int>(
    pageSize: 5,
    debounceTime: Duration.zero,
    fetchListFunction: (parameters) async {
      requestedOffsets.add(parameters.offset);
      final end = (parameters.offset + parameters.pageSize).clamp(0, total);
      return LdListPage<_Row>(
        newItems: [for (var index = parameters.offset; index < end; index++) _Row(index)],
        hasMore: end < total,
        total: total,
      );
    },
  );
}

Future<BuildContext> _pumpContext(WidgetTester tester) async {
  late BuildContext context;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (ctx) {
          context = ctx;
          return const SizedBox();
        },
      ),
    ),
  );
  return context;
}

/// A plain scrollable that is not an [LdList]: it renders a placeholder for any
/// position the paginator has not loaded yet and asks the shared trigger to
/// fetch the corresponding page.
class _ScrollHarness extends StatefulWidget {
  const _ScrollHarness({required this.paginator, required this.trigger});

  final LdPaginator<_Row, int> paginator;
  final LdPaginatorScrollTrigger<_Row, int> trigger;

  @override
  State<_ScrollHarness> createState() => _ScrollHarnessState();
}

class _ScrollHarnessState extends State<_ScrollHarness> {
  @override
  void initState() {
    super.initState();
    widget.paginator.addListener(_onPaginatorChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.paginator.refreshList(context: context);
      }
    });
  }

  void _onPaginatorChanged() {
    widget.trigger.reset();
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    widget.paginator.removeListener(_onPaginatorChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: 200,
        height: 200,
        child: ListView.builder(
          scrollCacheExtent: const ScrollCacheExtent.pixels(0),
          itemExtent: 40,
          itemCount: widget.paginator.totalItems,
          itemBuilder: (context, index) {
            if (widget.paginator.getItemAt(index) == null) {
              widget.trigger.requestPageForPosition(context, index);
              return Text('placeholder $index');
            }
            return Text('row $index');
          },
        ),
      ),
    );
  }
}

void main() {
  group('LdPaginatorScrollTrigger', () {
    testWidgets('a non-list scrollable fetches the page for each rendered gap', (tester) async {
      final requestedOffsets = <int>[];
      final paginator = _createPaginator(requestedOffsets);
      final trigger = LdPaginatorScrollTrigger<_Row, int>(paginator);

      await tester.pumpWidget(
        MaterialApp(
          home: _ScrollHarness(paginator: paginator, trigger: trigger),
        ),
      );
      await tester.pumpAndSettle();

      // Only the initial page is loaded; no gaps are visible yet.
      expect(requestedOffsets, equals([0]));
      expect(find.text('row 0'), findsOneWidget);

      // Rows 15-19 are gap placeholders and all belong to the page at 15.
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();

      expect(requestedOffsets, equals([0, 15]));

      // Scrolling further exposes the next gap page.
      await tester.drag(find.byType(ListView), const Offset(0, -200));
      await tester.pumpAndSettle();

      expect(requestedOffsets, equals([0, 15, 20]));
      expect(find.text('row 20'), findsOneWidget);
    });

    testWidgets('collapses requests that map to the same page until reset', (tester) async {
      final requestedOffsets = <int>[];
      final paginator = _createPaginator(requestedOffsets);
      final context = await _pumpContext(tester);
      final trigger = LdPaginatorScrollTrigger<_Row, int>(paginator);

      expect(trigger.requestPageForPosition(context, 7), isTrue);
      expect(trigger.requestPageForPosition(context, 9), isFalse);
      await tester.pumpAndSettle();

      expect(requestedOffsets, equals([5]));

      trigger.reset();
      // Drop a slot of the page so the paginator has an actual gap to fetch.
      paginator.removeItemAtIndex(5);

      expect(trigger.requestPageForPosition(context, 8), isTrue);
      await tester.pumpAndSettle();

      expect(requestedOffsets, equals([5, 5]));
    });

    testWidgets('respects the paginator debounce for page requests', (tester) async {
      final requestedOffsets = <int>[];
      final paginator = LdPaginator<_Row, int>(
        pageSize: 5,
        debounceTime: const Duration(milliseconds: 80),
        fetchListFunction: (parameters) async {
          requestedOffsets.add(parameters.offset);
          return LdListPage<_Row>(newItems: List.generate(5, _Row.new), hasMore: false, total: 5);
        },
      );
      final context = await _pumpContext(tester);
      final trigger = LdPaginatorScrollTrigger<_Row, int>(paginator);

      expect(trigger.requestPageForPosition(context, 7), isTrue);
      await tester.pump(const Duration(milliseconds: 20));
      expect(requestedOffsets, isEmpty, reason: 'the paginator debounces gap requests');

      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(requestedOffsets, [5]);
    });

    testWidgets('does not record page requests made during a controlled refresh', (tester) async {
      final gate = Completer<void>();
      final requestedOffsets = <int>[];
      final paginator = LdPaginator<_Row, int>(
        pageSize: 5,
        debounceTime: Duration.zero,
        initialItems: List.generate(10, _Row.new),
        fetchListFunction: (parameters) async {
          requestedOffsets.add(parameters.offset);
          if (parameters.reason == LdFetchReason.refresh) {
            await gate.future;
          }
          return LdListPage<_Row>(
            newItems: [for (var index = 0; index < 5; index++) _Row(parameters.offset + index)],
            hasMore: parameters.offset + 5 < 10,
            total: 10,
          );
        },
      )..totalItems = 10;
      final context = await _pumpContext(tester);
      final trigger = LdPaginatorScrollTrigger<_Row, int>(paginator);

      final refreshFuture = paginator.refreshList(context: context);
      await tester.pump();
      expect(paginator.isControlledRefresh, isTrue);

      expect(
        trigger.requestPageForPosition(context, 7),
        isFalse,
        reason: 'the paginator would ignore and drop the request during a refresh',
      );

      gate.complete();
      await refreshFuture;
      await tester.pumpAndSettle();
      expect(paginator.isControlledRefresh, isFalse);

      // A dropped request must still be allowed afterwards.
      expect(trigger.requestPageForPosition(context, 7), isTrue);
      await tester.pumpAndSettle();
      expect(requestedOffsets, contains(5));
    });

    testWidgets('clears remembered pages when the page size changes', (tester) async {
      final requestedOffsets = <int>[];
      final paginator = _ResizablePaginator(requestedOffsets);
      final context = await _pumpContext(tester);
      final trigger = LdPaginatorScrollTrigger<_Row, int>(paginator);

      // Position 2 belongs to offset 0 at page size 5.
      expect(trigger.requestPageForPosition(context, 2), isTrue);
      await tester.pumpAndSettle();
      expect(requestedOffsets, [0]);
      expect(trigger.requestPageForPosition(context, 2), isFalse);

      paginator.currentPageSize = 10;
      // The same offset must be allowed again after the page size changed.
      expect(trigger.requestPageForPosition(context, 2), isTrue);
      await tester.pumpAndSettle();
      expect(requestedOffsets, [0, 0]);
    });

    testWidgets('requests pending-refresh pages unless a controlled refresh runs', (tester) async {
      final gate = Completer<void>();
      final requestedOffsets = <int>[];
      final paginator = LdPaginator<_Row, int>(
        pageSize: 5,
        initialItems: List.generate(5, _Row.new),
        fetchListFunction: (parameters) async {
          requestedOffsets.add(parameters.offset);
          if (parameters.reason == LdFetchReason.refresh) {
            await gate.future;
          }
          return LdListPage<_Row>(newItems: List.generate(5, _Row.new), hasMore: false, total: 5);
        },
      );
      final context = await _pumpContext(tester);
      final trigger = LdPaginatorScrollTrigger<_Row, int>(paginator);

      final refreshFuture = paginator.refreshList(context: context);
      await tester.pump();
      expect(paginator.isControlledRefresh, isTrue);

      expect(trigger.requestPendingRefresh(context, 3, LdPaginatorItemState.pendingRefresh), isFalse);
      expect(trigger.requestPendingRefresh(context, 3, LdPaginatorItemState.loaded), isFalse);

      gate.complete();
      await refreshFuture;
      await tester.pumpAndSettle();

      expect(paginator.isControlledRefresh, isFalse);
      expect(trigger.requestPendingRefresh(context, 3, LdPaginatorItemState.pendingRefresh), isTrue);
      await tester.pumpAndSettle();

      expect(requestedOffsets.last, equals(0));
    });
  });
}
