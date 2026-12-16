import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_flutter/liquid_flutter.dart';

import 'test_utils.dart';

void main() {
  group('LdSortOption Tests', () {
    LdSortOption<TestItem, int> buildSortOption({
      String name = 'name',
      bool isOn = false,
      LdSortOptionDirection direction = LdSortOptionDirection.asc,
      bool supportsReorder = false,
      LdAffectedByUpdate<TestItem>? affectedByUpdate,
    }) {
      return LdSortOption<TestItem, int>(
        name: name,
        label: (context) => 'Name',
        icon: (context) => const Icon(Icons.sort),
        isOn: isOn,
        direction: direction,
        supportsReorder: supportsReorder,
        affectedByUpdate: affectedByUpdate,
      );
    }

    group('Serialization', () {
      test('serialize() returns name-direction format', () {
        final sort = buildSortOption(isOn: true, direction: LdSortOptionDirection.desc);

        expect(sort.serialize(), equals('name-desc'));
      });

      test('marshalSerialized() parses asc direction', () {
        final sort = buildSortOption(isOn: false);

        final marshaled = sort.marshalSerialized('name-asc');
        expect(marshaled.isOn, isTrue);
        expect(marshaled.direction, equals(LdSortOptionDirection.asc));
      });

      test('marshalSerialized() parses desc direction', () {
        final sort = buildSortOption(isOn: false);

        final marshaled = sort.marshalSerialized('name-desc');
        expect(marshaled.isOn, isTrue);
        expect(marshaled.direction, equals(LdSortOptionDirection.desc));
      });

      test('marshalSerialized() defaults to asc for malformed input', () {
        final sort = buildSortOption(isOn: false);

        final marshaled = sort.marshalSerialized('invalid');
        expect(marshaled.isOn, isTrue);
        expect(marshaled.direction, equals(LdSortOptionDirection.asc));
      });

      test('marshalSerialized() keeps hyphens in the sort name', () {
        final sort = buildSortOption(name: 'created-at', isOn: false, direction: LdSortOptionDirection.asc);

        expect(sort.copyWith(direction: LdSortOptionDirection.desc).serialize(), 'created-at-desc');
        final marshaled = sort.marshalSerialized('created-at-desc');
        expect(marshaled.name, equals('created-at'));
        expect(marshaled.isOn, isTrue);
        expect(marshaled.direction, equals(LdSortOptionDirection.desc));
      });

      test('marshalSerialized() ignores a leading separator', () {
        final sort = buildSortOption(isOn: false, direction: LdSortOptionDirection.desc);

        final marshaled = sort.marshalSerialized('-asc');
        expect(marshaled.isOn, isTrue);
        expect(marshaled.direction, equals(LdSortOptionDirection.desc));
      });
    });

    group('CopyWith', () {
      test('copyWith() updates isOn and direction', () {
        final sort = buildSortOption();

        final updated = sort.copyWith(isOn: true, direction: LdSortOptionDirection.desc);

        expect(updated.isOn, isTrue);
        expect(updated.direction, equals(LdSortOptionDirection.desc));
        expect(updated.name, equals('name'));
      });

      test('copyWith() updates supportsReorder and affectedByUpdate', () {
        bool affected(TestItem? before, TestItem? after) => false;

        final sort = buildSortOption();
        final updated = sort.copyWith(supportsReorder: true, affectedByUpdate: affected);

        expect(updated.supportsReorder, isTrue);
        expect(updated.affectedByUpdate, same(affected));
      });
    });

    group('Equality', () {
      test('equal options compare equal', () {
        final a = buildSortOption(isOn: true, supportsReorder: true);
        final b = buildSortOption(isOn: true, supportsReorder: true);

        expect(a, equals(b));
        expect(a.hashCode, equals(b.hashCode));
      });

      test('different direction compares unequal', () {
        final asc = buildSortOption(direction: LdSortOptionDirection.asc);
        final desc = buildSortOption(direction: LdSortOptionDirection.desc);

        expect(asc, isNot(equals(desc)));
      });

      test('affectedByUpdate participates in equality', () {
        bool first(TestItem? before, TestItem? after) => true;
        bool second(TestItem? before, TestItem? after) => true;

        final a = buildSortOption(isOn: true, affectedByUpdate: first);
        final b = buildSortOption(isOn: true, affectedByUpdate: first);
        final c = buildSortOption(isOn: true, affectedByUpdate: second);

        expect(a, equals(b));
        expect(a.hashCode, equals(b.hashCode));
        expect(a, isNot(equals(c)));
      });

      test('hasSameState compares only active sort state', () {
        bool affected(TestItem? before, TestItem? after) => true;
        final base = buildSortOption(isOn: true, direction: LdSortOptionDirection.asc);
        final same = buildSortOption(
          isOn: true,
          direction: LdSortOptionDirection.asc,
          supportsReorder: true,
          affectedByUpdate: affected,
        );
        final differentName = buildSortOption(name: 'other', isOn: true, direction: LdSortOptionDirection.asc);
        final differentDirection = buildSortOption(name: 'name', isOn: true, direction: LdSortOptionDirection.desc);
        final off = buildSortOption(isOn: false, direction: LdSortOptionDirection.asc);

        expect(base.hasSameState(same), isTrue);
        expect(base.hasSameState(differentName), isFalse);
        expect(base.hasSameState(differentDirection), isFalse);
        expect(base.hasSameState(off), isFalse);
        expect(base.hasSameState(null), isFalse);
      });
    });
  });
}
