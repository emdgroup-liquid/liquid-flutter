import 'package:material_ui/material_ui.dart';

import 'identifiable.dart';
import 'ld_affected_by_update.dart';

/// Sort direction vocabulary shared by lists, tables and Monkey routes.
enum LdSortOptionDirection {
  /// Ascending order (smallest / A first).
  asc,

  /// Descending order (largest / Z first).
  desc,
}

/// A declarative sort option shared by lists, tables and Monkey routes.
///
/// [isOn] marks the option as the active sort; for controlled tables an option
/// with [isOn] `false` represents an explicitly unsorted state. [name] is the
/// stable wire identifier used in URLs and by the data source.
class LdSortOption<T extends Identifiable<IdType>, IdType> {
  /// Builds the localized label shown for this option.
  final String Function(BuildContext context) label;

  /// Builds the icon shown for this option.
  final Widget Function(BuildContext context) icon;

  /// Serializes the option into the `name-direction` wire format used in query
  /// strings (for example `name-desc`).
  String serialize() => "$name-${direction.name}";

  /// Parses a value produced by [serialize], returning a copy with [isOn] set
  /// to `true` and the parsed [direction].
  ///
  /// Names may contain hyphens; the direction is separated by the last `-`.
  /// Malformed input leaves the direction unchanged (default `asc`).
  LdSortOption<T, IdType> marshalSerialized(String value) {
    final separator = value.lastIndexOf('-');
    if (separator <= 0) {
      return copyWith(isOn: true);
    }

    return copyWith(
      isOn: true,
      direction: switch (value.substring(separator + 1)) {
        "desc" => LdSortOptionDirection.desc,
        _ => LdSortOptionDirection.asc,
      },
    );
  }

  /// Whether [other] describes the same active sort state as this option.
  ///
  /// Compares [name], [isOn] and [direction] only, ignoring display builders
  /// and metadata such as [supportsReorder] or [affectedByUpdate].
  bool hasSameState(LdSortOption<T, IdType>? other) {
    if (other == null) return false;
    return other.name == name && other.isOn == isOn && other.direction == direction;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other.runtimeType != runtimeType) return false;
    return other is LdSortOption<T, IdType> &&
        other.isOn == isOn &&
        other.name == name &&
        other.direction == direction &&
        other.supportsReorder == supportsReorder &&
        other.affectedByUpdate == affectedByUpdate;
  }

  @override
  int get hashCode => Object.hash(name, isOn, direction, supportsReorder, affectedByUpdate);

  @override
  String toString() {
    return "LdSortOption(name: $name, isOn: $isOn, direction: $direction, serialize: $serialize())";
  }

  /// Whether this option is the active sort.
  final bool isOn;

  /// Direction used when [isOn] is `true`.
  final LdSortOptionDirection direction;

  /// Stable wire name of the option.
  final String name;

  /// When [isOn], drag-to-reorder is enabled for lists using this sort option.
  final bool supportsReorder;

  /// Whether an item update may change sort order for this sort option.
  ///
  /// Used for cache invalidation and paginator layout decisions.
  final LdAffectedByUpdate<T>? affectedByUpdate;

  /// Creates a sort option.
  LdSortOption({
    required this.label,
    required this.icon,
    required this.name,
    this.isOn = false,
    this.direction = LdSortOptionDirection.asc,
    this.supportsReorder = false,
    this.affectedByUpdate,
  });

  /// Returns a copy with the provided state and metadata replaced.
  LdSortOption<T, IdType> copyWith({
    bool? isOn,
    LdSortOptionDirection? direction,
    bool? supportsReorder,
    LdAffectedByUpdate<T>? affectedByUpdate,
  }) {
    return LdSortOption<T, IdType>(
      name: name,
      label: label,
      icon: icon,
      isOn: isOn ?? this.isOn,
      direction: direction ?? this.direction,
      supportsReorder: supportsReorder ?? this.supportsReorder,
      affectedByUpdate: affectedByUpdate ?? this.affectedByUpdate,
    );
  }
}
