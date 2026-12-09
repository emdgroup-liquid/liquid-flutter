import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// Neutral core modules: the promoted home of identity and sort vocabulary.
import 'package:liquid_flutter/src/core/identifiable.dart' as core;
import 'package:liquid_flutter/src/core/ld_affected_by_update.dart' as core;
import 'package:liquid_flutter/src/core/ld_sort_option.dart' as core;

// Legacy Monkey locations stay importable through re-export shims.
import 'package:liquid_flutter/src/monkey/data/identifiable.dart' as legacy;
import 'package:liquid_flutter/src/monkey/data/ld_affected_by_update.dart' as legacy;
import 'package:liquid_flutter/src/monkey/sort/sort_option.dart' as legacy;

class _CoreItem with core.Identifiable<int> {
  _CoreItem(this.id);

  @override
  final int id;
}

class _LegacyItem with legacy.Identifiable<int> {
  _LegacyItem(this.id);

  @override
  final int id;
}

/// Compile-time proof that the legacy import path exposes the core mixin.
core.Identifiable<int> _acceptsCoreIdentity(legacy.Identifiable<int> value) => value;

/// Compile-time proof that the legacy import path exposes the core sort option.
core.LdSortOption<T, IdType> _acceptsCoreSortOption<T extends core.Identifiable<IdType>, IdType>(
  legacy.LdSortOption<T, IdType> value,
) =>
    value;

/// Compile-time proof that the legacy import path exposes the core predicate.
core.LdAffectedByUpdate<T> _acceptsCorePredicate<T>(legacy.LdAffectedByUpdate<T> value) => value;

void main() {
  group('core identity and sort vocabulary', () {
    test('core Identifiable exposes id and idString', () {
      final item = _CoreItem(7);

      expect(item.id, 7);
      expect(item.idString, '7');
    });

    test('core sort options keep the established serialization contract', () {
      final option = core.LdSortOption<_CoreItem, int>(
        name: 'name',
        label: (context) => 'Name',
        icon: (context) => const SizedBox.shrink(),
        isOn: true,
        direction: core.LdSortOptionDirection.desc,
      );

      expect(option.serialize(), 'name-desc');

      final marshaled = option.copyWith(isOn: false).marshalSerialized('name-asc');
      expect(marshaled.isOn, isTrue);
      expect(marshaled.direction, core.LdSortOptionDirection.asc);
      expect(marshaled.serialize(), 'name-asc');
    });

    test('core evaluateAffectedByUpdate stays conservative without a predicate', () {
      expect(core.evaluateAffectedByUpdate<_CoreItem>(null, null, _CoreItem(1)), isTrue);
      expect(
        core.evaluateAffectedByUpdate<_CoreItem>(
          (before, after) => before?.id == after?.id,
          _CoreItem(1),
          _CoreItem(1),
        ),
        isTrue,
      );
      expect(
        core.evaluateAffectedByUpdate<_CoreItem>(
          (before, after) => before?.id == after?.id,
          _CoreItem(1),
          _CoreItem(2),
        ),
        isFalse,
      );
    });

    test('legacy import paths resolve to the core declarations', () {
      final legacyOption = legacy.LdSortOption<_LegacyItem, int>(
        name: 'name',
        label: (context) => 'Name',
        icon: (context) => const SizedBox.shrink(),
      );
      final coreOption = _acceptsCoreSortOption<_LegacyItem, int>(legacyOption);
      expect(coreOption.serialize(), 'name-asc');

      final coreIdentity = _acceptsCoreIdentity(_LegacyItem(2));
      expect(coreIdentity.id, 2);

      bool legacyPredicate(_LegacyItem? before, _LegacyItem? after) => before?.id == after?.id;
      final corePredicate = _acceptsCorePredicate<_LegacyItem>(legacyPredicate);
      expect(corePredicate(_LegacyItem(2), _LegacyItem(2)), isTrue);
    });
  });
}
