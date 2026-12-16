import 'package:liquid_log/liquid_log.dart';
import 'package:test/test.dart';

void main() {
  group('LiquidLogInteraction message', () {
    test('formats type, identity, action, and value', () {
      final interaction = LiquidLogInteraction(
        action: 'changed',
        componentType: 'select',
        componentId: 'sort',
        value: 'ascending',
      );

      expect(interaction.resolvedMessage, 'Select "sort" changed "ascending"');
    });

    test('humanizes choose changes', () {
      final interaction = LiquidLogInteraction(
        action: 'changed',
        componentType: 'choose',
        componentId: 'pies',
        value: 'a,b',
      );

      expect(interaction.resolvedMessage, 'Choose "pies" changed "a,b"');
    });

    test('humanizes toggle changes', () {
      final interaction = LiquidLogInteraction(
        action: 'changed',
        componentType: 'checkbox',
        componentId: 'terms',
        value: 'true',
      );

      expect(interaction.resolvedMessage, 'Checkbox "terms" changed "true"');
    });

    test('omits the value segment when there is no value', () {
      final interaction = LiquidLogInteraction(
        action: 'pressed',
        componentType: 'button',
        componentId: 'save',
      );

      expect(interaction.resolvedMessage, 'Button "save" pressed');
    });

    test('includes an explicitly empty value', () {
      final interaction = LiquidLogInteraction(
        action: 'changed',
        componentType: 'input',
        componentId: 'name',
        value: '',
      );

      expect(interaction.resolvedMessage, 'Input "name" changed ""');
    });

    test('uses a message override when supplied', () {
      final interaction = LiquidLogInteraction(
        action: 'pressed',
        componentType: 'button',
        componentId: 'save',
        message: 'Custom message',
      );

      expect(interaction.resolvedMessage, 'Custom message');
    });

    test('humanizes known component types', () {
      const expected = <String, String>{
        'button': 'Button',
        'select': 'Select',
        'choose': 'Choose',
        'appBarAction': 'App bar action',
        'navigationRail': 'Navigation rail',
        'listItem': 'List item',
        'contextMenu': 'Context menu item',
        'route': 'Route',
        'modal': 'Modal',
        'monkey': 'Master-detail',
        'submit': 'Submit',
        'input': 'Input',
        'checkbox': 'Checkbox',
        'radio': 'Radio',
        'switch': 'Switch',
        'toggle': 'Toggle',
        'unknownThing': 'Component',
      };

      for (final entry in expected.entries) {
        final interaction = LiquidLogInteraction(
          action: 'pressed',
          componentType: entry.key,
          componentId: 'id',
        );
        expect(interaction.resolvedMessage, '${entry.value} "id" pressed');
      }
    });

    test('falls back to Component when the type is null', () {
      final interaction = LiquidLogInteraction(
        action: 'pressed',
        componentId: 'id',
      );

      expect(interaction.resolvedMessage, 'Component "id" pressed');
    });
  });

  group('LiquidLogInteraction defaults', () {
    test('uses info and the interaction category', () {
      final interaction = LiquidLogInteraction(
        action: 'pressed',
        componentId: 'id',
      );

      expect(interaction.level, LiquidLogLevel.info);
      expect(interaction.category, 'interaction');
      expect(interaction.attributes, isEmpty);
      expect(() => interaction.attributes['x'] = 1, throwsUnsupportedError);
    });

    test('copies attributes', () {
      final source = <String, Object?>{'a': 1};
      final interaction = LiquidLogInteraction(
        action: 'pressed',
        componentId: 'id',
        attributes: source,
      );

      source['b'] = 2;

      expect(interaction.attributes, {'a': 1});
    });
  });

  group('LiquidLogger.interaction', () {
    test('records a structured interaction entry', () {
      final log = LiquidLog();
      final interaction = LiquidLogInteraction(
        action: 'changed',
        componentType: 'select',
        componentId: 'sort',
        route: '/settings',
        value: 'ascending',
        attributes: {'policy': 'onChange'},
        level: LiquidLogLevel.warning,
        category: 'navigation',
      );

      final entry = log.logger('ui').interaction(interaction);

      expect(entry, isNotNull);
      expect(entry!.source, 'ui');
      expect(entry.level, LiquidLogLevel.warning);
      expect(entry.message, 'Select "sort" changed "ascending"');
      expect(entry.category, 'navigation');
      expect(entry.action, 'changed');
      expect(entry.componentType, 'select');
      expect(entry.componentId, 'sort');
      expect(entry.route, '/settings');
      expect(entry.value, 'ascending');
      expect(entry.attributes, {'policy': 'onChange'});
      expect(log.entries.single, same(entry));
    });

    test('uses the message override for the entry', () {
      final log = LiquidLog();
      final entry = log
          .logger('ui')
          .interaction(
            LiquidLogInteraction(
              action: 'pressed',
              componentType: 'button',
              componentId: 'save',
              message: 'Saved the document',
            ),
          );

      expect(entry!.message, 'Saved the document');
    });

    test('skips interactions without identity', () {
      final log = LiquidLog();
      final logger = log.logger('ui');

      expect(
        logger.interaction(
          LiquidLogInteraction(action: 'pressed', componentId: null),
        ),
        isNull,
      );
      expect(
        logger.interaction(
          LiquidLogInteraction(action: 'pressed', componentId: ''),
        ),
        isNull,
      );
      expect(log.entries, isEmpty);
    });

    test('applies the minimum level', () {
      final log = LiquidLog(minLevel: LiquidLogLevel.warning);
      final interaction = LiquidLogInteraction(
        action: 'pressed',
        componentId: 'save',
      );

      expect(log.logger('ui').interaction(interaction), isNull);
      expect(log.entries, isEmpty);
    });
  });
}
