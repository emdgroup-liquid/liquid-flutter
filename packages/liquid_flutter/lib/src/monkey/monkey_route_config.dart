import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

/// Optional command-palette metadata for a monkey route.
///
/// When a route has actions with [LdMonkeyActionLocation.palette] visibility,
/// [LdMonkeyShell] contributes them to the nearest palette scope automatically.
class LdMonkeyPaletteConfig {
  const LdMonkeyPaletteConfig({
    this.id,
    this.title,
    this.leading,
    this.icon,
    this.searchHint,
    this.locations,
  });

  /// Stable scope id. Defaults to the route's `itemName`.
  final String? id;

  /// Scope title shown on palette scope cards. Defaults to the route's `itemName`.
  final String? title;

  /// Optional widget shown next to [title].
  final Widget? leading;

  /// Convenience icon used as [leading] when [leading] is null.
  final IconData? icon;

  /// Placeholder hint for the search field while this scope is active.
  final String? searchHint;

  /// App-bar locations mirrored by the palette scope.
  final List<LdMonkeyActionLocation>? locations;
}

/// This class defines the keys that are provided to the router
class LdMonkeyRouteConfig<T extends Identifiable<IdType>, IdType> {
  LdMonkeyRouteConfig({
    required this.itemName,
    required this.serialiseIdType,
    required this.parseIdType,
    this.palette,
  });

  /// Optional command-palette metadata. When null, the shell still contributes
  /// palette actions using [itemName] as the scope title.
  final LdMonkeyPaletteConfig? palette;

  /// A configuration to be used if your item is identifiable by a string,
  /// your identifier must not contain underscores (_) to be split correctly
  /// If your identifier contains underscores, you need to pass a
  /// custom [serialiseIdType] and [parseIdType] to the constructor.
  /// It is recommened to use a seperator that is a valid URI character without
  /// encoding.
  static LdMonkeyRouteConfig<T, String> identifiableString<T extends Identifiable<String>>({
    required String itemName,
    LdMonkeyPaletteConfig? palette,
  }) {
    return LdMonkeyRouteConfig<T, String>(
      itemName: itemName,
      serialiseIdType: (ids) => ids.join("_"),
      parseIdType: (selected) => selected.split("_").toSet(),
      palette: palette,
    );
  }

  /// A configuration to be used if your item is identifiable by an integer,
  static LdMonkeyRouteConfig<T, int> identifiableInt<T extends Identifiable<int>>({
    required String itemName,
    LdMonkeyPaletteConfig? palette,
  }) {
    return LdMonkeyRouteConfig<T, int>(
      itemName: itemName,
      serialiseIdType: (ids) => ids.join("_"),
      parseIdType: (selected) => selected.split("_").map(int.tryParse).nonNulls.toSet(),
      palette: palette,
    );
  }

  /// Push the detail route with the given ids
  Future<T?> pushDetailRoute(BuildContext context, Set<IdType> ids) async {
    final pathParameters = serialiseIdType(ids);
    return context.pushNamed<T>(detailRouteName, pathParameters: {viewingParamName: pathParameters});
  }

  /// Replace the detail route with the given ids
  void replaceDetailRoute(BuildContext context, Set<IdType> ids) async {
    final pathParameters = serialiseIdType(ids);
    return context.replaceNamed(detailRouteName, pathParameters: {viewingParamName: pathParameters});
  }

  /// Push the create route
  Future<T?> pushCreateRoute(BuildContext context) async {
    return context.pushNamed<T>(createRouteName);
  }

  /// Push the master route with the given selection
  /// If the selection is null, the selection query parameter will not be included
  Future<T?> pushMasterRoute(
    BuildContext context, {
    Set<IdType>? selection,
  }) async {
    return context.pushNamed<T>(masterRouteName, pathParameters: {
      if (selection != null) selectionQueryKey: serialiseIdType(selection),
    });
  }

  final String itemName;

  final String Function(Set<IdType> ids) serialiseIdType;
  final Set<IdType> Function(String selected) parseIdType;

  /// The path parameter name used to retrieve the viewing items
  String get viewingParamName => "viewing_$itemName";

  /// The key of the query parameter to store the selection
  String get selectionQueryKey => "selection_$itemName";

  /// The GoRoute.name for the master route
  String get masterRouteName => "$itemName-master";

  /// The GoRoute.name for the detail route
  String get detailRouteName => "$itemName-detail";

  /// The GoRoute.name for the create route
  String get createRouteName => '$itemName-create';

  /// Static path segment for the create route (literal, not a path param)
  String get createPathSegment => 'new';

  /// The key of the query parameter to store the show selection controls
  String get showSelectionControlsQueryKey => "select_$itemName";

  String filterQueryKey(String filterName) => "$filterName-$itemName";
  String get sortQueryKey => "sort-$itemName";
}
