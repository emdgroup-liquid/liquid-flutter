import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:jiffy/jiffy.dart';
import 'package:liquid_flutter/liquid_flutter.dart';
import 'package:liquid_flutter_reactive_forms/liquid_flutter_reactive_forms.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:reactive_forms/reactive_forms.dart';

class MovieDemo with Identifiable<int> {
  @override
  final int id;
  final String title;
  final String genre;
  final int rating; // 1-5
  final DateTime lastUpdate;
  MovieDemo(this.id, this.title, this.genre, this.rating, this.lastUpdate);

  MovieDemo copyWith({int? id, String? title, String? genre, int? rating, DateTime? lastUpdate}) => MovieDemo(
    id ?? this.id,
    title ?? this.title,
    genre ?? this.genre,
    rating ?? this.rating,
    lastUpdate ?? this.lastUpdate,
  );
}

var movieData = [
  MovieDemo(1, "Inception", "Sci-Fi", 5, DateTime.now()),
  MovieDemo(2, "The Godfather", "Crime", 5, DateTime.now()),
  MovieDemo(3, "Pulp Fiction", "Crime", 5, DateTime.now()),
  MovieDemo(4, "The Dark Knight", "Action", 5, DateTime.now()),
  MovieDemo(5, "Forrest Gump", "Drama", 4, DateTime.now()),
  MovieDemo(6, "Interstellar", "Sci-Fi", 4, DateTime.now()),
  MovieDemo(7, "The Matrix", "Sci-Fi", 5, DateTime.now()),
  MovieDemo(8, "Fight Club", "Drama", 4, DateTime.now()),
  MovieDemo(9, "The Shawshank Redemption", "Drama", 5, DateTime.now()),
  MovieDemo(10, "Gladiator", "Action", 4, DateTime.now()),
  MovieDemo(11, "Transformers: Revenge of the Fallen", "Action", 2, DateTime.now()),
  MovieDemo(12, "Cats", "Drama", 2, DateTime.now()),
  MovieDemo(13, "The Room", "Drama", 1, DateTime.now()),
  MovieDemo(14, "Batman & Robin", "Action", 2, DateTime.now()),
  MovieDemo(15, "Battlefield Earth", "Sci-Fi", 1, DateTime.now()),
];

String movieSearchText(MovieDemo movie) => '${movie.title} ${movie.genre}';

List<MovieDemo> applyMovieFilters(List<MovieDemo> data, Set<LdFilterOption<MovieDemo, int>> filters) {
  final filtered = data
      .where(
        (element) => filters.every((filter) {
          if (filter is LdFilterRange<MovieDemo, int>) {
            return filter.range.inRange(element.rating);
          }
          if (filter is LdFilterAnyOf<MovieDemo, int, String>) {
            if (!filter.isOn || filter.selectedValues.isEmpty) {
              return true;
            }
            return filter.selectedValues.contains(element.genre);
          }
          return true;
        }),
      )
      .toList();

  return ldFuzzySearchFromFilters<MovieDemo, int>(items: filtered, filters: filters, searchText: movieSearchText);
}

/// Applies the active Monkey sort options to [data], in declaration order.
///
/// Mirrors the task demo repository: the model owns the sort, so the table only
/// reports the requested direction and never reorders rows itself.
List<MovieDemo> applyMovieSorting(List<MovieDemo> data, List<LdSortOption<MovieDemo, int>> sortOptions) {
  final sorted = [...data];
  for (final sortOption in sortOptions.where((option) => option.isOn)) {
    final ascending = sortOption.direction != LdSortOptionDirection.desc;
    int compare(MovieDemo a, MovieDemo b) => switch (sortOption.name) {
      "title" => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      "genre" => a.genre.compareTo(b.genre),
      "rating" => a.rating.compareTo(b.rating),
      "updated" => a.lastUpdate.compareTo(b.lastUpdate),
      _ => 0,
    };
    sorted.sort((a, b) => ascending ? compare(a, b) : -compare(a, b));
  }
  return sorted;
}

/// Filters and sorts the movie list for a paginated request.
List<MovieDemo> applyMovieQuery(
  List<MovieDemo> data,
  Set<LdFilterOption<MovieDemo, int>> filters,
  List<LdSortOption<MovieDemo, int>> sortOptions,
) {
  return applyMovieSorting(applyMovieFilters(data, filters), sortOptions);
}

/// Sorting options shared by the Movie demos.
///
/// Names match the `sortKey`s of the table columns, so the Monkey adapter can
/// map a sort option to a header.
List<LdSortOption<MovieDemo, int>> movieSortOptions = [
  LdSortOption<MovieDemo, int>(
    name: "title",
    label: (context) => "Title",
    icon: (context) => const Icon(LucideIcons.arrowUpZA),
    affectedByUpdate: (before, after) => before?.title != after?.title,
  ),
  LdSortOption<MovieDemo, int>(
    name: "genre",
    label: (context) => "Genre",
    icon: (context) => const Icon(LucideIcons.film),
    affectedByUpdate: (before, after) => before?.genre != after?.genre,
  ),
  LdSortOption<MovieDemo, int>(
    name: "rating",
    label: (context) => "Rating",
    icon: (context) => const Icon(LucideIcons.star),
    affectedByUpdate: (before, after) => before?.rating != after?.rating,
  ),
  LdSortOption<MovieDemo, int>(
    name: "updated",
    label: (context) => "Last updated",
    icon: (context) => const Icon(LucideIcons.clock),
    affectedByUpdate: (before, after) => before?.lastUpdate != after?.lastUpdate,
  ),
];

LdCallbackModel<MovieDemo, int, MovieDemo, MovieDemo> movieModel(BuildContext context) =>
    LdCallbackModel<MovieDemo, int, MovieDemo, MovieDemo>(
      pageSize: 5,
      getOffsetByIdFn: (parameters) async {
        await Future.delayed(const Duration(seconds: 1));

        final filtered = applyMovieQuery(movieData, parameters.filters, parameters.sortOptions);

        return filtered.indexWhere((element) => element.id == parameters.id);
      },
      getById: (context, id) async {
        return movieData.firstWhere((element) => element.id == id);
      },

      fetchListWithParameters: (FetchPageParameters<MovieDemo, int> parameters) async {
        await Future.delayed(const Duration(milliseconds: 50));
        final filtered = applyMovieQuery(movieData, parameters.filters, parameters.sortOptions);
        return LdListPage<MovieDemo>(
          newItems: filtered.skip(parameters.offset).take(parameters.pageSize).toList(),
          hasMore: parameters.offset + parameters.pageSize < filtered.length,
          total: filtered.length,
        );
      },
      deleteItem: (context, id) async {
        movieData.removeWhere((element) => element.id == id);
        await Future.delayed(const Duration(milliseconds: 500));
      },
      deleteBatchFn: (context, ids) async {
        for (final id in ids) {
          movieData.removeWhere((element) => element.id == id);
        }
        await Future.delayed(const Duration(milliseconds: 500));
      },
      updateItem: (context, id, newItem) async {
        final index = movieData.indexWhere((element) => element.id == id);
        newItem = newItem.copyWith(lastUpdate: DateTime.now());
        movieData[index] = newItem;
        await Future.delayed(const Duration(milliseconds: 500));
        return newItem;
      },
      createItem: (context, item) async {
        movieData.add(item);
        return item;
      },
    );

Future<List<LdFilterOption<MovieDemo, int>>> buildMovieFilters(BuildContext context) async {
  final genres = await loadMovieGenres(context);
  return [
    LdFilterSearch<MovieDemo, int, String>(
      name: 'search',
      label: (context) => 'Search',
      icon: (context) => const Icon(LucideIcons.search),
      hint: 'Search movies',
      getSuggestions: (searchText) async {
        await Future.delayed(const Duration(milliseconds: 200));
        return ldFuzzySearchItems(
          items: movieData,
          query: searchText,
          searchText: movieSearchText,
        ).map((movie) => movie.title).toList();
      },
      buildSuggestion: (context, suggestion) {
        return LdListItem(
          title: Text(suggestion),
          onPressed: () {
            LdSearchAcceptSuggestion(suggestion: suggestion).dispatch(context);
          },
        );
      },
    ),
    LdFilterRange<MovieDemo, int>(
      name: "rating",
      label: (context) => "Rating",
      icon: (context) => const Icon(LucideIcons.star),
      min: 0,
      max: 5,
    ),
    LdFilterAnyOf<MovieDemo, int, String>(
      name: "genre",
      label: (context) => "Genre",
      icon: (context) => const Icon(LucideIcons.film),
      allValues: {for (final genre in genres) genre: (context) => Text(genre)},
    ),
  ];
}

Future<List<String>> loadMovieGenres(BuildContext context) async {
  await Future.delayed(const Duration(milliseconds: 400));
  return movieData.map((movie) => movie.genre).toSet().toList()..sort();
}

class MovieDetail extends StatelessWidget {
  final LdPaginatorItem<MovieDemo> movie;

  const MovieDetail({super.key, required this.movie});

  @override
  Widget build(BuildContext context) {
    return LdForm<MovieDemo, int, MovieDemo, MovieDemo, MovieDemo>(
      mode: LdFormMode.edit,

      item: movie,
      itemToDetail: (context, item) => Future.value(item!),
      saveMode: LdReactiveFormSaveMode.adaptive,
      detailToFormValues: (detail) => {
        'title': detail.title,
        'genre': detail.genre,
        'rating': detail.rating.toDouble(),
      },
      formToUpdatePayload: (form, detail) {
        final genre = form.control('genre').value as String;
        return detail.copyWith(
          title: form.control('title').value as String,
          genre: genre,
          rating: (form.control('rating').value as double).round(),
        );
      },

      formGroup: (context) => FormGroup({
        'title': FormControl<String>(validators: [Validators.required]),
        'genre': FormControl<String>(validators: [Validators.required]),
        'rating': FormControl<double>(validators: [Validators.required]),
      }),

      child: Builder(
        builder: (context) {
          final genreItems = movieData
              .map((movie) => movie.genre)
              .toSet()
              .map((genre) => LdSelectItem(value: genre, child: Text(genre)))
              .toList();

          return LdAutoSpace(
            children: [
              LdFormInput<String>(formKey: 'title', label: 'Title', hint: 'Movie title'),
              LdFormChoose<String>(formKey: 'genre', label: 'Genre', items: genreItems),
              LdFormSlider(formKey: 'rating', label: 'Rating', min: 1, max: 5),
              LdText.p('Last updated: ${Jiffy.parseFromDateTime(movie.value!.lastUpdate).fromNow()}'),
            ],
          );
        },
      ),
    );
  }
}

List<LdMonkeyAction<MovieDemo, int>> movieActions = [
  showFilterContextMenu<MovieDemo, int>(),
  LdMonkeySubmitAction(
    id: 'duplicate',
    tooltip: (context) => "Duplicate selection",
    visibility: {
      LdMonkeyActionVisibility(
        location: LdMonkeyActionLocation.detailSecondary,
        minSelectionCount: 1,
        maxSelectionCount: 1,
      ),
      LdMonkeyActionVisibility(location: LdMonkeyActionLocation.context, minSelectionCount: 1, maxSelectionCount: 1),
    },
    shortcutActivators: {SingleActivator(LogicalKeyboardKey.keyD, meta: true)},
    submitConfig: (_) => const LdMonkeySubmitConfig(loadingText: "Duplicating"),
    onSubmit: (ctx) async {
      final item = await ctx.listController.getById(ctx.appContext, ctx.selectedIds.first);

      final newItem = item.copyWith(id: movieData.length + 1, title: "${item.title} (copy)");

      if (!ctx.appContext.mounted) {
        return;
      }
      await ctx.appContext.read<LdModel<MovieDemo, int, Object?, Object?>>().create(ctx.appContext, newItem);

      await Future.delayed(const Duration(milliseconds: 1500));

      if (ctx.appContext.mounted) {
        ctx.updateViewing({newItem.id});
      }
    },
    child: Text("Duplicate"),
    icon: Icon(LucideIcons.copy),
  ),
  deleteAction<MovieDemo, int>(detailLocation: LdMonkeyActionLocation.detailSecondary),
  showSelectionControlsAction<MovieDemo, int>(),
];

class MovieDetailPage extends StatelessWidget {
  const MovieDetailPage({super.key});

  @override
  Widget build(BuildContext context) {
    return LdMonkeySingleDetailPage<MovieDemo, int>(
      titleBuilder: (context, movie) => Text(movie.value!.title),
      builder: (context, item) {
        return MovieDetail(movie: item);
      },
    );
  }
}

List<LdFilterChipConfig<MovieDemo, int>> movieFilterBarConfig() => [
  LdFilterChipConfig.range(filterName: 'rating'),
  LdFilterChipConfig.anyOf(
    filterName: 'genre',
    groupLabel: (context) => 'Genre',
    presentation: LdFilterChipChoicePresentation.inline,
    optionChild: (context, genre) => Text(genre as String),
  ),
];

/// The Movie demo rendered as an [LdMonkeyDataTable].
///
/// Same model, filters and actions as [MovieMasterPage]; only the list slot
/// changes. Selection, sort and filters stay in the URL, and sorting is applied
/// by [movieModel] from the active [LdSortOption]s.
class MovieTableMasterPage extends StatelessWidget {
  const MovieTableMasterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Provider.value(
      value: LdMonkeyMasterAppbarConfig(appbarConfig: LdAppBarConfig(title: LdText.h('Movies'))),
      child: LdMonkeyMasterPage<MovieDemo, int>(
        filterBarConfig: movieFilterBarConfig(),
        buildList: (context, repository) =>
            LdMonkeyDataTable<MovieDemo, int>(columns: movieTableColumns(), striped: true),
      ),
    );
  }
}

/// Columns for the Movie [LdMonkeyDataTable] demo.
///
/// Each sortable column's [LdDataTableColumn.sortKey] matches the name of a
/// [movieSortOptions] entry, which is what lets the Monkey adapter map a header
/// tap onto URL sort state.
List<LdDataTableColumn<MovieDemo>> movieTableColumns() => [
  LdDataTableColumn<MovieDemo>(
    name: 'title',
    header: (context) => const Text('Title'),
    cell: (context, row) => LdText.ps(row.title),
    sortKey: 'title',
    semanticsLabel: 'Title',
    maxWidth: 360,
  ),
  LdDataTableColumn<MovieDemo>(
    name: 'genre',
    header: (context) => const Text('Genre'),
    cell: (context, row) => LdText.ps(row.genre),
    sortKey: 'genre',
    semanticsLabel: 'Genre',
  ),
  LdDataTableColumn<MovieDemo>(
    name: 'rating',
    header: (context) => const Text('Rating'),
    cell: (context, row) => _MovieRatingTag(rating: row.rating),
    sortKey: 'rating',
    semanticsLabel: 'Rating',
    alignment: Alignment.centerRight,
  ),
  LdDataTableColumn<MovieDemo>(
    name: 'updated',
    header: (context) => const Text('Updated'),
    cell: (context, row) => LdText.ps(Jiffy.parseFromDateTime(row.lastUpdate).fromNow()),
    sortKey: 'updated',
    semanticsLabel: 'Updated',
    alignment: Alignment.centerRight,
  ),
];

class _MovieRatingTag extends StatelessWidget {
  final int rating;

  const _MovieRatingTag({required this.rating});

  @override
  Widget build(BuildContext context) {
    return LdTag(
      color: switch (rating) {
        1 => LdTheme.of(context).error,
        2 || 3 => LdTheme.of(context).warning,
        _ => LdTheme.of(context).success,
      },
      child: Row(children: [Text('$rating'), Icon(LucideIcons.star)]).spaceXS(),
    );
  }
}

class MovieMasterPage extends StatelessWidget {
  const MovieMasterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Provider.value(
      value: LdMonkeyMasterAppbarConfig(appbarConfig: LdAppBarConfig(title: LdText.h('Movies'))),
      child: LdMonkeyMasterPage<MovieDemo, int>(
        filterBarConfig: movieFilterBarConfig(),

        buildItem: (context, item) => LdListItem(
          title: Text(item.value!.title),
          subtitle: Text(item.value!.genre),
          trailing: _MovieRatingTag(rating: item.value!.rating),
        ),
      ),
    );
  }
}
